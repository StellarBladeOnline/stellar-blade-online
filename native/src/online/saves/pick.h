// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online save's pick, the worker's state, free of Windows (online/saves/pick_worker.inc calls it,
// tests/native/online/saves/pick_test.cpp checks it). Two wishes go to the game thread (online/saves/pick_game.inc):
//
// - pick: the detour on SB's newest-slot pick FUN_141cf3750, which answers slot 0 (StellarBladeOnln00.sav). Wanted from
//   the shell's write ("held") or whenever the save name reads StellarBladeOnln, on the pinned build, until sbo off.
//   Not released when a save loads: the title's slot list (client +0xa08, filled from the save files by
//   FUN_141cd7310) is rebuilt only by StartClient FUN_141cc9b70, StartLobby FUN_141cca410, FUN_141cfe020 and step 0x10
//   of the flow FUN_141ccd0d0, never by the load FUN_141cd8230. After the switch it still holds the Save or Coop
//   entries, so FUN_141cd98a0 (during the load) and FUN_141c21d10 (EVE built again in a zone of type 5, through
//   FUN_141cdad80's file name) would name StellarBladeOnln0N.sav from it, a file that does not exist.
// - guard: while the title is shown with the name on Onln, the title's Load Game (client +0x86c = 2, a slot of the
//   stale list in +0x868) and New Game or New Game+ (+0x86c = 1) are sent to StellarBladeOnln00.sav. A load of a
//   missing file in FUN_141cd8230 falls through to its new-game branch, which would start a new game in that slot.
#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace sbo::online_pick {

// What the worker reads at each pass.
struct Seen {
  bool pinned = false, blocked = false; // The pinned build; sbo off.
  bool online = false;                  // The save name reads StellarBladeOnln (game/slot.h's Saves::online).
  bool title = false, world = false;    // sbo-state.txt's title and world.
  uint32_t answered = 0, redirected = 0; // The game thread's counts: the pick's answers, the title's loads sent to 0.
  bool refused = false;                  // The detour was not written: its bytes are not the pinned build's.
  std::string fault;                     // The game thread's fault line, or empty.
};
// What the game thread is asked to do.
struct Wants {
  bool pick = false, guard = false;
};

class Pick {
public:
  // "saves online" after the switch (on) or "saves online off": the line for the log. why: saves_why() when the build
  // is not pinned or SBO is off (sbo off).
  std::string hold(bool on, const Seen &s, const std::string &why) {
    if (on && (!s.pinned || s.blocked))
      return "online pick refused: " + why;
    if (!on && s.online)
      return "online pick stays while the save name reads StellarBladeOnln: both go back at the title";
    held_ = on;
    return on ? "online pick held: SB's newest-slot pick answers StellarBladeOnln00.sav while the save name reads "
                "StellarBladeOnln"
              : "online pick released: Continue picks SB's newest save again";
  }
  // Each worker pass: the wishes. Each change gives a line.
  std::vector<std::string> pass(const Seen &s, Wants &out) {
    std::vector<std::string> lines;
    if (s.answered != answered_) {
      answered_ = s.answered;
      lines.push_back("online pick: SB's newest-slot pick (FUN_141cf3750) answered slot 0, StellarBladeOnln00.sav (" +
                      std::to_string(s.answered) + " calls)");
    }
    if (s.redirected != redirected_) {
      redirected_ = s.redirected;
      lines.push_back("online pick: the title's Load Game or New Game was sent to StellarBladeOnln00.sav (" +
                      std::to_string(s.redirected) + " times)");
    }
    if (s.refused && !refused_said_) {
      refused_said_ = true;
      lines.push_back("online pick refused for this run: FUN_141cf3750's first bytes are not the pinned build's, or "
                      "its page would not change");
    }
    if (!s.fault.empty() && !fault_said_) {
      fault_said_ = true;
      lines.push_back(s.fault);
    }
    if (s.blocked && held_) {
      held_ = false;
      lines.push_back("online pick released: sbo off");
    }
    Wants w;
    w.pick = s.pinned && !s.blocked && (held_ || s.online);
    w.guard = w.pick && s.online && s.title && !s.world;
    if (w.pick && !wants_.pick)
      lines.push_back("online pick armed: SB's newest-slot pick answers StellarBladeOnln00.sav");
    if (!w.pick && wants_.pick && !s.blocked)
      lines.push_back("online pick off: SB's newest-slot pick answers on its own again");
    if (w.guard != wants_.guard)
      lines.push_back(w.guard ? "online pick guards the title: Load Game and New Game load StellarBladeOnln00.sav"
                              : "online pick stops guarding the title");
    wants_ = out = w;
    return lines;
  }
  bool held() const { return held_; }

private:
  bool held_ = false, refused_said_ = false, fault_said_ = false;
  uint32_t answered_ = 0, redirected_ = 0;
  Wants wants_;
};

// The title guard's rewrite of the load the title asked for (client +0x86c mode, +0x868 slot, +0x870 New Game+ byte),
// as FUN_141cd8cb0 reads them before it calls FUN_141cd8230(client, slot, mode != 2, ng_plus): a load (2) of another
// slot or a new game (1) becomes a load of slot 0. Other modes (0 none, 3 test maps) are left. True when it changed.
inline bool guard(int32_t &mode, int32_t &slot, uint8_t &ng_plus) {
  if (!(mode == 1 || (mode == 2 && slot != 0)))
    return false;
  mode = 2;
  slot = 0;
  ng_plus = 0;
  return true;
}

} // namespace sbo::online_pick
