// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/crash/report.h: the consent line, the crashed run's window in its log, the cleaned text, what is taken out,
// the report's body, the answers that keep it, its age and each step of the pass.
#include "online/crash/report.h"

#include <cassert>
#include <cstdio>
#include <string>
#include <vector>

using namespace sbo::crash;

namespace {
const Names kAna = {"Ana"};
bool has(const std::string &text, const std::string &part) { return text.find(part) != std::string::npos; }
std::string utf8(uint32_t c) {
  std::string s;
  if (c < 0x80)
    s += char(c);
  else if (c < 0x800)
    s += char(0xc0 | c >> 6), s += char(0x80 | (c & 63));
  else if (c < 0x10000)
    s += char(0xe0 | c >> 12), s += char(0x80 | (c >> 6 & 63)), s += char(0x80 | (c & 63));
  else
    s += char(0xf0 | c >> 18), s += char(0x80 | (c >> 12 & 63)), s += char(0x80 | (c >> 6 & 63)),
        s += char(0x80 | (c & 63));
  return s;
}

void consents() {
  assert(!consent("") && !consent("crash_reports=ask") && !consent("crash_reports=off\n"));
  assert(consent("crash_reports=on") && consent("chat=off\r\n Crash_Reports = ON\r\nbike=on\r\n"));
  assert(consent("\xef\xbb\xbf" "crash_reports=on\n"));
  assert(!consent("# crash_reports=on\n") && !consent("crash_reports_x=on\n") && !consent("crash_reports on\n"));
  assert(!consent("crash_reports=on\ncrash_reports=off\n") && consent("crash_reports=on\ncrash_reports=maybe\n"));
  assert(!consent("crash_reports=on please\n") && !consent("x crash_reports=on\n"));
}

const std::string kRun =
    "2026-12-25T07:30:34.098Z run a74f80ac mod 0.12 protocol 37 exe C:\\SB\\SB.exe stamp 6ad8eff1\r\n";
const std::string kExit = "2026-12-25T07:36:24.326Z worker stopped: process exit";
void runs() {
  const Run closed = run(kRun + "2026-12-25T07:30:35.000Z #1 engine on\r\n" + kExit + "\r\n");
  assert(closed.from == "2026-12-25T07:30:34.098Z" && closed.to == "2026-12-25T07:36:24.326Z");
  assert(inside(closed, "2026-12-25T07:31:00.000Z") && inside(closed, closed.from) && inside(closed, closed.to));
  assert(!inside(closed, "2026-12-25T07:30:34.097Z") && !inside(closed, "2026-12-25T07:36:24.327Z"));
  assert(run(kRun + kExit + " (after a fault)\r\n").to == closed.to);
  const Run open = run(kRun + "2026-12-25T07:30:35.000Z #1 engine on\r\n");
  assert(open.to.empty() && inside(open, "2027-01-01T00:00:00.000Z") && !inside(open, "2026-12-25T07:30:00.000Z"));
  // A chat line that holds the words is no exit line, nor is an exit line that is not the last.
  assert(run(kRun + "2026-12-25T07:30:35.000Z #1 Eve: worker stopped: process exit\r\n").to.empty());
  assert(run(kRun + kExit + "\r\n2026-12-25T07:37:00.000Z #9 more\r\n").to.empty());
  for (const char *broken : {"", "\r\n", "run a74f80ac\r\n", "2026-12-25 07:30:34.098  run\r\n", "2026-12-25T07:30"})
    assert(!inside(run(broken), "2026-12-25T07:31:00.000Z") && !inside(run(broken), ""));

  // The log stops at 1 MiB; its last two lines come after that, and the read holds them.
  std::string capped = kRun;
  while (capped.size() < (size_t(1) << 20) - 40)
    capped += "2026-12-25T07:30:35.000Z #1 x\r\n";
  capped += "2026-12-25T07:36:00.000Z log capped at 1 MB: sbo report still lists the last 100 events\r\n" + kExit +
            " (after a fault)\r\n";
  assert(capped.size() > (size_t(1) << 20) && run(capped.substr(0, kReadLog)).to == closed.to);
}

void tails() {
  assert(tail("a\nb\n", 10) == "a\nb\n" && tail("a\nb\n", 4) == "a\nb\n" && tail("", 4).empty());
  assert(tail("aaa\nbbb\nccc\n", 9) == "bbb\nccc\n" && tail("aaa\nbbb\nccc\n", 8) == "bbb\nccc\n");
  assert(tail("aaa\nbbb\nccc\n", 7) == "ccc\n" && tail("aaaaaaaa", 4).empty()); // No line start: nothing.
}

void cleans() {
  assert(clean("a\tb\r\nc\n") == "a\tb\nc\n" && clean(std::string("a\0b", 3)) == "ab");
  assert(clean("\x1b[31mred") == "[31mred");
  // SBO-Server's REFUSED list (api/src/bugs.ts): the ends of each range go, their neighbours stay.
  const std::vector<std::pair<uint32_t, uint32_t>> gone = {
      {0x0, 0x8},         {0xb, 0x1f},       {0x7f, 0x9f},     {0xad, 0xad},     {0x34f, 0x34f},   {0x61c, 0x61c},
      {0x115f, 0x1160},   {0x180e, 0x180e},  {0x200b, 0x200f}, {0x2028, 0x202e}, {0x2060, 0x206f}, {0x3164, 0x3164},
      {0xfdd0, 0xfdef},   {0xfeff, 0xfeff},  {0xffa0, 0xffa0}, {0xfff9, 0xfffb}, {0x1d173, 0x1d17a},
      {0xe0000, 0xe007f}, {0xfffe, 0xffff},  {0x1fffe, 0x1ffff}, {0x10fffe, 0x10ffff}};
  for (const auto &[first, last] : gone) {
    assert(clean("a" + utf8(first) + utf8(last) + "b") == "ab");
    if (first && first != 0xe0000) // U+DFFFF, the end of its plane, goes too.
      assert(clean(utf8(first - 1)) == utf8(first - 1));
    if (last < 0xffff || (last > 0xffff && last < 0x10ffff))
      assert(clean(utf8(last + 1)) == utf8(last + 1));
  }
  assert(clean("Zo\xc3\xab \xf0\x9f\x98\x80") == "Zo\xc3\xab \xf0\x9f\x98\x80");
  assert(clean("a\xff" "b") == "a?b" && clean("a\xe2\x82") == "a??" && clean("a\xe2\x82" "b") == "a??b");
  assert(clean("\xc0\xaf") == "??" && clean("\xe0\x80\xaf") == "???"); // Overlong.
  assert(clean("\xed\xa0\x80") == "???");                               // A surrogate.
  assert(clean("\xf4\x90\x80\x80") == "????" && clean("\xf5") == "?"); // Past U+10FFFF.
}

void scrubs() {
  assert(scrub("exe C:\\Users\\Bo\\AppData\\x", {}) == "exe C:\\Users\\***\\AppData\\x");
  assert(scrub("c:/users/Ana Lee/x", {}) == "c:/users/***/x");
  assert(scrub("C:\\\\Users\\\\ANA~1\\\\x", {}) == "C:\\\\Users\\\\***\\\\x");
  assert(scrub("Z:\\home\\ana\\x", {}) == "Z:\\home\\***\\x" && scrub("/home/ana/x", {}) == "/home/***/x");
  assert(scrub("D:\\Profiles\\Zo\xc3\xab\\AppData\\Local", {}) == "D:\\Profiles\\***\\AppData\\Local");
  assert(scrub("saves C:\\Users\\Ana\nnext\n", {}) == "saves C:\\Users\\***\nnext\n");
  assert(scrub("a \"C:\\Users\\Ana\" b", {}) == "a \"C:\\Users\\***\" b");
  assert(scrub("Z:\\run\\media\\bo\\SD\\x", {}) == "Z:\\run\\media\\***\\SD\\x");
  assert(scrub("/media/bo/x", {}) == "/media/***/x");
  assert(scrub("D:\\ANA\\Games\\x and E:/ana", kAna) == "D:\\***\\Games\\x and E:/***");
  assert(scrub("D:\\Zo\xc3\xab\\x\n/Eve/y", {"Zo\xc3\xab", "eve"}) == "D:\\***\\x\n/***/y");
  // No whole path part, no path, or an empty name: nothing changes.
  for (const char *same : {"D:\\Anatol\\x", "D:\\Banana\\Ana2\\x", "Users online: 3", "Ana joined", "home", "a\n\nb\n"})
    assert(scrub(same, {"Ana", ""}) == same);
  assert(scrub("D:\\\\x//y\\", {""}) == "D:\\\\x//y\\");
  const std::string once = scrub("C:\\Users\\Ana\\AppData\\Ana", kAna);
  assert(once == "C:\\Users\\***\\AppData\\***" && scrub(once, kAna) == once);
}

// The line shapes of glue/steam.cpp's log_paks and write_header, of link/core/messages.inc's paks case and of
// online/saves/watch.h's note().
void mods() {
  const std::string at = "2026-12-25T07:30:34.107Z ";
  assert(unlisted(at + "paks 22 beyond the base game, hash 13933768466790369104: ~mods/a b.pak, x/dekcns_p.pak (not "
                       "compared)...\n" + at + "mod assets 1531 indexed in 22 .utoc files\n") ==
         at + "paks 22 beyond the base game, hash 13933768466790369104\n" + at +
             "mod assets 1531 indexed in 22 .utoc files\n");
  assert(unlisted(at + "paks 0 beyond the base game, hash 5\n") == at + "paks 0 beyond the base game, hash 5\n");
  assert(unlisted(at + "loaded xinput1_3.dll=C:\\Program Files (x86)\\My Mod\\xinput1_3.dll dinput8.dll=none "
                       "dwmapi.dll=D:/G/dwmapi.dll steam_api64.dll=Z:\\s d\\steam_api64.dll") ==
         at + "loaded xinput1_3.dll=xinput1_3.dll dinput8.dll=none dwmapi.dll=dwmapi.dll "
              "steam_api64.dll=steam_api64.dll");
  assert(unlisted(at + "#7 Bo has mods we lack (2 ~mods/a,~mods/b) and mods we have in another version (1 "
                       "~mods/c)\n") ==
         at + "#7 Bo has mods we lack\n");
  assert(unlisted("a\n\nb") == "a\n\nb");
  // The save watcher lists every file under SaveGames: another mod's file or folder there loses its name.
  const std::string id = "76561198000000001\\";
  for (const std::string &name : {id + "StellarBladeOnln00.sav", id + "Backup\\StellarBladeSetting_Old.sav",
                                  id + "StellarCoopSaves.txt", std::string("StellarBladeSave00.sav")})
    for (const char *what : {"added ", "changed ", "removed "}) {
      const std::string line = at + "save " + what + name + " size=1200\n";
      assert(unlisted(line) == line);
    }
  for (const std::string &name : {id + "ASKeyholeDressSaveData.sav", id + "Mods\\Some One\\MOD0.sav", id + "a size=1 b",
                                  id + "Some Mod\\StellarBladeSave00.sav", std::string("DekCNS.sav")})
    assert(unlisted(at + "save added " + name + " size=1200\n" + at + "save changed " + name + " size=1200->1201\n" +
                    at + "save removed " + name + " size=1201\n") ==
           at + "save added *** size=1200\n" + at + "save changed *** size=1200->1201\n" + at +
               "save removed *** size=1201\n");
}

const std::string kStamp = "2026-12-25T07:31:00.000Z";
void descriptions() {
  const std::string xml =
      "<CrashType>Crash</CrashType>\n<ErrorMessage>Unhandled 76561198000000001 in C:\\Users\\Bo\\x</ErrorMessage>\n"
      "<SecondsSinceStart>177</SecondsSinceStart>\n<CommandLine>SECRET1</CommandLine>\n<UserName>SECRET2</UserName>\n"
      "<MachineId>SECRET3</MachineId>\n<LoginId>SECRET4</LoginId>\n<EpicAccountId>SECRET5</EpicAccountId>\n"
      "<PCallStackHash>341BBF</PCallStackHash>\n<PCallStack>\nSB-Win64-Shipping 0x1 + 2\n"
      "UE4SS   0x1 + 3\n</PCallStack>\n"
      "<RHI.AdapterName>RTX 3080</RHI.AdapterName>\n<RHI.UserDriverVersion>621.47</RHI.UserDriverVersion>\n";
  const std::string w = words(kRun, kStamp, xml, kAna);
  assert(w == "2026-12-25T07:30:34.098Z run a74f80ac mod 0.12 protocol 37 exe C:\\SB\\SB.exe stamp 6ad8eff1\n"
              "crashed 2026-12-25T07:31:00.000Z\nCrashType: Crash\nSecondsSinceStart: 177\nPCallStackHash: 341BBF\n"
              "RHI.AdapterName: RTX 3080\nRHI.UserDriverVersion: 621.47\n"
              "ErrorMessage: Unhandled ***0001 in C:\\Users\\***\\x\nPCallStack:\nSB-Win64-Shipping 0x1 + 2\n"
              "UE4SS   0x1 + 3\n");
  // The game's real prefix holds this PC's IP address (IPv4 here, empty on some starts); only its engine part stays.
  for (const char *ip : {"192.0.2.7", "2001:db8::7", ""}) {
    const std::string real = "<ErrorMessage>UnknownJiraID+" + std::string(ip) +
                             "+++UE4+Release-4.26-CL-0+Unhandled Exception: EXCEPTION_ACCESS_VIOLATION</ErrorMessage>";
    assert(words(kRun, kStamp, real, kAna) ==
           w.substr(0, w.find("CrashType")) +
               "ErrorMessage: UE4+Release-4.26-CL-0+Unhandled Exception: EXCEPTION_ACCESS_VIOLATION\n");
  }
  // A module that is not the game's, SBO's, UE4SS's or Windows' can be a mod: its name goes, its place stays.
  const std::string calls = "<PCallStack>\nNice Outfit   0x1 + 2\nntdll 0x3 + 4\nNice Outfit\n</PCallStack>";
  assert(has(words(kRun, kStamp, calls, kAna), "PCallStack:\nother 0x1 + 2\nntdll 0x3 + 4\nother\n"));
  assert(words(kRun, kStamp, "", kAna) == w.substr(0, w.find("CrashType")));
  assert(words(kRun, kStamp, "<CrashType>cut", kAna) == w.substr(0, w.find("CrashType")));

  std::string stack;
  for (int i = 0; i < 200; ++i)
    stack += "ntdll 0x00007ff6 + " + std::to_string(1000 + i) + "\n";
  const std::string many = words(kRun, kStamp, "<PCallStack>" + stack + "</PCallStack>", kAna);
  assert(many.size() <= kMaxWords && many.size() > kMaxWords - 40 && many.back() == '\n' && has(many, "+ 1001\n"));
  std::string wide;
  for (int i = 0; i < 2000; ++i)
    wide += "\xc3\xab";
  for (const char *pad : {"", "x"}) {
    const std::string cut = words(kRun, kStamp, "<ErrorMessage>" + (pad + wide) + "</ErrorMessage>", kAna);
    assert(cut.size() <= kMaxWords && cut.size() > kMaxWords - 3 && clean(cut) == cut);
  }
}

void bodies() {
  assert(body("2026-12-25T07:30:34.098Z run \"x\"\r\n", kStamp, "", kAna) ==
         "{\"reason\":\"crash\",\"description\":\"2026-12-25T07:30:34.098Z run \\\"x\\\"\\u000acrashed "
         "2026-12-25T07:31:00.000Z\\u000a\",\"logs\":[{\"name\":\"sbo-link.old.log\",\"text\":"
         "\"2026-12-25T07:30:34.098Z run \\\"x\\\"\\u000a\"}]}");
  // The log's text passes every rule too.
  const std::string b = body(kRun + "x D:\\Ana\\g 76561198000000001\nC:\\Users\\Bo\\y\nq beyond the base game, hash 5: "
                                    "~mods/a.pak\n", kStamp, "", kAna);
  assert(has(b, "x D:\\\\***\\\\g ***0001\\u000aC:\\\\Users\\\\***\\\\y\\u000aq beyond the base game, hash 5\\u000a"));
  // Never over the server's 2 MiB: every byte escaped, and names that grow when they are taken out.
  assert(body(kRun + std::string(kMaxLog, '\n'), kStamp, "", kAna).size() < (size_t(2) << 20));
  std::string grows;
  while (grows.size() < 2 * kMaxLog)
    grows += "\\a\\a\\a\\a\\a\\a\\a\\a\n";
  const std::string big = body(kRun + grows, kStamp, "", {"a"});
  assert(big.size() < (size_t(2) << 20) && has(big, "\"text\":\"\\\\***\\\\***") && !has(big, "\\\\a"));
}

void answers() {
  for (int status : {401, 408, 409, 429, 500, 503, 507})
    assert(keep(status));
  for (int status : {0, 200, 204, 302, 400, 403, 404, 413, 502, 504})
    assert(!keep(status));
  const uint64_t day = 864000000000ULL, now = 1000 * day; // FILETIME's 100 ns.
  assert(!stale(now, now) && !stale(now, now - 7 * day) && stale(now, now - 7 * day - 1) && !stale(now, now + day));
}

void steps() {
  Look l;
  assert(step(l) == Step::wait); // Nobody signed in.
  l.consent = l.taken = true;
  assert(step(l) == Step::wait);
  l.banned = true;
  assert(step(l) == Step::drop);
  l = {};
  l.token = true;
  assert(step(l) == Step::drop); // Turned off since.
  l.taken = true;
  assert(step(l) == Step::drop);
  l.consent = true, l.taken = false;
  assert(step(l) == Step::stop); // Its file is gone or could not be deleted: no post.
  l.taken = true;
  assert(step(l) == Step::post);
  l = {};
  l.answered = l.consent = true, l.status = 429;
  assert(step(l) == Step::keep);
  l.consent = false;
  assert(step(l) == Step::drop); // Turned off during the post: nothing is written back.
  l.consent = true;
  for (int status : {0, 200, 400, 502})
    l.status = status, assert(step(l) == Step::drop);
}
} // namespace

int main() {
  consents();
  runs();
  tails();
  cleans();
  scrubs();
  mods();
  descriptions();
  bodies();
  answers();
  steps();
  std::puts("crash_report_test ok");
  return 0;
}
