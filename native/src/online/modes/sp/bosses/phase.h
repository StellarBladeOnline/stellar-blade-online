// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online.modes.sp's copy of world.raids' phase help (world/raids/raid.h's Phase, kPhases, phase_row, Orbs and
// floor_row), for the bosses of an SP run. Pure: bosses_game.inc reads the game and makes SB's calls.
// tests/native/online/modes/sp/bosses_test.cpp checks this file.
//
// An effect row holds some of SB's bosses at a floor or at 1 HP. The story ends that row and an SP run has no story.
// So the boss cannot die. The job puts SB's own row on such a boss:
// - Raven (RL_B_Raven_001): M_Raven_PhaseChange starts her phase 2, whose stance ends her 60 % floor.
// - Scarlet (RL_B_Scarlet_001): M_Scarlet_PhaseChangeStart opens the skills that end in her phase 2. Her phase 2 puts
//   MinimumHP_5p, which no row ends: MinimumHP_Dispel does.
// - The two Royal Guards: Passive_Immortal holds them at 1 HP. Passive_Immortal_Dispel ends it: the next hit kills.
// - Belial (RL_B_WeaponMaster_001) ends his floor with his own skill. He gets no phase row.
// - Mann (CHAL_XION_M_Mann_01): M_Mann_PhaseChange starts his phase 2, whose skill ends his last floor. Then he
//   stands at 1 HP as the guards do.
// - Providence (RL_B_ExoSuit_001): its last floor is 30 %. Its phase 3 starts strictly under 30 % (FUN_141a66760).
// - The Unidentified Naytiba (RL_B_RavenBeast_001): the row of its phase 3 comes before its own phase change, which
//   moves EVE to a place of the story arena.
// SP's pools hold the first three today. IDs: EffectTable and CharacterTable of build 26123051.
#pragma once

#include <cmath>
#include <cstddef>
#include <cstdint>
#include <string>

namespace sbo::spboss {

constexpr int32_t kRaven = 985040119, kScarlet = 985040122, kRoyalGuard = 45050001, kBelial = 985040117,
                  kMann = 205901000, kProvidence = 985040120, kUnidentified = 985040118;
constexpr int32_t kBosses[] = {kRaven, kScarlet, kRoyalGuard, kBelial, kMann, kProvidence, kUnidentified};
inline bool boss(int32_t char_id) {
  for (const int32_t id : kBosses)
    if (id == char_id)
      return true;
  return false;
}

struct Phase {
  int32_t char_id, put; // put: the row, not put again while it runs
  int32_t then;         // the row of the phase it leads to: none is put once this one runs. 0: none
  int32_t in;           // the row of the phase it is for: none is put before. 0: any
  float most;           // of MaxHP: no higher floor is ended
};
constexpr int32_t kFloorDispel = 1001323; // MinimumHP_Dispel: ends every row with the flag MinimumHP
constexpr int32_t kImmortal = 2001100;    // Passive_Immortal: no hit takes it below 1 HP
constexpr int32_t kImmortalEnd = 2001104; // Passive_Immortal_Dispel
constexpr Phase kPhases[] = {
    {kProvidence, kFloorDispel, 0, 0, 0.305f}, // over its last floor (30 %), under the one before (31 %)
    {kRaven, 5053001, 0, 0, 1},
    {kScarlet, 5961992, 5961001, 0, 1}, // then: M_Scarlet_Phase2
    {kScarlet, kFloorDispel, 0, 5961001, 0.055f},
    {kMann, 5901018, 0, 0, 1},
    {kUnidentified, 5042002, 5042002, 5042001, 0.405f}, // M_RavenBeast_Phase2 to M_RavenBeast_Phase3
};
constexpr uint64_t kHeldMs = 1000; // between two of them on one body, should SB refuse one

// MinimumHP_95p to MinimumHP_0.5p: each holds a percentage of the MaxHP its boss has when the row starts. Their Overlap
// is Change: the same row put again replaces the one that runs.
constexpr int32_t kFirstFloor = 1001300, kLastFloor = 1001322;
inline bool floor_row(int32_t id) { return id >= kFirstFloor && id <= kLastFloor; }

// The row to put on a boss at its floor or at 1 HP, 0 for none. runs(id): that effect row runs on it.
template <class Runs> int32_t phase_row(int32_t char_id, float hp, float floor, float max_hp, Runs &&runs) {
  if (hp > 0 && hp <= 1 && runs(kImmortal))
    return kImmortalEnd;
  if (!(hp > 0 && floor > 0 && hp <= floor))
    return 0;
  for (const Phase &p : kPhases)
    if (p.char_id == char_id && floor <= max_hp * p.most && !runs(p.put) && !(p.then && runs(p.then)) &&
        (!p.in || runs(p.in)))
      return p.put;
  return 0;
}

// The Unidentified Naytiba flies off in its phases 2 and 3 and fires three orbs at the place it stands on. It takes no
// damage in that time. Its flight ends when the orbs are shot down or land on it. Moved away from that place, or
// flown off to its story arena, no orb reaches it: it gets the row of three orbs shot down.
constexpr int32_t kOrbsOut = 5042226;  // M_RavenBeast_FlyRoutine1FX: on from the shot to the stance's end
constexpr int32_t kOrbsShot = 5042229; // M_RavenBeast_FlyRoutine1_Dispel
constexpr float kOrbsMissCm = 2000;    // from the place it fired at
constexpr float kStrayCm = 15000;      // from its spawn place: outside every SP arena
inline float apart(const float *a, const float *b) { return std::hypot(a[0] - b[0], a[1] - b[1]); }
inline bool strayed(const float *pos, const float *home) { return apart(pos, home) > kStrayCm; }
struct Orbs {
  bool out = false;
  float at[2] = {};
  // Each turn. running: kOrbsOut is on it. pos: its place now. True while its orbs cannot reach it.
  bool missed(bool running, const float *pos) {
    if (running && !out)
      at[0] = pos[0], at[1] = pos[1];
    out = running;
    return out && apart(pos, at) > kOrbsMissCm;
  }
};

// One turn's read of a living, active boss. ids: the effect rows that run on it.
struct Look {
  float hp = 0, floor = 0, max_hp = 0;
  float pos[2] = {}, home[2] = {}; // its place now and its spawn place
  const int32_t *ids = nullptr;
  int32_t count = 0;
  bool runs(int32_t id) const {
    for (int32_t i = 0; i < count; ++i)
      if (ids[i] == id)
        return true;
    return false;
  }
};
struct Put {
  int32_t row = 0; // 0: none
  const char *why = "";
};

struct Body {
  uint32_t guid = 0;
  uint64_t fsb = 0; // its FSBActor: another one under the same GUID is a new body
  int32_t char_id = 0;
  float max_hp = 0; // the highest MaxHP seen
  uint64_t last_put = 0;
  Orbs orbs;

  // True at the first look and at each growth of MaxHP since: its floor is then a percentage of an older MaxHP.
  bool raised(float now) {
    if (!(now > max_hp))
      return false;
    max_hp = now;
    return true;
  }
  // The row this turn puts on it, at most one.
  Put next(const Look &l, uint64_t now_ms) {
    if (!boss(char_id))
      return {};
    const bool missed = orbs.missed(char_id == kUnidentified && l.runs(kOrbsOut), l.pos);
    int32_t held = 0; // the floor row that runs
    for (int32_t i = 0; i < l.count; ++i)
      if (floor_row(l.ids[i]))
        held = l.ids[i];
    if (raised(l.max_hp) && held)
      return {held, "floor after the raise"};
    if (last_put && now_ms - last_put < kHeldMs)
      return {};
    Put p;
    if (orbs.out && (missed || strayed(l.pos, l.home)))
      p = {kOrbsShot, "away from its orbs"};
    else // A floor with no floor row is not SB's: guest_kills=confirmed holds a guest's copy at 1 HP itself.
      p = {phase_row(char_id, l.hp, held ? l.floor : 0, l.max_hp, [&](int32_t id) { return l.runs(id); }),
           l.hp <= 1 ? "held at 1 HP" : "held at its floor"};
    if (p.row)
      last_put = now_ms;
    return p;
  }
};

// The bosses of the last walk of SB's actor map.
constexpr size_t kMaxBodies = 8;
struct Bodies {
  Body list[kMaxBodies];
  size_t count = 0;
  // found: the walk's bosses (guid, fsb and char_id set). One already here keeps its state. The others go.
  void set(const Body *found, size_t n) {
    Body next[kMaxBodies];
    n = n < kMaxBodies ? n : kMaxBodies;
    for (size_t i = 0; i < n; ++i) {
      next[i] = found[i];
      for (size_t k = 0; k < count; ++k)
        if (list[k].guid == found[i].guid && list[k].fsb == found[i].fsb)
          next[i] = list[k];
    }
    for (size_t i = 0; i < n; ++i)
      list[i] = next[i];
    count = n;
  }
};

// Why the job is not armed. load is the glue's own read, before the others.
enum class Hold : uint8_t { none, load, run, net, theater, photo };
inline const char *hold_word(Hold h) {
  static const char *const w[] = {"none", "load", "norun", "net", "theater", "photo"};
  return w[size_t(h)];
}
// The run byte is read beside the trip: after a fault of SP's run the trip may stay at arrived.
inline Hold hold(bool run_faulted, bool arrived, uint8_t run_byte, int32_t net_mode, bool theater, bool photo) {
  return run_faulted || !arrived || run_byte != 1 ? Hold::run
         : net_mode != 0                          ? Hold::net
         : theater                                ? Hold::theater
         : photo                                  ? Hold::photo
                                                  : Hold::none;
}

// sbo-status.txt's spboss line. latch: the Beat's why once it latched, else null. off: sbo off or not the pinned build.
// Never a keep= in it: core/keep.lua reads that key anywhere in sbo-status.txt.
inline std::string status_line(const char *latch, bool off, Hold h, uint32_t bodies, uint32_t rows) {
  const char *const state = latch ? "fault" : off || h != Hold::none ? "off" : "on";
  return std::string("spboss=") + state + " hold=" + (latch ? latch : off ? "off" : hold_word(h)) +
         " bodies=" + std::to_string(bodies) + " rows=" + std::to_string(rows);
}

} // namespace sbo::spboss
