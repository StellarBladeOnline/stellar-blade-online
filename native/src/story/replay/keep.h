// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The mission save of an Online run (Schizo, 2026-12-19: a player picks up a mission where she was, after a quit, a
// crash or a map change), free of Windows. While the start of a run's mission is in play (ask.h's OnlineStart) and that
// run is armed ("replay eidos7 keep <character> <run> <step> <mission>", story.escalation once the SBO server names her
// open run), each finished write of SB's own save of the Online save (the glue passes online/saves/shell.h's kShell) is
// copied into the mod folder as sbo-mission-<character>.sav, with its mark sbo-mission-<character>.txt: "sbo-mission 1
// <character> <run> <step> <size>". step counts those copies and goes on from the SBO server's step, so a copy made on
// another PC never reads as newer. A write counts as finished when the save's size and write time held for one whole
// pass (5 s). Adam's Resume ("replay eidos7 resume <zone> <number> <mission>") writes the copy over the Online save
// instead of the shell: only a copy of this run and mission whose step is at least the server's (resumable()). Nothing
// of the game is read: the save files only.
// tests/native/story/replay/keep_test.cpp checks this file on the build machine.
// Shell: the account folder's stat(name) and read(name, out, max) (game/twins.h's). Mod: the mod folder's read(name,
// out, max), write(name, bytes), rename(from, to) and remove(name).
#pragma once

#include <cstdint>
#include <sstream>
#include <string>

#include "game/twins.h"
#include "story/replay/starts.h"

namespace sbo::replay {

class Keep {
public:
  static std::string save_name(const std::string &character) { return "sbo-mission-" + character + ".sav"; }
  static std::string mark_name(const std::string &character) { return "sbo-mission-" + character + ".txt"; }
  // 16 lowercase hex digits: a character id and a run id of the SBO server.
  static bool id(const std::string &s) {
    if (s.size() != 16)
      return false;
    for (char c : s)
      if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')))
        return false;
    return true;
  }

  // Armed for this run of a mission: its line for the log. The kept copy of this run counts when its step is at least
  // step.
  template <class Mod>
  std::string arm(Mod &mod, const std::string &character, const std::string &run, uint32_t step, int mission) {
    if (!id(character) || !id(run))
      return "mission save refused: a character and a run are 16 hex digits";
    if (!start_of(mission))
      return "mission save refused: mission " + std::to_string(mission) + " has no start";
    character_ = character, run_ = run, step_ = step, mission_ = mission, resumable_ = false, seen_ = copied_ = {};
    const Mark m = read_mark(mod);
    if (m.ok && m.run == run_ && m.step >= step) {
      std::string bytes;
      resumable_ = mod.read(save_name(character_), bytes, twins::kMaxSave) && bytes.size() == m.size;
      if (resumable_)
        step_ = m.step;
    }
    return "mission save: run " + run_ + " armed at step " + std::to_string(step_) +
           (resumable_ ? ", its copy resumes there" : ", no copy of it to resume");
  }
  void off() { character_.clear(), run_.clear(), resumable_ = false, seen_ = copied_ = {}; }
  bool armed() const { return !run_.empty(); }
  bool resumable() const { return resumable_; }
  const std::string &run() const { return run_; }

  // Each watcher pass: online, the Online save's file name in shell; in_play, the mission whose start is the save in
  // play, 0 for none; run, the run that start was written for. The save of another mission or of another run of it (a
  // host's she left, the one before a new Start) is never copied for the armed run. Its line when a copy was made or
  // failed, else empty.
  template <class Shell, class Mod>
  std::string pass(Shell &shell, const std::string &online, Mod &mod, int in_play, const std::string &run) {
    playing_ = in_play && (!armed() || (in_play == mission_ && run == run_));
    if (!armed() || !playing_) {
      seen_ = {};
      return {};
    }
    const twins::Stat s = shell.stat(online);
    if (!s.exists || twins::same(s, copied_))
      return {};
    if (!twins::same(s, seen_)) { // Changed since the last pass: SB may still be writing it.
      seen_ = s;
      return {};
    }
    std::string bytes;
    if (!shell.read(online, bytes, twins::kMaxSave) || bytes.size() != s.size)
      return "mission save: the Online save could not be read whole; tried again at the next pass";
    const std::string temp = save_name(character_) + ".tmp";
    const uint32_t next = step_ + 1;
    if (!mod.write(temp, bytes) || !mod.rename(temp, save_name(character_))) {
      mod.remove(temp);
      return "mission save: the copy could not be written; tried again at the next pass";
    }
    std::ostringstream mark;
    mark << "sbo-mission 1 " << character_ << " " << run_ << " " << next << " " << bytes.size() << "\n";
    if (!mod.write(mark_name(character_), mark.str()))
      return "mission save: its mark could not be written; tried again at the next pass";
    step_ = next, copied_ = s, resumable_ = true;
    return "mission save: step " + std::to_string(step_) + " of run " + run_ + " kept (" +
           std::to_string(bytes.size()) + " bytes)";
  }

  // The kept copy for a resume of that mission, in out: empty, or why not.
  template <class Mod> std::string copy(Mod &mod, std::string &out, int mission) {
    if (!armed())
      return "no run is armed";
    if (mission != mission_)
      return "run " + run_ + " is one of mission " + std::to_string(mission_) + ", not of mission " +
             std::to_string(mission);
    if (!resumable_)
      return "no copy of run " + run_ + " at the SBO server's step on this PC";
    const Mark m = read_mark(mod);
    if (!m.ok || m.run != run_ || m.step != step_ || !mod.read(save_name(character_), out, twins::kMaxSave) ||
        out.size() != m.size) {
      resumable_ = false;
      return "the copy of run " + run_ + " changed or went";
    }
    return {};
  }

  // sbo-status.txt's mission_save= line: the run ("-" unarmed), its step, 1 when its copy resumes, then 1 while the
  // start of that run's mission (unarmed: any mission's) played at the last pass. A host invites into her mission only
  // then.
  std::string status() const {
    return "mission_save=" + (armed() ? run_ : std::string("-")) + " " + std::to_string(armed() ? step_ : 0) +
           (resumable_ ? " 1" : " 0") + (playing_ ? " 1" : " 0");
  }

private:
  struct Mark {
    bool ok = false;
    std::string run;
    uint32_t step = 0;
    size_t size = 0;
  };
  template <class Mod> Mark read_mark(Mod &mod) const {
    Mark m;
    std::string text;
    if (!mod.read(mark_name(character_), text, 128))
      return m;
    std::istringstream in(text);
    std::string word, version, character;
    uint64_t step = 0, size = 0;
    if (in >> word >> version >> character >> m.run >> step >> size && word == "sbo-mission" && version == "1" &&
        character == character_ && id(m.run) && step <= UINT32_MAX && size > 0 && size <= twins::kMaxSave)
      m.ok = true, m.step = uint32_t(step), m.size = size_t(size);
    return m;
  }
  std::string character_, run_;
  uint32_t step_ = 0;
  int mission_ = 0; // With armed() only.
  bool resumable_ = false, playing_ = false;
  twins::Stat seen_{}, copied_{}; // The Online save at the last pass. The same at the last copy.
};

} // namespace sbo::replay
