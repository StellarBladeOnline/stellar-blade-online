// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online request's sequence (online/saves/request.h) on a fake worker view: the refusals of the ask, the template
// asked, then the shell written, put, the name switched and the pick held in that order; a refusal at each later step
// stops the ones after it; "saves online off" drops a write not done yet. "saves online play": refused with the name
// not on Onln, with no template read this game run, without sbo-online.txt or with a refused file; else the file
// written into the kept template, the reload's guard asked, put, then the reload asked for the zone, in that order. A
// guard that says no puts nothing. "saves online back": on Onln
// only. The title pass: the name back to the one before the switch, the pick released and the slot list asked, once a
// title visit, never while a connect runs (from the switch until a save is loaded or "saves online off"): Continue
// chosen and the title seen again with load mode 0 (SB's fade, a slot popup) keeps the connect.
#include "online/saves/request.h"

#include <cassert>
#include <cstdio>

namespace sh = sbo::online_shell;
namespace sc = sbo::shortcut;

namespace {
std::string i32(int32_t v) { return std::string(reinterpret_cast<const char *>(&v), 4); }
std::string fs(const std::string &s) { return i32(int32_t(s.size() + 1)) + s + std::string(1, '\0'); }
std::string tag(const std::string &name, const std::string &type, const std::string &extra, const std::string &value) {
  return fs(name) + fs(type) + i32(int32_t(value.size())) + i32(0) + extra + std::string(1, '\0') + value;
}
const std::string kNone = fs("None");
std::string name_prop(const std::string &n, const std::string &v) { return tag(n, "NameProperty", "", fs(v)); }
std::string int_prop(const std::string &n, int32_t v) { return tag(n, "IntProperty", "", i32(v)); }
std::string guid(const std::string &n, char g) {
  return tag(n, "StructProperty", fs("Guid") + std::string(16, '\0'), std::string(16, g));
}
// The smallest template write() takes (built as shell_test.cpp's): an SBSaveGame with MapName, a PlayerActor and one
// inventory entry.
std::string template_save() {
  const std::string inst = guid("SavedGuid", 'a') + guid("PocketGuid", 'b') + name_prop("ItemAlias", "BetaCrystal") +
                           int_prop("ItemCount", 5) + int_prop("ItemChargeCount", 5) + kNone;
  const std::string elem = name_prop("ItemAlias", "None") +
                           tag("ItemInstance", "StructProperty", fs("SBItemInstance") + std::string(16, '\0'), inst) +
                           kNone;
  const std::string inner = fs("Inventory") + fs("StructProperty") + i32(int32_t(elem.size())) + i32(0) +
                            fs("SBInventoryItem") + std::string(16, '\0') + std::string(1, '\0');
  const std::string items = tag("DataMap_SBItem", "MapProperty", fs("NameProperty") + fs("StructProperty"),
                                i32(0) + i32(1) + fs("Item") +
                                    tag("Inventory", "ArrayProperty", fs("StructProperty"), i32(1) + inner + elem) +
                                    kNone);
  const std::string actors = tag("DataMap_SBActor", "MapProperty", fs("NameProperty") + fs("StructProperty"),
                                 i32(0) + i32(1) + fs("PlayerActor") + name_prop("ActorDataAlias", "Player") + kNone);
  const std::string strings = tag("DataMap_FString", "MapProperty", fs("StrProperty") + fs("StrProperty"),
                                  i32(0) + i32(1) + fs("MapName") + fs("B07"));
  return sc::wrap("GVAS" + i32(2) + i32(522) + std::string("\x04\0\x1a\0\x02\0", 6) + i32(0) +
                  fs("++UE4+Release-4.26") + i32(3) + i32(1) + std::string(16, '\x11') + i32(7) +
                  fs("/Script/SB.SBSaveGame") + strings + actors + items + kNone + i32(0));
}

struct G {
  std::vector<std::string> titles; // not_title()'s answers in turn, then "".
  std::string file = "sbo-online 1\nitem BetaCrystal 7\nend\n", put_why, swap_why;
  bool has_account = true, is_busy = false, exists = true, in_world = false;
  sbo::slot::Saves name = sbo::slot::Saves::main;
  std::vector<std::string> calls; // In order: read, ask_load, put, swap, hold on|off.
  std::string not_title() {
    if (titles.empty())
      return {};
    const std::string why = titles.front();
    titles.erase(titles.begin());
    return why;
  }
  bool world() { return in_world; }
  bool account() { return has_account; }
  sbo::slot::Saves saves() { return name; }
  bool busy() { return is_busy; }
  bool read(std::string &text) {
    calls.push_back("read");
    text = file;
    return exists;
  }
  std::string ask_load(int file) {
    calls.push_back("ask_load " + std::to_string(file));
    return "shortcut load asked: the game thread reads F02 1";
  }
  std::string put(const std::string &bytes) {
    calls.push_back("put");
    assert(sbo::twins::game_save(bytes));
    shell = bytes;
    return put_why;
  }
  std::string swap() {
    calls.push_back("swap");
    return swap_why;
  }
  std::string hold(bool on) {
    calls.push_back(on ? "hold on" : "hold off");
    return on ? "online pick held" : "online pick released";
  }
  std::string shell; // The last put.
  std::string check_why;
  std::string check(uint64_t zone) {
    calls.push_back("check " + std::to_string(zone));
    return check_why;
  }
  std::string reload(uint64_t zone) {
    calls.push_back("reload " + std::to_string(zone));
    return "online play: SB's reload asked";
  }
  std::string leave(uint64_t zone) {
    calls.push_back("leave " + std::to_string(zone));
    return "online back: SB's return asked";
  }
  std::string back_why;
  std::string swap_back(bool coop) {
    calls.push_back(coop ? "back coop" : "back main");
    if (back_why.empty())
      name = coop ? sbo::slot::Saves::coop : sbo::slot::Saves::main;
    return back_why;
  }
  std::string list() {
    calls.push_back("list");
    return "online home: slot list asked";
  }
};
} // namespace

int main() {
  // The ask's refusals, each before the file is read.
  auto refused = [](G g, const char *words) {
    sh::Request r;
    const std::string line = r.ask(g, 1);
    if (line.find(words) == std::string::npos) {
      std::fprintf(stderr, "[%s], wanted [%s]\n", line.c_str(), words);
      assert(false);
    }
    assert(!r.wanted() && (g.calls.empty() || g.calls == std::vector<std::string>{"read"}));
  };
  G g;
  g.titles = {"the title screen is not shown"};
  refused(g, "refused: the title screen is not shown");
  g = G();
  g.has_account = false;
  refused(g, "Steam account");
  g = G();
  g.name = sbo::slot::Saves::online;
  refused(g, "save name reads online");
  g = G();
  g.is_busy = true;
  refused(g, "coop saves pass");
  g = G();
  g.exists = false;
  refused(g, "sbo-online.txt is missing");
  g = G();
  g.file = "sbo-online 1\nitem A 1\n";
  refused(g, "sbo-online.txt: no end line");

  // The whole sequence.
  sh::Request r;
  g = G();
  std::string line = r.ask(g, 1);
  assert(line == "online shell: 1 items read from sbo-online.txt; shortcut load asked: the game thread reads F02 1");
  assert(r.wanted() && (g.calls == std::vector<std::string>{"read", "ask_load 1"}));
  assert(r.ask(g, 1).find("a shell is being written") != std::string::npos); // One at a time.
  std::vector<std::string> lines = r.written(g, template_save());
  if (lines.size() != 3)
    for (const std::string &l : lines)
      std::fprintf(stderr, "%s\n", l.c_str());
  assert(lines.size() == 3 && lines[0].rfind("online shell written: 1 items", 0) == 0);
  assert(lines[1].find("goes back to main at the title") != std::string::npos && lines[2] == "online pick held");
  assert((g.calls == std::vector<std::string>{"read", "ask_load 1", "put", "swap", "hold on"}) && !r.wanted());

  // A refusal at each later step stops the ones after it.
  auto stopped = [](G g, const std::string &save, const char *words, std::vector<std::string> calls) {
    sh::Request r;
    r.ask(g, 2);
    const std::vector<std::string> lines = r.written(g, save);
    assert(!lines.empty() && lines.back().find(words) != std::string::npos && !r.wanted());
    calls.insert(calls.begin(), {"read", "ask_load 2"});
    assert(g.calls == calls);
  };
  g = G();
  stopped(g, "", "template could not be read", {});
  stopped(g, "EVAS", "game's own check", {});
  g.titles = {"", "a save is loaded: quit to the title first"}; // Fine at the ask, not when the template comes back.
  stopped(g, template_save(), "refused: a save is loaded", {});
  g = G();
  g.put_why = "the shell could not be written";
  stopped(g, template_save(), "refused: the shell could not be written", {"put"});
  g = G();
  g.swap_why = "the save name reads coop";
  stopped(g, template_save(), "refused: the save name reads coop", {"put", "swap"});

  // "saves online play": on Onln only, with the template kept from the connect's read.
  auto play_refused = [](sh::Request &q, G g, const char *words) {
    const std::vector<std::string> out = q.play(g, 77);
    assert(out.size() == 1 && out[0].rfind("online play refused: ", 0) == 0 && out[0].find(words) != std::string::npos);
    for (const std::string &c : g.calls)
      assert(c == "read" || c == "put" || c.rfind("check ", 0) == 0); // Never the reload.
  };
  {
    sh::Request q;
    G p;
    p.name = sbo::slot::Saves::online;
    play_refused(q, p, "no template was read this game run");
  }
  g = G();
  g.name = sbo::slot::Saves::main;
  play_refused(r, g, "save name reads main");
  g = G();
  g.name = sbo::slot::Saves::online;
  g.exists = false;
  play_refused(r, g, "sbo-online.txt is missing");
  g.exists = true;
  g.file = "sbo-online 1\nitem BetaCrystal 0\nend\n";
  play_refused(r, g, "sbo-online.txt: ");
  g = G();
  g.name = sbo::slot::Saves::online;
  g.file = "sbo-online 1\nmap E04\ncamp Xion_10_EnvS_060\nitem BetaCrystal 9\nend\n";
  lines = r.play(g, 77);
  assert(lines.size() == 2 && lines[0].rfind("online shell written: 1 items", 0) == 0 &&
         lines[0].find("place E04 Xion_10_EnvS_060") != std::string::npos && lines[1] == "online play: SB's reload asked");
  assert((g.calls == std::vector<std::string>{"read", "check 77", "put", "reload 77"}));
  // The file written into the kept template: its MapName is the file's.
  assert(g.shell.find(fs("E04")) != std::string::npos && g.shell.find(fs("B07")) == std::string::npos);
  // A put that fails asks no reload.
  g = G();
  g.name = sbo::slot::Saves::online;
  g.put_why = "the shell could not be written";
  play_refused(r, g, "the shell could not be written");
  // A reload SB would refuse: the file stays as it was, so nothing takes it for the mission asked.
  g = G();
  g.name = sbo::slot::Saves::online;
  g.check_why = "zone";
  lines = r.play(g, 77 | uint64_t(11) << 32);
  assert(lines.size() == 1 && lines[0].find("refused: SB's reload would be refused zone") != std::string::npos);
  assert((g.calls == std::vector<std::string>{"read", "check 47244640333"}) && g.shell.empty());

  // "saves online off": a write not done yet is dropped, the pick asked to release.
  sh::Request off;
  g = G();
  off.ask(g, 3);
  assert(off.wanted() && off.off(g) == "online pick released" && !off.wanted());

  // "saves online back": on Onln only, then the game thread's return.
  g = G();
  assert(r.back(g, 77).find("refused: the save name reads main") != std::string::npos && g.calls.empty());
  g.name = sbo::slot::Saves::online;
  assert(r.back(g, 77) == "online back: SB's return asked" && (g.calls == std::vector<std::string>{"leave 77"}));

  // The title pass. A connect from the coop copies: nothing while it runs at the title.
  sh::Request c;
  G t;
  t.name = sbo::slot::Saves::coop;
  c.ask(t, 1);
  t.calls.clear();
  t.swap_why.clear();
  const std::vector<std::string> sw = c.written(t, template_save());
  assert(sw.size() == 3 && sw[1].find("goes back to coop") != std::string::npos);
  t.name = sbo::slot::Saves::online; // The fake's swap does not move the name.
  t.calls.clear();
  assert(c.pass(t).empty() && c.pass(t).empty() && t.calls.empty()); // Before Continue: the connect runs.
  t.titles = {"Continue or Load Game was chosen at the title (load mode 2)"};
  assert(c.pass(t).empty()); // Continue chosen: the connect still runs.
  assert(c.pass(t).empty() && t.calls.empty()); // The title with load mode 0 before the level change: no swap_back.
  t.titles = {"a save is loaded: quit to the title first"};
  t.in_world = true;
  assert(c.pass(t).empty() && t.calls.empty()); // On the Online map: the connect is done.
  t.in_world = false;
  // Back at the title: the name back to coop, the pick released, the list asked, in that order, once.
  lines = c.pass(t);
  assert(lines.size() == 3 && lines[0].find("reads StellarBladeCoop again") != std::string::npos &&
         lines[1] == "online pick released" && lines[2] == "online home: slot list asked");
  assert((t.calls == std::vector<std::string>{"back coop", "hold off", "list"}) && t.name == sbo::slot::Saves::coop);
  assert(c.pass(t).empty()); // The name reads coop: nothing more.
  // A refused swap is said once a title visit.
  sh::Request d;
  G u;
  d.ask(u, 1);
  d.written(u, template_save());
  u.name = sbo::slot::Saves::online;
  u.back_why = "the save name could not be written";
  assert(d.pass(u).empty()); // The connect runs.
  assert(d.off(u) == "online pick released"); // The flow stopped before Continue: the connect is off.
  u.calls.clear();
  lines = d.pass(u);
  assert(lines.size() == 1 && lines[0].find("refused: the save name stays StellarBladeOnln") != std::string::npos);
  assert(d.pass(u).empty() && (u.calls == std::vector<std::string>{"back main"}));
  u.titles = {"the title screen is not shown"};
  assert(d.pass(u).empty());
  u.back_why.clear();
  lines = d.pass(u); // The next title visit tries again.
  assert(lines.size() == 3 && lines[0].find("reads StellarBladeSave again") != std::string::npos);
  std::printf("request_test ok\n");
  return 0;
}
