// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// unit() is story.replay's copy of story.quests' walk of the quest unit (story/quests/own.h's look).
//
// When the replay save asks the game for its mission's main quest (starts.h). The save has no quests (replay.h), so the
// game puts none back at the load. The game thread acquires the row's quest once these hold: EVE stands in one of the
// row's zones on coop slot 5 with the replay's mark beside the save, or on the Online save written as a mission's start
// (ask.h's OnlineStart), no scene plays, nothing pauses the world, the quest unit holds neither this quest nor the
// story's first. A row without zones is never asked for: its mission's own zone gives the quest, which then reads held.
// It uses the acquire by ID that a quest zone event makes (FUN_141c5e170): the ID's row name, then the unit's acquire,
// which refuses an ID already held. A finished quest stays in the unit, so it counts as held.
//
// One ask for each stay in the world: a load or the title ends the stay. The game clears the unit at a load and fills
// it from the save (FUN_141c5c400), so a death before the first save needs a second ask.
//
// All addresses and offsets: Ghidra, build 26123051, 2026-12-14. No Windows types.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>
#include <string_view>

#include "game/memory.h"        // plausible(), get(), kImageBase
#include "game/quests/engine.h" // the globals and the unit's offsets
#include "story/replay/starts.h"

namespace sbo::replay {

constexpr uint32_t kFirst = 14; // Quest_Epic_01's, the story's first: a replay save never holds it.
constexpr uint64_t kUnitOf = 0x141c5fad0, kAcquireById = 0x141c5e170;    // The local player's unit; the acquire.
constexpr uint64_t kSettleMs = 1000; // How long all conditions must hold first: a scene may start after the load.

// unread: no world, manager or unit yet, or SB's logic thread.
enum class Held : uint8_t { unread, none, held };
struct Unit {
  Held held = Held::unread;
  bool first = false;   // Quest_Epic_01 is held, finished or not.
  uint64_t manager = 0; // For the acquire, with held none only.
  uint32_t owner = 0;
};
// Game: read(address, out, n), thread() and unit(manager), FUN_141c5fad0, which makes the world and the manager when
// they are missing. So both are read first. wanted: a row's quest, the one Unit::held speaks of.
template <class Game> Unit unit(Game &g, uint64_t base, uint32_t wanted) {
  const auto get = [&g](uint64_t at, auto &out) { return g.read(at, &out, sizeof out); };
  const auto global = [base](uint64_t address) { return base + (address - quest::kImageBase); };
  Unit r;
  uint32_t logic = 0;
  uint64_t world = 0, manager = 0;
  if (!get(global(quest::kLogicThread), logic) || (logic && g.thread() == logic) ||
      !get(global(quest::kWorldGlobal), world) || !get(global(quest::kManagerGlobal), manager) ||
      !game::plausible(world) || !game::plausible(manager))
    return r;
  const uint64_t at = g.unit(manager);
  uint8_t u[quest::kUnitRead];
  if (!game::plausible(at) || !g.read(at, u, sizeof u))
    return r;
  const uint32_t owner = game::get<uint32_t>(u, quest::kOwner);
  const uint64_t data = game::get<uint64_t>(u, quest::kMapData), heap = game::get<uint64_t>(u, quest::kMapBitsHeap);
  const int32_t num = game::get<int32_t>(u, quest::kMapNum), bits = game::get<int32_t>(u, quest::kMapNumBits);
  const int32_t slots = num < bits ? num : bits;
  if (!owner || num < 0 || bits < 0 || num > quest::kMaxSlots || bits > quest::kMaxSlots ||
      (slots > 0 && !game::plausible(data)) || (heap ? !game::plausible(heap) : bits > quest::kInlineBits))
    return r;
  uint32_t words[quest::kMaxSlots / 32] = {};
  const size_t nwords = (size_t(slots) + 31) / 32;
  if (!heap)
    std::memcpy(words, u + quest::kMapBits, 16);
  else if (nwords && !g.read(heap, words, 4 * nwords))
    return r;
  bool found = false, first = false;
  for (int32_t s = 0; s < slots; ++s) {
    if (!(words[s / 32] >> (s % 32) & 1)) // A free slot keeps its old key.
      continue;
    int32_t key = 0;
    if (!get(data + quest::kElement * uint64_t(s), key))
      return r;
    found |= key == int32_t(wanted);
    first |= key == int32_t(kFirst);
  }
  r.held = found ? Held::held : Held::none, r.first = first, r.manager = manager, r.owner = owner;
  return r;
}

// Whether the start's quest may be asked for in a zone.
inline bool in_area(const Start &start, std::string_view zone) { return start.zone && zone.rfind(start.zone, 0) == 0; }

// What a pass sees. save: the worker says a replay save or a mission's start on the Online save is loaded. session: one
// is open beside a replay save (never set on the Online save). playing: the client is in game and plays. first: the
// save holds Quest_Epic_01, so it is another save with the mark left beside it: a new game in slot 5, or a save put
// there by hand.
struct Now {
  bool save = false, playing = false, area = false, scene = false, paused = false;
  Held held = Held::unread;
  bool first = false, session = false;
};
// off: no replay save in play. wait: not asked yet. asked: the game took it. refused: the game said no. other: not a
// replay save after all (Now::first), never asked.
enum class Quest : uint8_t { off, wait, asked, held, refused, other };
constexpr const char *kQuestWords[] = {"off", "wait", "asked", "held", "refused", "other"};
class Asker {
public:
  // One pass; true: acquire the quest now, then answered().
  bool step(const Now &n, uint64_t now_ms) {
    if (!n.save || !n.playing) {
      *this = Asker();
      return false;
    }
    if (n.held != Held::unread)
      replay_ = !n.first;
    if (n.first) {
      state_ = Quest::other, settling_ = false;
      return false;
    }
    if (n.held == Held::held)
      state_ = Quest::held;
    else if (!asked_ && (n.held == Held::none || state_ != Quest::other))
      state_ = Quest::wait;
    if (asked_ || n.session || !n.area || n.scene || n.paused || n.held != Held::none) {
      settling_ = false;
      return false;
    }
    if (!settling_)
      settling_ = true, since_ = now_ms;
    return asked_ = now_ms - since_ >= kSettleMs;
  }
  void answered(bool taken) { state_ = taken ? Quest::asked : Quest::refused; }
  Quest state() const { return state_; }
  // Whether the quests of the save in play were read and are a replay save's.
  bool replay() const { return replay_; }

private:
  bool asked_ = false, settling_ = false, replay_ = false;
  uint64_t since_ = 0;
  Quest state_ = Quest::off;
};

} // namespace sbo::replay
