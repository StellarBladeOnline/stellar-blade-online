// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The worker's side of a replay save (sbo replay eidos7 <0-3>), free of Windows: the checks, the read of the player's
// coop save, the build (replay.h) and the write through the coop saves' plant, which backs the old slot 5 up and leaves
// the mark. The source is only read. tests/native/story/replay/ask_test.cpp runs it on a folder of its own.
#pragma once

#include <string>
#include <utility>

#include "game/twins.h"
#include "story/replay/replay.h"

namespace sbo::replay {

constexpr int kSlot = 4; // Coop slot 5, the one slot a replay save is written into.
// The plant's name and so its mark's text, with kFrom and the source's slot behind it: what tells a replay save from
// one of sbo shortcut load. The mark of a replay save made before kFrom has the name alone.
constexpr char kWhat[] = "replay eidos7", kFrom[] = " from=";

// sbo-status.txt's replay= word. none: nothing asked in this run. busy: the plant runs. ready or refused: its end.
enum class Made : uint8_t { none, busy, ready, refused };
class Maker {
public:
  // One ask; session: a lobby is open or a friend is linked. The line for the log. Fs and Game are twins::Switch's.
  template <class Fs, class Game>
  std::string ask(twins::Switch &saves, Fs *fs, Game &game, int slot, bool session) {
    const auto no = [](const std::string &why) { return "replay save refused: " + why; };
    if (made_ == Made::busy) // The running one keeps its word.
      return no("the last one is still being written");
    made_ = Made::refused;
    if (slot < 0 || slot >= kSlot)
      return no("the source is coop save 0 to 3, since the replay save replaces coop save 4 (coop slot 5)");
    if (session)
      return no("a session is open: leave it first");
    if (const std::string why = saves.plant_refusal(fs, game); !why.empty())
      return no(why);
    std::string save, built;
    twins::Stat stat;
    if (const std::string why = twins::Convert::read_whole(*fs, twins::twin_name(slot), save, stat, true); !why.empty())
      return no(twins::twin_name(slot) + " " + why);
    Done done;
    if (const Refusal *why = build(&kEidos7, save, built, done))
      return no(twins::twin_name(slot) + ": " + why->text);
    const std::string line = built_line(done, built.size());
    const std::string plant = saves.plant(fs, game, kSlot, std::move(built), kWhat + (kFrom + std::to_string(slot)));
    if (!saves.status().rfind("convert=busy", 0)) // Else plant() refused it: the title was left since the first check.
      made_ = Made::busy;
    return line + "; " + plant;
  }
  // Every worker pass, after the coop saves' own: the plant's end, from Switch::status().
  void follow(const std::string &status) {
    if (made_ == Made::busy && status.rfind("convert=busy", 0))
      made_ = status == "convert=done" ? Made::ready : Made::refused;
  }
  // Whether the save in play is a replay save: here, the mark beside coop slot 5 with a replay save's whole text, which
  // it gets once the replay save is in that slot (twins::kUnfinished until then). playing: the game plays that slot of
  // the coop saves. The mark is read once for each load.
  template <class Fs> bool in_play(Fs *fs, bool playing) {
    if (!playing || !fs) {
      read_ = marked_ = false;
    } else if (!std::exchange(read_, true)) {
      std::string text;
      marked_ = fs->read(twins::shortcut_name(kSlot), text, 64) && mark(text);
    }
    return marked_;
  }
  // The end of sbo-status.txt's replay line: the coop save the replay save in play came from, 0 to 3. "?": not known,
  // so it counts for nobody. "-": no replay save in play. quests, what the game thread read of the save's quests: 1 a
  // replay save's, 0 another save's with the mark left beside it, -1 not read.
  std::string from(int quests) const {
    return !marked_ || !quests ? "-" : quests < 0 || source_ < 0 ? "?" : std::to_string(source_);
  }
  const char *word() const {
    static const char *const kWords[] = {"none", "busy", "ready", "refused"};
    return kWords[size_t(made_)];
  }

private:
  // Whether a mark's text is a finished replay save's. Then source_ is its source's slot, -1 for a mark without one.
  bool mark(const std::string &text) {
    for (source_ = -1; source_ < kSlot; ++source_)
      if (text == kWhat + (source_ < 0 ? std::string() : kFrom + std::to_string(source_)) + "\n")
        return true;
    return false;
  }
  Made made_ = Made::none;
  bool read_ = false, marked_ = false;
  int source_ = -1; // With marked_ only.
};

// A mission's start on the Online save (replay eidos7 online <zone> <number> <mission> <run>): glue/steam.cpp writes the
// Online save again through online.saves' play, with shape() between the shell and its write, then SB reloads it.
// Shaped, the save is a replay save's: build() leaves its story state out and puts EVE at the mission's start
// (starts.h), so quest.h's ask runs on it. Its achievement list also opens the hair salon (replay.h's kOnlineOpen). The
// Online save keeps no mark beside it: written() remembers which mission was written last in this game run and for
// which run of the SBO server.
class OnlineStart {
public:
  // Why the mission may not be written into the Online save now, else empty (starts.h's allowed()).
  static std::string refused(int mission, bool guarded) {
    return allowed(mission, guarded) ? ""
                                     : "mission " + std::to_string(mission) +
                                           "'s start: the guard on SB's ending data is not in";
  }
  // The shell made into the mission's start in out: empty, or why not. A mission without a row or a finale without its
  // guard leaves out empty.
  static std::string shape(const std::string &shell, std::string &out, int mission, bool guarded) {
    out.clear();
    if (const std::string why = refused(mission, guarded); !why.empty())
      return why;
    Done done;
    const Refusal *why = build(start_of(mission), shell, out, done, true);
    return why ? "mission " + std::to_string(mission) + "'s start: " + why->text : std::string();
  }
  // The Online save was written: a mission's start or its mission save (keep.h) for that run, or the character's own
  // shell (0).
  void written(int mission, const std::string &run = "") { mission_ = mission, run_ = run; }
  // The run the last write was for, her own or a host's: with in_play() only. Empty: not known.
  const std::string &run() const { return run_; }
  // The mission whose start is the save in play, 0 for none: the save name reads StellarBladeOnln, a save is loaded
  // (world) and the last write was that mission's. The player's own or the coop saves' name forgets the start: the next
  // Online connect writes the shell again. A name not read (unread, off) keeps it.
  int in_play(slot::Saves saves, bool world) {
    if (saves == slot::Saves::main || saves == slot::Saves::coop)
      mission_ = 0;
    return world && saves == slot::Saves::online ? mission_ : 0;
  }

private:
  int mission_ = 0;
  std::string run_;
};

} // namespace sbo::replay
