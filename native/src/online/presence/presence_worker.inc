// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// Presence's worker part (online/presence/). presence_pass, every worker pass, reads sbo-presence.txt once a second.
// It keeps the state for presence_state (the Steam keys glue/steam.cpp writes) and hands the Discord activity to a
// thread of its own, which talks to Discord's pipe (discord.h). The pipe I/O never runs on the worker: a stuck pipe
// cannot stall the Steam link or the poses. The thread reads no game memory and calls no Steam function. It starts only
// when the build has an application ID (presence.h's kDiscordAppId) and Lua asks for Discord. sbo off, a stale state
// (15 s), a new Lua run or discord_presence=off clear the activity. The thread's log lines go through a queue the
// worker drains into say().

namespace sbo::pose {

namespace {
namespace dp = sbo::presence::discord;

// What the worker hands the Discord thread and what the thread hands back, under presence_m.
std::mutex presence_m;
std::string presence_want;               // The activity JSON to show, "" to show none.
std::vector<std::string> presence_lines; // The thread's log lines, for the worker's say().
std::atomic<bool> presence_started{false}, presence_faulted{false};
uint64_t presence_next_read = 0;
std::string presence_last_line; // The last state line the worker logged.
sbo::presence::State presence_now; // The last state read that holds (fresh, this Lua run, not sbo off).
bool presence_shown = false;
uint64_t presence_seen_ms = 0; // When sbo-presence.txt was last there.
bool presence_no_id_logged = false, presence_fault_logged = false;

void presence_log(const std::string &line) {
  std::lock_guard<std::mutex> g(presence_m);
  if (presence_lines.size() < 32)
    presence_lines.push_back(line);
}

// The thread's work: one pipe at a time, a frame reader, the pace and the retry. Comes back after a C++ exception only
// (out of memory, for example).
void presence_loop(HANDLE &pipe) try {
  dp::Reader reader;
  dp::Pace pace;
  dp::Retry retry;
  bool ready = false;
  uint64_t hello_at = 0, nonce = 0, error_logged_nonce = 0;
  std::string sent; // The activity Discord last took ("" after a clear).
  const DWORD pid = GetCurrentProcessId();
  auto write = [&](dp::Op op, const std::string &json) {
    const std::string bytes = dp::frame(op, json);
    DWORD n = 0;
    return WriteFile(pipe, bytes.data(), DWORD(bytes.size()), &n, nullptr) && n == bytes.size();
  };
  auto drop = [&](const char *why, uint64_t now) {
    if (pipe != INVALID_HANDLE_VALUE)
      CloseHandle(pipe);
    pipe = INVALID_HANDLE_VALUE;
    if (ready)
      presence_log(std::string("discord: link closed (") + why + ")");
    ready = false, reader = dp::Reader(), pace.reset(), sent.clear();
    retry.failed(now);
    if (retry.say())
      presence_log(std::string("discord: no Discord client or bridge (") + why + "); trying again every 2 min");
  };
  for (;;) {
    const uint64_t now = GetTickCount64();
    std::string want;
    {
      std::lock_guard<std::mutex> g(presence_m);
      want = presence_want;
    }
    if (blocked) // sbo off or a worker fault: presence_pass may never run again, so clear here.
      want.clear();
    if (pipe == INVALID_HANDLE_VALUE) {
      // Nothing to show and nothing shown: no need to reach Discord.
      if (!want.empty() && retry.due(now)) {
        for (int i = 0; i < 10 && pipe == INVALID_HANDLE_VALUE; ++i) {
          const std::wstring name = L"\\\\.\\pipe\\discord-ipc-" + std::to_wstring(i);
          pipe = CreateFileW(name.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
        }
        if (pipe == INVALID_HANDLE_VALUE) {
          drop("no pipe", now);
        } else if (!write(dp::kHandshake, dp::handshake(sbo::presence::kDiscordAppId))) {
          drop("handshake not written", now);
        } else {
          hello_at = now;
        }
      }
    } else {
      DWORD avail = 0;
      if (!PeekNamedPipe(pipe, nullptr, 0, nullptr, &avail, nullptr)) {
        drop("pipe broken", now);
      } else {
        if (avail) {
          std::string bytes(avail < 65536 ? avail : 65536, '\0');
          DWORD n = 0;
          if (ReadFile(pipe, bytes.data(), DWORD(bytes.size()), &n, nullptr))
            reader.add(std::string_view(bytes.data(), n));
        }
        uint32_t op = 0;
        std::string json;
        int got = 0;
        while (pipe != INVALID_HANDLE_VALUE && (got = reader.next(op, json)) == 1) {
          if (op == dp::kClose) {
            drop("Discord closed it", now);
          } else if (op == dp::kPing) {
            write(dp::kPong, json);
          } else if (!ready && dp::ready(json)) { // READY's data.user is never read or kept.
            ready = true;
            retry.linked();
            presence_log("discord: linked");
          } else if (dp::answer_to(json, nonce)) {
            pace.answered();
            if (dp::error(json) && error_logged_nonce != nonce) {
              error_logged_nonce = nonce;
              presence_log("discord: SET_ACTIVITY refused");
            }
          }
        }
        if (got < 0)
          drop("frame too large", now);
        else if (pipe != INVALID_HANDLE_VALUE && !ready && now >= hello_at + dp::kReadyMs)
          drop("no READY", now);
        else if (ready && want != sent && pace.may_send(now, want.empty())) {
          if (write(dp::kFrame, dp::set_activity(pid, want, ++nonce))) {
            pace.sent(now);
            sent = want;
          } else {
            drop("write failed", now);
          }
        } else if (ready && want.empty() && sent.empty() && pace.may_send(now)) {
          // Cleared and nothing more to show: let the pipe go until Lua asks again.
          CloseHandle(pipe);
          pipe = INVALID_HANDLE_VALUE;
          ready = false, reader = dp::Reader(), pace.reset();
        }
      }
    }
    Sleep(250);
  }
} catch (...) {
}

// Access violations are SEH, which catch (...) never sees under /EHsc: a fault ends the Discord part instead of taking
// the game down. No C++ object lives in this function, as in glue/auth.h's guarded_work().
void presence_guarded(HANDLE *pipe) {
  __try {
    presence_loop(*pipe);
  } __except (EXCEPTION_EXECUTE_HANDLER) {
  }
}

DWORD WINAPI presence_thread(void *) {
  HANDLE pipe = INVALID_HANDLE_VALUE;
  presence_guarded(&pipe);
  if (pipe != INVALID_HANDLE_VALUE)
    CloseHandle(pipe); // Discord takes the activity down with its pipe.
  presence_faulted = true; // presence_pass logs it.
  return 0;
}

// The file's age in ms, or UINT64_MAX when it cannot be read.
uint64_t presence_age_ms(const std::wstring &path) {
  WIN32_FILE_ATTRIBUTE_DATA a{};
  if (!GetFileAttributesExW(path.c_str(), GetFileExInfoStandard, &a))
    return UINT64_MAX;
  FILETIME now{};
  GetSystemTimeAsFileTime(&now);
  const uint64_t w = (uint64_t(a.ftLastWriteTime.dwHighDateTime) << 32) | a.ftLastWriteTime.dwLowDateTime;
  const uint64_t n = (uint64_t(now.dwHighDateTime) << 32) | now.dwLowDateTime;
  return n > w ? (n - w) / 10000 : 0;
}
} // namespace

// The state glue/steam.cpp turns into Steam keys: true and out filled while one holds, else false and an empty out.
bool presence_state(sbo::presence::State &out) {
  out = presence_now;
  return presence_shown;
}

// Every worker pass: the thread's log lines; once a second, the state Lua wrote, the activity it asks for, handed to
// the thread (started at the first ask).
void presence_pass(uint64_t now_ms) {
  std::vector<std::string> lines;
  // Never waited for: a fault inside the thread's own lock would hold it for good.
  if (std::unique_lock<std::mutex> g(presence_m, std::try_to_lock); g)
    lines.swap(presence_lines);
  for (const std::string &l : lines)
    say(l);
  if (now_ms < presence_next_read || dir.empty())
    return;
  presence_next_read = now_ms + 1000;
  const std::wstring path = dir + L"sbo-presence.txt";
  bool exists = false;
  const std::string text = read_file(path, exists, 4096);
  // Lua replaces the file by a remove and a rename: a read between them finds none. Keep what holds, up to the stale
  // limit, as worker.inc does for sbo-state.txt.
  if (exists)
    presence_seen_ms = now_ms;
  else if (presence_shown && !blocked && now_ms - presence_seen_ms < sbo::presence::kStaleMs)
    return;
  sbo::presence::State s;
  std::string current = session_text;
  while (!current.empty() && (current.back() == '\n' || current.back() == '\r'))
    current.pop_back();
  const bool shown = exists && !blocked && sbo::presence::parse(text, s) &&
                     sbo::presence::fresh(s, presence_age_ms(path), current);
  presence_shown = shown;
  presence_now = shown ? s : sbo::presence::State();
  const std::string want = shown ? dp::activity(s) : std::string();
  if (sbo::presence::kDiscordAppId[0] == '\0') {
    if (!want.empty() && !presence_no_id_logged) {
      presence_no_id_logged = true;
      say("discord: off: this build has no Discord application ID");
    }
    return;
  }
  if (presence_faulted) {
    if (!presence_fault_logged) {
      presence_fault_logged = true;
      say("discord: off until the game restarts: a fault in its thread");
    }
    return;
  }
  const std::string line = !shown         ? "none"
                           : want.empty() ? "off"
                                          : s.details + (s.state.empty() ? "" : " / " + s.state);
  if (line != presence_last_line) {
    presence_last_line = line;
    say("discord: activity " + line);
  }
  {
    std::lock_guard<std::mutex> g(presence_m);
    presence_want = want;
  }
  if (!want.empty() && !presence_started.exchange(true)) {
    if (HANDLE t = CreateThread(nullptr, 0, presence_thread, nullptr, 0, nullptr))
      CloseHandle(t);
    else
      say("discord: off: no thread for the Discord link");
  }
}

} // namespace sbo::pose
