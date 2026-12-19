// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The mission save of an Online run (story/replay/keep.h) on in-memory folders: a copy only of a finished write of the
// Online save while Eidos 7's start plays and a run is armed, its step going on from the server's. The resume's copy is
// only one of this run at the server's step or later.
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
  assert(keep.arm(mod, C, RUN, 0).find("no copy") != std::string::npos);
  assert(keep.status() == "mission_save=" + RUN + " 0 0 0");
  sb_saves(shell, "save one");
  assert(keep.pass(shell, ONLINE, mod, true).empty()); // Just changed: SB may still write it.
  assert(!mod.files.count(SAVE));
  const std::string line = keep.pass(shell, ONLINE, mod, true);
  assert(line.find("step 1 of run " + RUN + " kept (8 bytes)") != std::string::npos);
  assert(mod.files[SAVE] == "save one");
  assert(mod.files[MARK] == "sbo-mission 1 " + C + " " + RUN + " 1 8\n");
  assert(keep.status() == "mission_save=" + RUN + " 1 1 1");
  assert(keep.pass(shell, ONLINE, mod, true).empty()); // The same write: no second copy.
  assert(keep.status() == "mission_save=" + RUN + " 1 1 1");
  // A write while SB keeps writing waits for a pass without a change.
  sb_saves(shell, "save two, longer");
  assert(keep.pass(shell, ONLINE, mod, true).empty());
  sb_saves(shell, "save two, longest");
  assert(keep.pass(shell, ONLINE, mod, true).empty());
  assert(!keep.pass(shell, ONLINE, mod, true).empty());
  assert(mod.files[SAVE] == "save two, longest");
  assert(keep.status() == "mission_save=" + RUN + " 2 1 1");
}

void copies_nothing_off_the_start_or_unarmed() {
  Folder shell, mod;
  rp::Keep keep;
  sb_saves(shell, "her own shell");
  keep.pass(shell, ONLINE, mod, true);
  assert(keep.pass(shell, ONLINE, mod, true).empty() && mod.files.empty()); // Not armed.
  keep.arm(mod, C, RUN, 0);
  keep.pass(shell, ONLINE, mod, false);
  // The shell plays, not Eidos 7's start.
  assert(keep.pass(shell, ONLINE, mod, false).empty() && !mod.files.count(SAVE));
  assert(keep.status() == "mission_save=" + RUN + " 0 0 0");
  keep.off();
  keep.pass(shell, ONLINE, mod, true);
  assert(keep.status() == "mission_save=- 0 0 1"); // Unarmed: it still says Eidos 7's start plays.
  keep.pass(shell, ONLINE, mod, true);
  assert(keep.pass(shell, ONLINE, mod, true).empty() && !mod.files.count(SAVE));
}

void goes_on_from_the_server_step() {
  Folder shell, mod;
  rp::Keep keep;
  keep.arm(mod, C, RUN, 5); // Five saves on another PC.
  sb_saves(shell, "start again");
  keep.pass(shell, ONLINE, mod, true);
  keep.pass(shell, ONLINE, mod, true);
  assert(mod.files[MARK] == "sbo-mission 1 " + C + " " + RUN + " 6 11\n");
  assert(keep.status() == "mission_save=" + RUN + " 6 1 1");
}

void resumes_only_this_run_at_the_server_step() {
  Folder shell, mod;
  {
    rp::Keep keep;
    keep.arm(mod, C, RUN, 0);
    for (int i = 0; i < 3; ++i) { // Three saves.
      sb_saves(shell, "save " + std::to_string(i));
      keep.pass(shell, ONLINE, mod, true);
      keep.pass(shell, ONLINE, mod, true);
    }
    assert(keep.status() == "mission_save=" + RUN + " 3 1 1");
  }
  std::string out;
  rp::Keep fresh; // The next game run.
  assert(!fresh.copy(mod, out).empty());
  fresh.arm(mod, C, RUN, 3);
  assert(fresh.resumable() && fresh.status() == "mission_save=" + RUN + " 3 1 0");
  assert(fresh.copy(mod, out).empty() && out == "save 2");
  fresh.arm(mod, C, RUN, 2); // The server missed a step post: the copy is newer, still hers.
  assert(fresh.resumable() && fresh.status() == "mission_save=" + RUN + " 3 1 0");
  fresh.arm(mod, C, RUN, 4); // Played on further on another PC.
  assert(!fresh.resumable() && fresh.status() == "mission_save=" + RUN + " 4 0 0");
  assert(fresh.copy(mod, out).find("no copy") != std::string::npos);
  fresh.arm(mod, C, OTHER, 0); // Another run.
  assert(!fresh.resumable());
  // A copy cut short is no copy.
  fresh.arm(mod, C, RUN, 3);
  mod.files[SAVE].pop_back();
  assert(!fresh.copy(mod, out).empty() && !fresh.resumable());
  fresh.arm(mod, C, RUN, 3);
  assert(!fresh.resumable());
}

void refuses_bad_ids_and_keeps_a_failed_write_for_later() {
  Folder shell, mod;
  rp::Keep keep;
  assert(keep.arm(mod, "E1", RUN, 0).rfind("mission save refused", 0) == 0 && !keep.armed());
  assert(keep.arm(mod, C, "5BE07A91C3D2F460", 0).rfind("mission save refused", 0) == 0);
  keep.arm(mod, C, RUN, 0);
  mod.fail = SAVE + ".tmp";
  sb_saves(shell, "save");
  keep.pass(shell, ONLINE, mod, true);
  assert(keep.pass(shell, ONLINE, mod, true).find("could not be written") != std::string::npos);
  assert(!mod.files.count(SAVE) && !mod.files.count(SAVE + ".tmp"));
  assert(keep.status() == "mission_save=" + RUN + " 0 0 1");
  mod.fail.clear();
  assert(keep.pass(shell, ONLINE, mod, true).find("step 1") != std::string::npos);
}
} // namespace

int main() {
  copies_a_finished_write_only();
  copies_nothing_off_the_start_or_unarmed();
  goes_on_from_the_server_step();
  resumes_only_this_run_at_the_server_step();
  refuses_bad_ids_and_keeps_a_failed_write_for_later();
  std::puts("keep_test: all passed");
}
