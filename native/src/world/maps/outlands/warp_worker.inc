// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Outlands' copy of world/maps/sboxion/warp_worker.inc's enter request, answer lines and status line with the life
// read: outlands owns it; a fix here does not reach SBO Xion's.
// Part of glue/tick.cpp, one translation unit with it (see there).
// Outlands' warp, the worker's side (world/maps/outlands/outlands.h): Lua's request, the log lines of the game
// thread's answers and the outlandswarp status line with EVE's life state once a warp was taken.

namespace sbo::pose {

namespace {
uint32_t outlands_count = 0;  // The requests answered or handed over, the worker's.
uint32_t outlands_logged = 0; // The last answer said.
outlands::Ask outlands_said;  // The request of the answer awaited, for its log line.
bool outlands_fault_logged = false;
} // namespace

// sbo outlands (world/maps/outlands/outlands.lua): "outlands enter <zone FName index> <x> <y> <z> <yaw>", for the game
// thread's next frame. A request it has not taken yet is replaced. Refused off the pinned build, after sbo off and
// after the latch's fault: the answer then reads off, build or fault with no call made.
std::string ask_outlands(const sbo::Request &request) {
  outlands::Ask ask;
  ask.asks = ++outlands_count;
  ask.verb = outlands::Verb::enter;
  ask.zone = request.index; // Number 0: no row name of the module ends in _<digits>.
  std::copy(request.at.begin(), request.at.end(), ask.at);
  const std::string head = std::string("outlands ") + outlands::verb_word(ask.verb);
  if (!game_pinned || outlands_faulted || blocked) {
    outlands::Answer a;
    a.asks = ask.asks, a.verb = ask.verb;
    a.why = blocked ? outlands::Why::off : outlands_faulted ? outlands::Why::fault : outlands::Why::build;
    outlands_done = outlands::pack(a);
    outlands_logged = a.asks;
    return head + ": refused " + outlands::why_word(a.why);
  }
  ask.online = saves_now() == slot::Saves::online; // Online only: never a coop save, never the player's own.
  {
    std::lock_guard<std::mutex> lock(outlands_m);
    outlands_ask = ask;
  }
  outlands_said = ask;
  return head + " asked: at the game thread's next frame";
}

// Each worker pass: one line for each answer of the game thread. The fault is said once.
void outlands_pass() {
  if (outlands_faulted) {
    if (std::exchange(outlands_fault_logged, true))
      return;
    char text[300];
    std::snprintf(text, sizeof text, "outlands: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                  static_cast<unsigned long long>(outlands_fault_code.load()), fault_where(outlands_fault_rva).c_str(),
                  static_cast<unsigned long long>(outlands_fault_address.load()));
    say(text);
    return;
  }
  const outlands::Answer a = outlands::unpack(outlands_done);
  if (a.asks == outlands_logged || a.asks != outlands_said.asks)
    return;
  outlands_logged = a.asks;
  outlands::Target t;
  t.zone_type = outlands_type;
  outlands::Saves s;
  s.queue = outlands_queue, s.last = outlands_last;
  say(outlands::describe(a, outlands_said, t, s));
}

namespace {
// Outlands' copy of SBO Xion's life read (world/maps/sboxion/warp_worker.inc), for world/maps/outlands/recover.lua's
// death rule: fight::vitals' read of our FSBActor (ReadProcessMemory, which fails instead of faulting) at most each
// outlands::kLifeMs, once a warp of this module was taken (outlands::warped). -1 when it did not read. A player who
// never asks sbo outlands gets no read.
std::atomic<bool> outlands_in{false};
std::atomic<int32_t> outlands_life{-1};
std::atomic<uint64_t> outlands_life_next{0};
} // namespace

// sbo-status.txt's outlandswarp line (world/maps/outlands/outlands.h's status_line), with EVE's life state once a warp
// was taken.
std::string outlands_status() {
  outlands_in = outlands::warped(outlands_in, outlands::unpack(outlands_done));
  int32_t life = -1;
  if (outlands_in && game_pinned && !blocked) {
    if (const uint64_t now = GetTickCount64(); now >= outlands_life_next) {
      sbo::Vitals v{};
      outlands_life = fight::vitals(base, rpm, v) ? int32_t(v[sbo::vital::life]) : -1;
      outlands_life_next = now + outlands::kLifeMs;
    }
    life = outlands_life;
  }
  return outlands::status_line(outlands_done, outlands_faulted,
                               outlands_faulted ? fault_where(outlands_fault_rva) : std::string(), life);
}

} // namespace sbo::pose
