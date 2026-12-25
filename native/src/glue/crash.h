// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The crash reports' Windows side, for glue/steam.cpp's worker (online/crash/report.h holds the logic). prepare(), once
// at start: did the last run crash, and with crash_reports=on its report into sbo-crash-report.json of the mod folder,
// byte for byte what is posted. pass(), at each realm pass: once another part of SBO has signed in, the report is
// read, deleted and posted on a thread of its own (glue/realm.h's RealmJob), one post a start at most. It never asks
// for a sign-in. Both run behind a fault guard: a fault ends the reports for this start and the link goes on. The token
// and the body never reach a log line.
#pragma once

#include "glue/realm.h" // RealmJob, start
#include "glue/tick.h"  // read_file, write_text
#include "online/crash/report.h"

#include <functional>
#include <string>
#include <utility>

namespace sbo::net {

namespace crash_detail {
// f() behind a guard for access violations and C++ exceptions, as realm_detail::guarded_work; false after one.
template <class F> bool guarded(F &f) {
  __try {
    f();
    return true;
  } __except (EXCEPTION_EXECUTE_HANDLER) {
    return false;
  }
}

// A file time in the shape of glue/steam.cpp's utc_stamp().
inline std::string stamp(const FILETIME &time) {
  SYSTEMTIME t{};
  if (!FileTimeToSystemTime(&time, &t))
    return {};
  char text[32];
  wsprintfA(text, "%04u-%02u-%02uT%02u:%02u:%02u.%03uZ", t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond,
            t.wMilliseconds);
  return text;
}
inline uint64_t ticks(const FILETIME &t) { return uint64_t(t.dwHighDateTime) << 32 | t.dwLowDateTime; }

// The first file or folder of dir (with its trailing separator) that pattern finds and that was created in the run.
struct Found {
  std::wstring name;
  std::string stamp; // "": none.
};
inline Found first_in(const std::wstring &dir, const wchar_t *pattern, const sbo::crash::Run &run) {
  Found out;
  WIN32_FIND_DATAW f;
  HANDLE h = FindFirstFileW((dir + pattern).c_str(), &f);
  if (h == INVALID_HANDLE_VALUE)
    return out;
  do {
    const std::string at = stamp(f.ftCreationTime);
    if (sbo::crash::inside(run, at) && (out.stamp.empty() || at < out.stamp))
      out.name = f.cFileName, out.stamp = at;
  } while (FindNextFileW(h, &f));
  FindClose(h);
  return out;
}

// An environment variable as UTF-8, "" without it.
inline std::string variable(const wchar_t *name) {
  wchar_t value[MAX_PATH];
  const DWORD n = GetEnvironmentVariableW(name, value, MAX_PATH);
  if (!n || n >= MAX_PATH)
    return {};
  char text[3 * MAX_PATH];
  const int size = WideCharToMultiByte(CP_UTF8, 0, value, int(n), text, sizeof text, nullptr, nullptr);
  return std::string(text, size_t(size > 0 ? size : 0));
}
} // namespace crash_detail

class CrashReport {
public:
  using Log = std::function<void(const std::string &)>;

  // folder: the mod folder with its trailing separator. saves_dir: %LOCALAPPDATA%\SB\Saved\SaveGames, or empty.
  // renamed: sbo-link.log became sbo-link.old.log at this start; without it that log's run was looked at before.
  void prepare(const std::wstring &folder, const std::wstring &saves_dir, bool renamed, const Log &event) {
    folder_ = folder;
    auto work = [&] { make(saves_dir, renamed, event); };
    if (!crash_detail::guarded(work))
      failed(event);
    DeleteFileW(busy().c_str());
  }

  // token: the API token while the SBO sign-in holds, else "". banned: the sign-in's answer was a ban.
  void pass(const std::string &token, bool banned, const Log &event) {
    if (!due_ && job_.phase.load(std::memory_order_acquire) != 2)
      return;
    auto work = [&] { turn(token, banned, event); };
    if (!crash_detail::guarded(work))
      failed(event);
  }

private:
  std::wstring file() const { return folder_ + L"sbo-crash-report.json"; }
  std::wstring busy() const { return folder_ + L"sbo-crash-report.busy"; }
  void drop() {
    DeleteFileW(file().c_str());
    DeleteFileW((file() + L".tmp").c_str()); // write_text's, when it was cut short.
  }
  void failed(const Log &event) {
    due_ = false;
    drop();
    event("crash report: fault, dropped");
  }
  bool consent() const {
    bool exists = false;
    return sbo::crash::consent(sbo::pose::read_file(folder_ + L"sbo-settings.txt", exists, 1 << 20));
  }

  void make(const std::wstring &saves_dir, bool renamed, const Log &event) {
    if (!consent()) {
      drop();
      return;
    }
    // Made before the parse and deleted after it: one left here means the last start died in between.
    HANDLE latch = CreateFileW(busy().c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (latch == INVALID_HANDLE_VALUE) {
      event("crash report: none at this start, sbo-crash-report.busy was there or could not be made");
      return;
    }
    CloseHandle(latch);
    WIN32_FILE_ATTRIBUTE_DATA waiting{};
    due_ = GetFileAttributesExW(file().c_str(), GetFileExInfoStandard, &waiting) != 0;
    FILETIME now;
    GetSystemTimeAsFileTime(&now);
    if (due_ && sbo::crash::stale(crash_detail::ticks(now), crash_detail::ticks(waiting.ftLastWriteTime))) {
      due_ = false;
      drop();
      event("crash report: older than 7 days, dropped");
    }
    if (!renamed)
      return;
    bool exists = false;
    const std::string log = sbo::pose::read_file(folder_ + L"sbo-link.old.log", exists, sbo::crash::kReadLog);
    const sbo::crash::Run run = sbo::crash::run(log);
    if (run.from.empty())
      return;
    // Unreal's crash folder, else the dump UE4SS writes beside its Mods folder when it takes the crash itself: that
    // one gives the time alone.
    crash_detail::Found crash;
    std::string xml;
    if (!saves_dir.empty()) {
      const std::wstring crashes = saves_dir + L"\\..\\Crashes\\";
      crash = crash_detail::first_in(crashes, L"UE4CC-Windows-*", run);
      if (!crash.stamp.empty())
        xml = sbo::pose::read_file(crashes + crash.name + L"\\CrashContext.runtime-xml", exists, 1 << 20);
    }
    if (crash.stamp.empty())
      crash = crash_detail::first_in(folder_ + L"..\\..\\", L"crash_*.dmp", run);
    if (crash.stamp.empty())
      return;
    const std::string profile = crash_detail::variable(L"USERPROFILE");
    const sbo::crash::Names names = {crash_detail::variable(L"USERNAME"),
                                     profile.substr(profile.find_last_of("\\/") + 1)}; // npos + 1 is 0.
    due_ = sbo::pose::write_text(file(), sbo::crash::body(log, crash.stamp, xml, names));
    if (!due_)
      drop();
    event(due_ ? "crash report: the last run crashed at " + crash.stamp + ", sent at the next SBO sign-in"
               : "crash report: sbo-crash-report.json could not be written");
  }

  // The report into job_.body with its write time, then deleted; false when either fails: then it is not posted.
  bool take() {
    WIN32_FILE_ATTRIBUTE_DATA info{};
    if (!GetFileAttributesExW(file().c_str(), GetFileExInfoStandard, &info))
      return false;
    written_ = info.ftLastWriteTime;
    bool exists = false;
    job_.body = sbo::pose::read_file(file(), exists, 2 << 20);
    return !job_.body.empty() && DeleteFileW(file().c_str());
  }
  // Written back with its first write time, so 7 days end it whatever the server answers.
  bool put_back() {
    if (!sbo::pose::write_text(file(), job_.body))
      return false;
    HANDLE f = CreateFileW(file().c_str(), FILE_WRITE_ATTRIBUTES, 0, nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL,
                           nullptr);
    if (f == INVALID_HANDLE_VALUE)
      return false;
    const bool ok = SetFileTime(f, nullptr, nullptr, &written_);
    CloseHandle(f);
    return ok;
  }

  void turn(const std::string &token, bool banned, const Log &event) {
    due_ = false; // First: after a fault below nothing runs again.
    sbo::crash::Look look;
    look.answered = job_.phase.load(std::memory_order_acquire) == 2;
    job_.phase.store(0, std::memory_order_relaxed);
    look.status = job_.answer.status;
    look.token = !token.empty(), look.banned = banned;
    look.consent = (look.answered || look.token) && consent(); // The settings are read only when they decide.
    look.taken = !look.answered && look.consent && take();
    const std::string http = "http " + std::to_string(look.status);
    switch (sbo::crash::step(look)) {
    case sbo::crash::Step::wait:
      due_ = true;
      return;
    case sbo::crash::Step::post:
      job_.path = sbo::crash::kPath;
      job_.token = token;
      if (start(job_))
        return; // The body stays for put_back().
      job_.token.clear();
      if (put_back())
        event("crash report: no thread for it, kept for the next start");
      else
        drop();
      break;
    case sbo::crash::Step::keep:
      if (put_back()) {
        event("crash report: " + http + ", kept for the next start");
      } else {
        drop();
        event("crash report: " + http + ", could not be kept");
      }
      break;
    case sbo::crash::Step::drop:
      drop();
      event(!look.answered         ? std::string("crash report: dropped, ") + (token.empty() ? "banned" : "turned off")
            : look.status == 200 ? std::string("crash report: sent (200)")
            : look.status        ? "crash report: " + http + ", dropped"
                                 : std::string("crash report: no answer, dropped"));
      break;
    case sbo::crash::Step::stop:
      event("crash report: not sent, its file could not be read and deleted");
      break;
    }
    job_.body = std::string();
  }

  std::wstring folder_;
  bool due_ = false; // A report waits in its file for a sign-in.
  FILETIME written_{};
  RealmJob job_;
};

} // namespace sbo::net
