// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The crash report of the run before this one, made and sent only with crash_reports=on in sbo-settings.txt: the
// consent line, the run's window in its sbo-link.log, the body for POST /v1/bug-reports (SBO-Server docs/api.md) with
// the Windows user name, the installed mods and the PC's IP address taken out and SteamIDs and join codes masked, and
// what each pass does with it.
// glue/crash.h finds the crash, keeps the body in kFile and posts it. Pure:
// tests/native/online/crash/report_test.cpp checks it.
#pragma once

#include "link/protocol.h" // masked

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace sbo::crash {

constexpr char kFile[] = "sbo-crash-report.json", kPath[] = "/v1/bug-reports", kLogName[] = "sbo-link.old.log";
// The end of the log and the description (the server takes 2000 characters), in bytes. Each byte is at most 6 in JSON.
constexpr size_t kMaxLog = 256u << 10, kMaxWords = 2000;
static_assert(6 * (kMaxLog + kMaxWords) + 256 < (2u << 20), "the server takes a body of 2 MiB at most");
// Read of the old log: glue/steam.cpp's kLogCap (1 MiB) and the last lines written past it, the exit line among them.
constexpr size_t kReadLog = (1u << 20) + 4096;
// What is taken out of the paths: the Windows user name and her profile folder's name.
using Names = std::vector<std::string>;

namespace crash_detail {
inline bool separator(char c) { return c == '\\' || c == '/'; }
inline bool blank(char c) { return c == ' ' || (c >= '\t' && c <= '\r'); }
inline std::string lower(std::string_view t) {
  std::string out(t);
  for (char &c : out)
    if (c >= 'A' && c <= 'Z')
      c = char(c + 32);
  return out;
}
inline std::string_view trim(std::string_view t) {
  while (!t.empty() && blank(t.front()))
    t.remove_prefix(1);
  while (!t.empty() && blank(t.back()))
    t.remove_suffix(1);
  return t;
}
// The next line of text without its line end; text moves past it. ended: the line had one.
inline std::string_view next_line(std::string_view &text, bool &ended) {
  const size_t end = text.find('\n');
  ended = end != std::string_view::npos;
  const std::string_view line = text.substr(0, end);
  text.remove_prefix(ended ? end + 1 : text.size());
  return line;
}
// The 24 characters of glue/steam.cpp's utc_stamp() at the start of a line, then a space; "" for any other start.
inline std::string stamp_of(std::string_view line) {
  constexpr std::string_view shape = "0000-00-00T00:00:00.000Z ";
  if (line.size() < shape.size())
    return {};
  for (size_t i = 0; i < shape.size(); ++i)
    if (shape[i] == '0' ? line[i] < '0' || line[i] > '9' : line[i] != shape[i])
      return {};
  return std::string(line.substr(0, 24));
}
// SBO-Server's REFUSED list (api/src/bugs.ts): controls but tab and line feed, and marks that show nothing.
inline bool refused(uint32_t c) {
  constexpr uint32_t ranges[][2] = {
      {0x0, 0x8},       {0xb, 0x1f},      {0x7f, 0x9f},     {0xad, 0xad},     {0x34f, 0x34f},     {0x61c, 0x61c},
      {0x115f, 0x1160}, {0x180e, 0x180e}, {0x200b, 0x200f}, {0x2028, 0x202e}, {0x2060, 0x206f},   {0x3164, 0x3164},
      {0xfdd0, 0xfdef}, {0xfeff, 0xfeff}, {0xffa0, 0xffa0}, {0xfff9, 0xfffb}, {0x1d173, 0x1d17a}, {0xe0000, 0xe007f}};
  for (const auto &r : ranges)
    if (c >= r[0] && c <= r[1])
      return true;
  return (c & 0xfffe) == 0xfffe; // The last two code points of every plane.
}
// The first UTF-8 character of t: its bytes and its code point; 0 bytes when t does not start with a valid one.
inline size_t decode(std::string_view t, uint32_t &c) {
  const auto at = [&](size_t i) { return static_cast<unsigned char>(t[i]); };
  const size_t n = at(0) < 0x80 ? 1 : (at(0) >> 5) == 6 ? 2 : (at(0) >> 4) == 14 ? 3 : (at(0) >> 3) == 30 ? 4 : 0;
  if (!n || n > t.size())
    return 0;
  c = n == 1 ? at(0) : at(0) & (0x7f >> n);
  for (size_t i = 1; i < n; ++i) {
    if ((at(i) & 0xc0) != 0x80)
      return 0;
    c = c << 6 | (at(i) & 0x3f);
  }
  constexpr uint32_t least[] = {0, 0, 0x80, 0x800, 0x10000};
  return c < least[n] || c > 0x10ffff || (c >= 0xd800 && c <= 0xdfff) ? 0 : n;
}
// The text of one tag of a CrashContext.runtime-xml, as written there; "" without it.
inline std::string_view tag(std::string_view xml, const std::string &name) {
  const std::string open = "<" + name + ">";
  const size_t at = xml.find(open);
  if (at == std::string_view::npos)
    return {};
  const size_t from = at + open.size(), end = xml.find("</" + name + ">", from);
  return end == std::string_view::npos ? std::string_view() : trim(xml.substr(from, end - from));
}
// online.crash's copy of online/staff/staff.h's quoted() (December 2026): online.staff owns its own; a fix there does
// not reach it. A JSON string of t with its quote, backslash and control bytes escaped.
inline std::string quoted(std::string_view t) {
  std::string out = "\"";
  for (char c : t) {
    if (c == '"' || c == '\\') {
      out += '\\', out += c;
    } else if (static_cast<unsigned char>(c) < 0x20) {
      char esc[7];
      std::snprintf(esc, sizeof esc, "\\u%04x", unsigned(static_cast<unsigned char>(c)));
      out += esc;
    } else {
      out += c;
    }
  }
  return out + "\"";
}
} // namespace crash_detail

// Whether the last crash_reports line of sbo-settings.txt that reads ask, on or off reads on: names and values in any
// case, a BOM and CRs skipped, as core/settings_file.lua and core/link.lua read it.
inline bool consent(std::string_view settings) {
  using namespace crash_detail;
  if (settings.substr(0, 3) == "\xef\xbb\xbf")
    settings.remove_prefix(3);
  bool on = false, ended = false;
  while (!settings.empty()) {
    const std::string_view line = next_line(settings, ended);
    const size_t equals = line.find('=');
    if (equals == std::string_view::npos || lower(trim(line.substr(0, equals))) != "crash_reports")
      continue;
    const std::string value = lower(trim(line.substr(equals + 1)));
    if (value == "ask" || value == "on" || value == "off")
      on = value == "on";
  }
  return on;
}

// A run's window, as UTC stamps: from its log's first line ("": unknown) to its exit line ("": it has none).
struct Run {
  std::string from, to;
};
inline Run run(std::string_view log) {
  using namespace crash_detail;
  Run r;
  r.from = stamp_of(log.substr(0, log.find('\n')));
  while (!log.empty() && blank(log.back()))
    log.remove_suffix(1);
  const size_t end = log.rfind('\n');
  const std::string_view last = end == std::string_view::npos ? log : log.substr(end + 1);
  // DllMain's last line (glue/steam.cpp), with " (after a fault)" when the link had stopped.
  constexpr std::string_view exit = " worker stopped: process exit";
  if (const std::string stamp = stamp_of(last); !stamp.empty() && last.substr(stamp.size(), exit.size()) == exit)
    r.to = stamp;
  return r;
}
// shortcut: a run killed with no exit line, then a crash of a run without SBO, blames the killed run; compare
// SecondsSinceStart if it ever matters.
inline bool inside(const Run &r, std::string_view stamp) {
  return !r.from.empty() && stamp >= r.from && (r.to.empty() || stamp <= r.to);
}

// The end of the log from a line start, max bytes at most; "" when its last line is longer.
inline std::string tail(std::string_view log, size_t max) {
  if (log.size() <= max)
    return std::string(log);
  const size_t at = log.find('\n', log.size() - max - 1);
  return at == std::string_view::npos ? std::string() : std::string(log.substr(at + 1));
}

// Text the server takes: each byte that is no valid UTF-8 as '?', each character it refuses dropped, CRs too.
inline std::string clean(std::string_view text) {
  std::string out;
  out.reserve(text.size());
  while (!text.empty()) {
    uint32_t c = 0;
    const size_t n = crash_detail::decode(text, c);
    if (!n)
      out += '?';
    else if (!crash_detail::refused(c))
      out += text.substr(0, n);
    text.remove_prefix(n ? n : 1);
  }
  return out;
}

// Paths without the user: *** for a path part that is one of names in any case, that follows Users, home or media, or
// that stands before AppData. A part ends at a run of \ or /, at a double quote or at the line's end.
inline std::string scrub(std::string_view text, const Names &names) {
  using namespace crash_detail;
  Names lowered;
  for (const std::string &name : names)
    if (!name.empty())
      lowered.push_back(lower(name));
  std::string out, before; // before: the part left of this one across a separator, itself after a separator.
  bool after = false;      // A separator stands before this part.
  for (size_t at = 0;;) {
    const size_t end = std::min(text.find_first_of("\\/\"\n", at), text.size());
    size_t next = end;
    while (next < text.size() && separator(text[next]))
      ++next;
    const std::string part = lower(text.substr(at, end - at));
    const bool path = after || next > end;
    bool hide = !part.empty() && (before == "users" || before == "home" || before == "media");
    for (const std::string &name : lowered)
      hide = hide || (path && part == name);
    if (!hide && !part.empty() && next > end) {
      const size_t stop = std::min(text.find_first_of("\\/\"\n", next), text.size());
      hide = lower(text.substr(next, stop - next)) == "appdata";
    }
    out += hide ? std::string_view("***") : text.substr(at, end - at);
    if (end == text.size())
      return out;
    before = after && next > end ? part : std::string();
    after = next > end;
    if (next == end) // A quote or a line end.
      ++next;
    out += text.substr(end, next - end);
    at = next;
  }
}

// The log's lines without the installed mods: the paks line keeps its count and hash (glue/steam.cpp's log_paks), the
// loaded line each DLL's file name (its write_header), a friend's line of mods that differ no names (link/core/), a
// save watcher's line (online/saves/watch.h) the name only of a file of the game or SBO in the folders they use.
inline std::string unlisted(std::string_view text) {
  constexpr std::string_view paks = " beyond the base game, hash ", differ = " has mods we lack", dll = ".dll=";
  std::string out;
  bool ended = false;
  while (!text.empty()) {
    std::string line(crash_detail::next_line(text, ended));
    size_t name = 0;
    for (const char *what : {" save added ", " save changed ", " save removed "})
      if (!crash_detail::stamp_of(line).empty() && line.find(what) == 24)
        name = 24 + std::string_view(what).size();
    if (name) {
      const size_t size = std::max(name, std::min(line.rfind(" size="), line.size()));
      const std::string file = line.substr(name, size - name);
      const size_t base = file.rfind('\\') + 1; // 0 without a folder.
      // The account's folder is digits.
      const std::string folder = file.substr(0, base).erase(0, std::min(file.find_first_not_of("0123456789"), base));
      if ((file.compare(base, 12, "StellarBlade") != 0 && file.compare(base, 11, "StellarCoop") != 0) ||
          (!folder.empty() && folder != "\\" && folder != "\\Backup\\"))
        line.replace(name, size - name, "***");
    } else if (size_t at = line.find(paks); at != std::string::npos) {
      at += paks.size();
      while (at < line.size() && line[at] >= '0' && line[at] <= '9')
        ++at;
      line.resize(at);
    } else if (at = line.find(differ); at != std::string::npos) {
      line.resize(at + differ.size());
    } else if (line.find(" loaded ") != std::string::npos) {
      for (at = line.find(dll); at != std::string::npos; at = line.find(dll, at)) {
        at += dll.size();
        // The value ends at the space before the next name, or with the line.
        const size_t next = line.find(dll, at);
        const size_t end = next == std::string::npos ? line.size() : line.rfind(' ', next);
        if (end == std::string::npos || end < at)
          continue;
        const size_t slash = line.substr(at, end - at).find_last_of("\\/");
        if (slash != std::string::npos)
          line.erase(at, slash + 1);
      }
    }
    out += line;
    if (ended)
      out += '\n';
  }
  return out;
}

namespace crash_detail {
inline std::string safe(std::string_view text, const Names &names) {
  return masked(scrub(unlisted(clean(text)), names));
}
// The ErrorMessage from its engine version on: "UnknownJiraID+<the PC's IP address>+++UE4+Release-4.26-CL-0+<text>".
inline std::string_view addressless(std::string_view message) {
  const size_t at = message.find("+UE4+");
  return at == std::string_view::npos ? message : message.substr(at + 1);
}
// A call stack line, "<module> 0x<base> + <offset>", with "other" for a module that can be a mod's own DLL.
inline std::string known_module(std::string_view line) {
  const size_t at = std::min(line.rfind(" 0x"), line.size());
  const std::string name = lower(trim(line.substr(0, at)));
  for (const char *known :
       {"",             "sb-win64-shipping", "stellarbladeonline", "ue4ss",        "unknown",        "ntdll",
        "kernel32",     "kernelbase",        "user32",             "win32u",       "gdi32",          "combase",
        "ole32",        "ucrtbase",          "msvcrt",             "vcruntime140", "vcruntime140_1", "msvcp140",
        "d3d11",        "d3d12",             "d3d12core",          "dxgi",         "nvwgf2umx",      "amdxx64",
        "xaudio2_7",    "x3daudio1_7",       "physx3_x64",         "steam_api64",  "steamclient64"})
    if (name == known)
      return std::string(line);
  return "other" + std::string(line.substr(at));
}
} // namespace crash_detail

// The description, kMaxWords bytes at most: the run's line of its log, the crash's time, then the seven tags of the
// CrashContext.runtime-xml that say what crashed (none for a UE4SS dump, xml ""), as much of its call stack as fits last.
inline std::string words(std::string_view log, std::string_view stamp, std::string_view xml, const Names &names) {
  using namespace crash_detail;
  std::string out = safe(log.substr(0, log.find('\n')), names) + "\ncrashed " + std::string(stamp) + "\n";
  for (const char *name : {"CrashType", "SecondsSinceStart", "PCallStackHash", "RHI.AdapterName",
                           "RHI.UserDriverVersion", "ErrorMessage"})
    if (const std::string value = safe(addressless(tag(xml, name)), names); !value.empty())
      out += std::string(name) + ": " + value + "\n";
  if (out.size() > kMaxWords) {
    size_t n = kMaxWords;
    while (n && (static_cast<unsigned char>(out[n]) & 0xc0) == 0x80) // Never inside a character.
      --n;
    out.resize(n);
    return out;
  }
  const std::string stack = safe(tag(xml, "PCallStack"), names);
  std::string_view rest = stack;
  std::string line = "PCallStack:\n";
  for (bool ended = false; !stack.empty() && out.size() + line.size() <= kMaxWords;) {
    out += line;
    if (rest.empty())
      break;
    line = known_module(next_line(rest, ended)) + "\n";
  }
  return out;
}

// The body of the post, which is the text of kFile too.
inline std::string body(std::string_view log, std::string_view stamp, std::string_view xml, const Names &names) {
  using namespace crash_detail;
  // Cut again: a name shorter than *** makes the text grow.
  const std::string text = tail(safe(tail(log, kMaxLog), names), kMaxLog);
  return "{\"reason\":\"crash\",\"description\":" + quoted(words(log, stamp, xml, names)) +
         ",\"logs\":[{\"name\":" + quoted(kLogName) + ",\"text\":" + quoted(text) + "}]}";
}

// An answer that proves the server stored nothing and that a later start may change: the report waits for it.
inline bool keep(int status) {
  return status == 401 || status == 408 || status == 409 || status == 429 || status == 500 || status == 503 ||
         status == 507;
}

// A waiting report written more than 7 days ago; both times as FILETIME counts them, in 100 ns.
inline bool stale(uint64_t now, uint64_t written) { return now > written && now - written > 7 * 864000000000ULL; }

// What the worker does with a waiting report at a pass. wait: nobody has signed in. post: send it, its file is taken.
// keep: write it back for the next start. drop: delete it. stop: no post at this start, the file stays as it is.
enum class Step { wait, post, keep, drop, stop };
struct Look {
  bool token = false, banned = false; // The SBO sign-in's, which another part asked for.
  bool consent = false;               // crash_reports=on, read at this pass.
  bool taken = false;                 // The file was read and deleted: a report never goes twice.
  bool answered = false;              // The post ended, with status (0: no answer, which may have stored it).
  int status = 0;
};
inline Step step(const Look &l) {
  if (l.answered)
    return l.consent && keep(l.status) ? Step::keep : Step::drop;
  if (!l.token)
    return l.banned ? Step::drop : Step::wait;
  if (!l.consent)
    return Step::drop;
  return l.taken ? Step::post : Step::stop;
}

} // namespace sbo::crash
