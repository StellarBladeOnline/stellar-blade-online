// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The mission save of an Online run (story/replay/keep.h) on in-memory folders: a copy only of a finished write of the
// Online save while the start written for the armed run plays, never another run's of the same mission. Its step goes on
// from the server's. The resume's copy is only one of this run and mission at the server's step or later. A mission without a start is never armed.
#include "story/replay/ask.h"
#include "story/replay/keep.h"

#include <cassert>
#include <cstdio>
#include <map>

namespace rp = sbo::replay;
using sbo::twins::Stat;

namespace {
const std::string C = "00000000000000e1", RUN = "5be07a91c3d2f460", OTHER = "a03f9c1d22e4b780";
const std::string SAVE = rp::Keep::save_name(C), MARK = rp::Keep::mark_name(C);
const std::string ONLINE = "StellarBladeOnln00.sav"; // The Online save (the glue passes online/saves/shell.h's).

struct Folder {
  std::map<std::string, std::string> files;
  std::map<std::string, uint64_t> times;
  std::string fail; // A write of that name fails.
  Stat stat(const std::string &name) {
    auto f = files.find(name);
    return f == files.end() ? Stat{} : Stat{true, f->second.size(), times[name]};
  }
  bool read(const std::string &name, std::string &out, size_t max) {
    auto f = files.find(name);
    if (f == files.end() || f->second.size() > max)
      return false;
    out = f->second;
    return true;
  }
  bool write(const std::string &name, const std::string &bytes) {
    if (name == fail)
      return false;
    files[name] = bytes;
    ++times[name];
    return true;
  }
  bool rename(const std::string &from, const std::string &to) {
    auto f = files.find(from);
    if (f == files.end())
      return false;
    files[to] = f->second;
    files.erase(f);
    return true;
  }
  bool remove(const std::string &name) { return files.erase(name) == 1; }
};

// SB writes the Online save.
void sb_saves(Folder &shell, const std::string &bytes) { shell.write(ONLINE, bytes); }

void copies_a_finished_write_only() {
  Folder shell, mod;
  rp::Keep keep;
  assert(keep.status() == "mission_save=- 0 0 0");
  assert(keep.arm(mod, C, RUN, 0, 1).find("no copy") != std::string::npos);
  assert(keep.status() == "mission_save=" + RUN + " 0 0 0");
  sb_saves(shell, "save one");
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).empty()); // Just changed: SB may still write it.
  assert(!mod.files.count(SAVE));
  const std::string line = keep.pass(shell, ONLINE, mod, 1, RUN);
  assert(line.find("step 1 of run " + RUN + " kept (8 bytes)") != std::string::npos);
  assert(mod.files[SAVE] == "save one");
  assert(mod.files[MARK] == "sbo-mission 1 " + C + " " + RUN + " 1 8\n");
  assert(keep.status() == "mission_save=" + RUN + " 1 1 1");
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).empty()); // The same write: no second copy.
  assert(keep.status() == "mission_save=" + RUN + " 1 1 1");
  // A write while SB keeps writing waits for a pass without a change.
  sb_saves(shell, "save two, longer");
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).empty());
  sb_saves(shell, "save two, longest");
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).empty());
  assert(!keep.pass(shell, ONLINE, mod, 1, RUN).empty());
  assert(mod.files[SAVE] == "save two, longest");
  assert(keep.status() == "mission_save=" + RUN + " 2 1 1");
}

void copies_nothing_off_the_start_or_unarmed() {
  Folder shell, mod;
  rp::Keep keep;
  sb_saves(shell, "her own shell");
  keep.pass(shell, ONLINE, mod, 1, RUN);
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).empty() && mod.files.empty()); // Not armed.
  keep.arm(mod, C, RUN, 0, 1);
  keep.pass(shell, ONLINE, mod, 0, RUN);
  // The shell plays, not the mission's start.
  assert(keep.pass(shell, ONLINE, mod, 0, RUN).empty() && !mod.files.count(SAVE));
  assert(keep.status() == "mission_save=" + RUN + " 0 0 0");
  keep.off();
  keep.pass(shell, ONLINE, mod, 1, RUN);
  assert(keep.status() == "mission_save=- 0 0 1"); // Unarmed: it still says a mission's start plays.
  keep.pass(shell, ONLINE, mod, 1, RUN);
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).empty() && !mod.files.count(SAVE));
  // Another mission's start plays: its save is not the armed run's. It does not count as playing, so no host invites.
  keep.arm(mod, C, RUN, 0, 1);
  keep.pass(shell, ONLINE, mod, 9, RUN);
  assert(keep.pass(shell, ONLINE, mod, 9, RUN).empty() && !mod.files.count(SAVE));
  assert(keep.status() == "mission_save=" + RUN + " 0 0 0");
}

// Her run of mission 3 waits while she plays a host's run of mission 3. She leaves his session in the middle: her run is
// armed again, his mission still plays. Her mission save stays hers. So does the one of a new Start while the run before
// it still plays.
void copies_only_the_armed_run() {
  Folder shell, mod;
  rp::Keep keep;
  rp::OnlineStart start;
  const auto pass = [&] {
    return keep.pass(shell, ONLINE, mod, start.in_play(sbo::slot::Saves::online, true), start.run());
  };
  keep.arm(mod, C, RUN, 0, 3);
  start.written(3, RUN);
  sb_saves(shell, "her mission");
  pass();
  assert(!pass().empty() && mod.files[SAVE] == "her mission");
  keep.off(); // She joins the host.
  start.written(3, OTHER);
  sb_saves(shell, "the host's mission");
  pass(), pass();
  keep.arm(mod, C, RUN, 1, 3); // She left.
  assert(pass().empty() && pass().empty() && pass().empty());
  assert(mod.files[SAVE] == "her mission" && keep.status() == "mission_save=" + RUN + " 1 1 0");
  std::string out;
  assert(keep.copy(mod, out, 3).empty() && out == "her mission");
  start.written(3, keep.run()); // Resumed: hers plays on and is kept again.
  sb_saves(shell, "her mission, later");
  pass();
  assert(!pass().empty() && mod.files[SAVE] == "her mission, later");
  start.written(3); // A write whose run is not known is nobody's.
  sb_saves(shell, "unknown");
  assert(pass().empty() && pass().empty() && mod.files[SAVE] == "her mission, later");
  start.written(0); // The hub.
  assert(pass().empty() && pass().empty() && mod.files[SAVE] == "her mission, later");
}

void goes_on_from_the_server_step() {
  Folder shell, mod;
  rp::Keep keep;
  keep.arm(mod, C, RUN, 5, 1); // Five saves on another PC.
  sb_saves(shell, "start again");
  keep.pass(shell, ONLINE, mod, 1, RUN);
  keep.pass(shell, ONLINE, mod, 1, RUN);
  assert(mod.files[MARK] == "sbo-mission 1 " + C + " " + RUN + " 6 11\n");
  assert(keep.status() == "mission_save=" + RUN + " 6 1 1");
}

void resumes_only_this_run_at_the_server_step() {
  Folder shell, mod;
  {
    rp::Keep keep;
    keep.arm(mod, C, RUN, 0, 1);
    for (int i = 0; i < 3; ++i) { // Three saves.
      sb_saves(shell, "save " + std::to_string(i));
      keep.pass(shell, ONLINE, mod, 1, RUN);
      keep.pass(shell, ONLINE, mod, 1, RUN);
    }
    assert(keep.status() == "mission_save=" + RUN + " 3 1 1");
  }
  std::string out;
  rp::Keep fresh; // The next game run.
  assert(!fresh.copy(mod, out, 1).empty());
  fresh.arm(mod, C, RUN, 3, 1);
  assert(fresh.resumable() && fresh.status() == "mission_save=" + RUN + " 3 1 0");
  assert(fresh.copy(mod, out, 1).empty() && out == "save 2");
  out.clear();
  assert(fresh.copy(mod, out, 9) == "run " + RUN + " is one of mission 1, not of mission 9" && out.empty());
  fresh.arm(mod, C, RUN, 2, 1); // The server missed a step post: the copy is newer, still hers.
  assert(fresh.resumable() && fresh.status() == "mission_save=" + RUN + " 3 1 0");
  fresh.arm(mod, C, RUN, 4, 1); // Played on further on another PC.
  assert(!fresh.resumable() && fresh.status() == "mission_save=" + RUN + " 4 0 0");
  assert(fresh.copy(mod, out, 1).find("no copy") != std::string::npos);
  fresh.arm(mod, C, OTHER, 0, 1); // Another run.
  assert(!fresh.resumable());
  // A copy cut short is no copy.
  fresh.arm(mod, C, RUN, 3, 1);
  mod.files[SAVE].pop_back();
  assert(!fresh.copy(mod, out, 1).empty() && !fresh.resumable());
  fresh.arm(mod, C, RUN, 3, 1);
  assert(!fresh.resumable());
}

void refuses_bad_ids_and_keeps_a_failed_write_for_later() {
  Folder shell, mod;
  rp::Keep keep;
  assert(keep.arm(mod, "E1", RUN, 0, 1).rfind("mission save refused", 0) == 0 && !keep.armed());
  assert(keep.arm(mod, C, "5BE07A91C3D2F460", 0, 1).rfind("mission save refused", 0) == 0);
  for (int none : {0, 16}) // A mission without a row in starts.h.
    assert(!keep.armed() && keep.arm(mod, C, RUN, 0, none) ==
                                "mission save refused: mission " + std::to_string(none) + " has no start");
  assert(!keep.armed());
  keep.arm(mod, C, RUN, 0, 1);
  mod.fail = SAVE + ".tmp";
  sb_saves(shell, "save");
  keep.pass(shell, ONLINE, mod, 1, RUN);
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).find("could not be written") != std::string::npos);
  assert(!mod.files.count(SAVE) && !mod.files.count(SAVE + ".tmp"));
  assert(keep.status() == "mission_save=" + RUN + " 0 0 1");
  mod.fail.clear();
  assert(keep.pass(shell, ONLINE, mod, 1, RUN).find("step 1") != std::string::npos);
}
} // namespace

int main() {
  copies_a_finished_write_only();
  copies_nothing_off_the_start_or_unarmed();
  copies_only_the_armed_run();
  goes_on_from_the_server_step();
  resumes_only_this_run_at_the_server_step();
  refuses_bad_ids_and_keeps_a_failed_write_for_later();
  std::puts("keep_test: all passed");
}
