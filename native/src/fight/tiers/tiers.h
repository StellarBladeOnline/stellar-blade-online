// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// World tiers' decisions: which new enemy of the logic actor map rolls a tier, which boss is swapped, the stat raise of
// each, the kept actors and their kills. Pure: no Windows type, no game call. The job on SB's logic thread first asks
// watch() about the actors it keeps. It then reads each actor into Actor (its spawn row through row_of()), asks
// census() what to raise or move and makes the calls each Raise lists. Lua reads the kill ring from the status line
// and pays the seeds.
//
// The facts (build 26123051, read in Ghidra):
// - Logic actor: +0x20 GUID, +0xbc controlled (1: the local player's), +0x414 pending death (ApplyStat 0x141ba9960
//   returns for stat 1 while it is non-zero), +0x61c EventSpawnId, +0x620 SpawnIndex (a byte: the constructor
//   0x141b9f7c0 zeroes one at 0x141b9fbf9), +0x638 the last player's GUID (0 or our EVE: one player per world; logic
//   death 0x141baf820 takes it as the killer). FSBActor +0x49a player flag,
//   +0x368 ActorType (3 Monster, 4 BossMonster, from game/types.h), +0x2600 life state (1 Spawn, 6 Spawning, 3 Dead,
//   4 Despawn, 5 Destroy). +0x638 is set when the actor targeted EVE or her hit landed (game/types.h's kLastPlayer):
//   a kill is a death of an actor EVE engaged, not only of one she hit last. The job casts each effect with the actor
//   as its own caster, so no cast of ours sets it.
// - Spawn row (EventSpawnTable, from SpawnRow 0x141a9eba0): TArray<FName> EventOnDead +0x70, EventOnBattle +0x80,
//   EventFirstTimeOnBattle +0x90 and ConditionsTrigger +0x138, each with its int32 count at data +8: +0x78, +0x88,
//   +0x98 and +0x140. The offsets are the row struct's reflection data (property params 0x145e04598, 0x145e045a8,
//   0x145e045b8, 0x145e046a8); SB's code reads +0x88 and +0x98 at 0x141a68440 and +0x140 at 0x141a6a440.
//   EventOnSpawning +0x60 (0x145e04588) is not counted. The row's Zone is no arena: the open world's zones span whole
//   areas (the 1.5.0 table: Zone_WLA_10 holds 209 Monster rows, its bosses among them), so a live boss's zone held
//   back nearly every Wasteland add. A boss holds back the Monsters spawned within kArenaCm of its spawn place instead.
// - Logic actor +0x624: its spawn place (FVector, cm). CreateClientActor 0x141ba7f60 stores the location it is called
//   with there at 0x141ba8756 and 0x141ba8760, next to EventSpawnId (0x141ba8738) and SpawnIndex (0x141ba874b). The
//   constructor 0x141b9f7c0 (0x141b9fc08, 0x141b9fc10) and the resets 0x141ba0280 and 0x141ba08b0 set it to (0, 0,
//   FLT_MAX). A spawn row's location is its spawn point's place: the zone spawn 0x141ad2fa0 calls 0x1422925c0 at
//   0x141ad3a49 with the row's SpawnPointName (+0x14, or a name its spawn entry holds at +0x60) and the entry's
//   SpawnIndex (+0x28). 0x1425ba630 finds the point by name, 0x14258eb60 reads its place (its component at +0x178,
//   that component's +0x200) and its formation slot (+0x300). An entry whose +0x1c is 3 or 4 takes the place it holds
//   at +0x34 instead (0x141ad3a5d). A spawn point is level data, so every game reads the same place for one spawn
//   key, unless SB gave that entry another point or a place of its own. A summon (0x141bd1ed0 calls 0x141ad24d0 at
//   0x141bd394f with EventSpawnId 0) gets the place its summon kind picks, an actor's place among them: it never
//   rolls. A summoned boss holds back by that place.
// - FSBActor +0x26a8: active. SetActiveActor 0x141a51c60 writes it. Spawn 0x141caa350 calls it with 0 at 0x141caaeee
//   when the spawn row's bSpawnToActive (+0x4a) is 0; ZoneEvent_ActorActive's handler 0x141ca4980 sets it later. An
//   inactive actor gets no logic tick (0x141acfda0), no AI (0x141a67e80) and no hit (0x141c73660): a parked story boss.
// - Stats: MaxHP (2) = (1 + stat 4, MaxHPRate) x stat 3 (SetStat 0x141a68770), so a rate raise r gains stat 3 x r of
//   MaxHP, which stat 1 (HP) then gets too. Stat 28, PhysicAttackRate, derives stat 26. 0x141c78870 truncates 1, 2, 3,
//   26 and 27 but not 4 or 28, so the raise goes through the rates.
// - ApplyEffect 0x141ad1af0 returns null at once for effect id 0: id 0 means no call.
// - Moving a raise to a new group's line (retier()): ApplyStat stores a rate stat as its value plus the delta in float
//   (0x141a64f60's default case: ADDSS, no floor for stats 4 and 28), then SetStat makes MaxHP again as (1 + stat 4)
//   x stat 3 (0x141a687ca) and holds HP at most MaxHP (0x141a6893e), cut to a whole number (0x141a6895a). HP is never
//   written down: for a drop of stat 1 ApplyStat runs SB's on-hit effect pass (0x141bb5900 with 7, called from
//   0x141ba9960).
// - A story boss's floor (EffectTable 1001300 MinimumHP_95p to 1001322 MinimumHP_0.5p, the rows world/raids/raid.h
//   names too) holds a percent of the MaxHP its boss has when the row starts: calc type 4 at 0x141bcf42a reads FSBActor
//   +0x120 (stat 2) at 0x141bcf43e, times 0.01 (0x14674f354). Damage holds HP at or above stat 107 (+0x2c4,
//   0x141a65120), then caps it at MaxHP. The effect start 0x141bc8d40 calls 0x141ba7560 at 0x141bc8e59 when the row's
//   +0x193 (Overlap) is 1: that ends every other effect on the target (logic actor +0x170, count +0x178) with the same
//   row ID (+0x10) or Flag (+0x14). An effect that ends gives back the stats it added when its row's +0x192
//   (bStatRestore) is set (0x141bcb980 calls ApplyStat 0x141ba9960 with the negated delta). TABLE (build 26123051's EffectTable): the floor
//   rows have Flag MinimumHP, Overlap Change and bStatRestore. So the same floor row put on again ends the old one and
//   holds its percent of the MaxHP of that moment. A drop of MaxHP with no new put would keep HP at the old floor,
//   above every phase line. The fight could not go on. So a boss whose MaxHP the raise moved keeps its raise while it
//   lives.
#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <limits>
#include <string>
#include <unordered_map>
#include <vector>

#include "game/memory.h"     // get
#include "game/spawn_sync.h" // is_extra

namespace sbo::fight::tiers {

// The spawn row's fields read, in one block of kRowRead bytes from the row's start.
constexpr size_t kRowRead = 0x144;
constexpr size_t kRowCounts[] = {0x78, 0x88, 0x98, 0x140}; // EventOnDead, EventOnBattle, EventFirstTimeOnBattle, Cond.
constexpr uint8_t kTypeMonster = 3, kTypeBoss = 4;
constexpr size_t kActive = 0x26a8; // FSBActor +0x26a8, SetActiveActor 0x141a51c60's flag (see above)
constexpr size_t kSpawnPlace = 0x624; // logic actor +0x624, its spawn place: CreateClientActor 0x141ba7f60 (above)
constexpr uint8_t kZonePublic = 1; // ZoneTable row +0x25, ESBZoneType Zone_Public (enumerators 0x145e29730).
constexpr int kStatHp = 1, kStatMaxHp = 2, kStatMaxHpRate = 4, kStatAttackRate = 28;
// MinimumHP_95p to MinimumHP_0.5p (see above). A copy of world/raids/raid.h's kFirstFloor and kLastFloor.
constexpr int32_t kFirstFloor = 1001300, kLastFloor = 1001322;
inline bool floor_row(int32_t id) { return id >= kFirstFloor && id <= kLastFloor; }
// No boss MaxHP raise in the prologue zone Zone_SD_10: its Beholder (SD_10_E_CharS_053, 1710024053) has the one
// absolute HP trigger above 1 (3600), which a raise would fire late. TABLE (build 26123051's EventSpawnTable, 3608
// rows): the 41 rows of Zone_SD_10, and only they, have an EventSpawnId of 1710xxxxxx.
constexpr uint32_t kPrologueZone = 1710;
inline bool prologue(uint32_t spawn_id) { return spawn_id / 1000000u == kPrologueZone; }
// A boss's MaxHPRate (stat 4) stays below this: SB's row 5050003 ends at MaxHPRate 50 (TABLE). The lines (0 to 10) and
// fight.scaling (at most 3) stay below it by construction.
constexpr float kBossRateCap = 50;
constexpr size_t kRingSize = 16, kSpots = 4;   // kSpots: the nearest kept actors on the status line
constexpr uint8_t kTiers = 6;                    // SP's six tiers, 1 Just Warming Up to 6 Omega
// By the group's difficulty tier (Group::base), 1 Dawn to 6 Extinction: how many of 1000 eligible Monsters roll a tier
// and the odds of tiers 1-6 out of 1000. A higher one never gives the same spawn a lower tier. Row 0, for a group with no
// difficulty tier, is the roll of 2026-12-09.
constexpr uint32_t kChance[kTiers + 1] = {250, 100, 150, 200, 250, 300, 400};
constexpr uint32_t kWeights[kTiers + 1][kTiers] = {
    {400, 250, 150, 100, 60, 40},   {700, 200, 70, 20, 8, 2},       {500, 270, 130, 65, 25, 10},
    {350, 270, 200, 110, 50, 20},   {230, 240, 230, 170, 90, 40},   {150, 190, 220, 210, 150, 80},
    {80, 130, 190, 230, 220, 150},
};
constexpr uint8_t kRaiseFrom = 2; // from this difficulty tier on plain enemies and bosses get its line: not on Dawn
constexpr uint8_t kForceNone = 0, kForceBoss = 7; // tiers force <0-7>: 1-6 a tier, 7 the boss line
constexpr float kNearCm = 5000.f;                 // linked pair: a kept actor's death within 50 m of our EVE pays her
constexpr float kArenaCm = 5000.f; // a live active boss holds back the Monsters spawned within 50 m of its spawn place

struct Row {
  bool found = false;
  bool scripted = false; // any EventOnDead, EventOnBattle, EventFirstTimeOnBattle or ConditionsTrigger entry
};

// fight.density's extras: a key of the extras' range with slot 4 (fight/density/rules.lua's R.key), which no spawn row
// holds. The shared enemies' extras have slots 1 to 3. One gets the difficulty tier's line as every plain Monster does.
// It never rolls a tier, so it pays no Beta Seeds.
constexpr uint32_t kDensitySlot = 4;
inline bool density_extra(uint32_t id, uint32_t index) {
  return index == kDensitySlot && (id & 0xFF) == kDensitySlot && is_extra(id);
}

// A row block the job read (kRowRead bytes), or nullptr for a missing row. A count above 0 is scripted; that also
// counts a row whose entries are all None, which only errs toward no roll.
inline Row row_of(const uint8_t *block) {
  Row r;
  if (!block)
    return r;
  r.found = true;
  for (const size_t at : kRowCounts)
    r.scripted = r.scripted || game::get<int32_t>(block, at) > 0;
  return r;
}

inline bool alive(int32_t life) { return life == 1 || life == 6; }
inline bool gone(int32_t life) { return life == 3 || life == 4 || life == 5; }

// One logic actor as the job read it this turn.
struct Actor {
  uint32_t guid = 0;
  bool controlled = false, player = false; // la +0xbc, FSBActor +0x49a
  bool pending = false;                    // la +0x414 non-zero
  int32_t life = 0;                        // FSBActor +0x2600
  bool active = false;                     // FSBActor +0x26a8 non-zero
  uint8_t type = 0;                        // FSBActor +0x368
  uint32_t spawn_id = 0, spawn_index = 0;  // la +0x61c, +0x620
  Row row;                                 // its spawn row; read only when spawn_id is not 0
  uint64_t fsb = 0;                        // la +0x60, its FSBActor's address: with the GUID, one actor's life
  bool spawned = false;                    // spawn_at holds a place (spawn_set())
  float spawn_at[3] = {};                  // la +0x624, its spawn place, cm
};

// Whether a logic actor's +0x624 holds a spawn place: SB's constructor and resets leave z at FLT_MAX.
inline bool spawn_set(const float p[3]) {
  return std::isfinite(p[0]) && std::isfinite(p[1]) && std::isfinite(p[2]) &&
         p[2] != std::numeric_limits<float>::max();
}

// One `tiers set` line: n 1-6 the tier enemies, 7-12 the boss tiers 1-6. Rates 0 to 10; effect ids, 0 for none.
struct Line {
  bool set = false;
  float hp = 0, atk = 0;
  std::array<int32_t, 3> effects{};
  bool operator==(const Line &o) const { return set == o.set && hp == o.hp && atk == o.atk && effects == o.effects; }
};

// What the job does to one actor: the stat deltas in order, then the effects (never id 0).
struct Raise {
  uint32_t guid = 0;
  uint8_t tier = 0; // 1-6
  bool boss = false;
  struct Stat {
    int id;
    float delta;
  };
  std::vector<Stat> stats;
  std::vector<int32_t> effects;
};

// The stats of an actor the raise reads: FSBActor +0x118 + 4t (SetStat 0x141a68770 stores stat t there, 0x141a6879b).
struct Stats {
  float max_hp_value = 0; // stat 3, MaxHPValue
  float max_hp_rate = 0;  // stat 4, MaxHPRate
  float attack_rate = 0;  // stat 28, PhysicAttackRate
};

// The deltas of a line on an actor with stats s. Each rate grows by (1 + its rate now) x the line's rate, so a tier
// multiplies with fight.scaling's player-count raise whichever comes first. hp_on false: no MaxHP raise (a boss before
// Dusk, with bosshp off or in the prologue zone).
inline Raise raise_of(const Line &l, const Stats &s, bool hp_on) {
  Raise r;
  if (hp_on && l.hp > 0) {
    const float d = (1 + s.max_hp_rate) * l.hp;
    r.stats.push_back({kStatMaxHpRate, d});
    r.stats.push_back({kStatHp, s.max_hp_value * d}); // the MaxHP gained, so the actor stays at full HP
  }
  if (l.atk > 0)
    r.stats.push_back({kStatAttackRate, (1 + s.attack_rate) * l.atk});
  for (const int32_t id : l.effects)
    if (id != 0)
      r.effects.push_back(id);
  return r;
}

// A rate stat a raise moved (on false: none): its value before the raise, the value SB held after it and the line's
// rate.
struct Moved {
  bool on = false;
  float before = 0, after = 0, rate = 0;
};

// The base of a rate a raise moved, read now: its value before the raise while SB still holds the raised value. Else
// what is there without the raise's factor (1 + rate), so a raise made after ours (fight.scaling's) stays. now itself
// when the raise moved nothing.
inline float base_of(float now, const Moved &m) {
  return !m.on ? now : now == m.after ? m.before : (1 + now) / (1 + m.rate) - 1;
}

// The float adds (SB's ADDSS) that take a rate from now to target. A large rate cannot land on a small one in one add,
// so a second add takes the rest, exactly once the two are close. No add lands below the target: SB holds HP at most
// MaxHP, so a MaxHP below the final one on the way would keep HP down.
inline std::vector<float> steps(float now, float target) {
  std::vector<float> out;
  for (int i = 0; i < 4 && now != target; ++i) {
    float d = target - now;
    for (int j = 0; j < 4 && now + d < target; ++j)
      d = std::nextafter(d, std::numeric_limits<float>::infinity());
    out.push_back(d);
    now = now + d;
  }
  return out;
}

// A kept actor rolled again under a new group (Tiers::run): the deltas that take each rate from what it holds now
// straight to its base raised by the new line l (nullptr: no tier), with no stop at the base. hp and atk become what
// the new raise moved. The same line gives no delta. HP gets only the MaxHP gained, as a raise gives it, so a hurt
// actor keeps the HP it lost. A lower MaxHP holds HP at most it (SetStat): HP is never written down. hp_on false: the
// MaxHP rate goes back to its base (census() never sends a live boss with a raised MaxHP here). A rate that is not a
// number is left as it is.
inline Raise retier(const Line *l, const Stats &s, bool hp_on, Moved &hp, Moved &atk) {
  Raise r;
  const auto move = [&](int id, float now, float rate, Moved &m) {
    if (!std::isfinite(now))
      return 0.f;
    const float b = base_of(now, m), target = b + (1 + b) * rate;
    float at = now;
    for (const float d : steps(now, target))
      r.stats.push_back({id, d}), at = at + d;
    m = rate > 0 ? Moved{true, b, at, rate} : Moved{};
    return at - now;
  };
  const float gain = move(kStatMaxHpRate, s.max_hp_rate, l && hp_on ? l->hp : 0, hp);
  if (gain > 0)
    r.stats.push_back({kStatHp, s.max_hp_value * gain});
  move(kStatAttackRate, s.attack_rate, l ? l->atk : 0, atk);
  return r;
}

// A deterministic generator (xorshift32): spawn_rng() seeds one per roll.
struct Rng {
  uint32_t s = 2463534242u;
  uint32_t next() {
    s ^= s << 13, s ^= s >> 17, s ^= s << 5;
    return s;
  }
  uint32_t below(uint32_t n) { return next() % n; }
};

// The roll of one eligible Monster at difficulty tier base (0: none known): 0 for no tier, else 1-6.
inline uint8_t roll(Rng &rng, uint8_t base) {
  if (rng.below(1000) >= kChance[base])
    return 0;
  uint32_t pick = rng.below(1000);
  for (uint8_t t = 0; t < kTiers; ++t) {
    if (pick < kWeights[base][t])
      return uint8_t(t + 1);
    pick -= kWeights[base][t];
  }
  return kTiers;
}

// The generator of one spawn's roll: the seed and the spawn key only, nothing a game counts by itself, so every game
// with that seed gives the spawn the same tier whatever it rolled before (a late join, a reload, a respawn). Never 0
// (xorshift32 stays at 0).
inline Rng spawn_rng(uint32_t seed, uint32_t spawn_id, uint32_t spawn_index) {
  uint32_t h = 2166136261u; // FNV-1a over the three words
  for (const uint32_t w : {seed, spawn_id, spawn_index})
    for (int b = 0; b < 4; ++b)
      h = (h ^ ((w >> (8 * b)) & 0xffu)) * 16777619u;
  Rng r;
  r.s = h ? h : 1;
  r.next(); // one step spreads the hash's low bits before the first draw
  return r;
}

struct Kill {
  uint32_t seq = 0;
  uint8_t tier = 0;
  bool boss = false;
  uint32_t spawn_id = 0, spawn_index = 0;
};

// Why new rolls are held (status line why=): a map load, a net mode other than 0, a zone that is not Public (an SP
// arena, SBO Xion), a cutscene or photo mode. The kill watch goes on while held.
enum class Hold : uint8_t { none, load, net, zone, theater, photo };
inline const char *hold_word(Hold h) {
  static const char *const w[] = {"none", "load", "net", "zone", "theater", "photo"};
  return w[size_t(h)];
}

// A plain raise is one the difficulty tier alone made (Group::base). It is in no list below and is no kill or death, so
// it has no colour, no trait and no pay. View::raised, seen and kept count it. An enemy that rolled a tier is never
// plain, also when the difficulty tier's line is the higher one and it has that line.

// A kept actor's place for the status line's tw= (sbo tiers' way to it): its tier and its FSBActor +0x4cc location
// (cm) at the last kill watch that found it alive.
struct Spot {
  uint8_t tier = 0;
  bool boss = false;
  float at[3] = {};
};

// A kept actor for the colours (tiers_game.inc's tiers_paint_look finds its character on the game thread).
struct Mark {
  uint32_t guid = 0;
  uint8_t tier = 0;
  bool boss = false;
};

// The counts and the ring, copied on the logic thread for sbo-status.txt. spots: the kept actors with a place. marks:
// every kept actor, placed or not. Neither has a plain one. eve: our EVE's FSBActor +0x4cc location and +0x4e4 rotation
// (pitch, yaw, roll, degrees), when eve_ok.
struct View {
  size_t seen = 0, kept = 0;
  uint32_t raised = 0, kills = 0;
  std::array<Kill, kRingSize> ring{};
  std::vector<Spot> spots;
  std::vector<Mark> marks;
  bool eve_ok = false;
  float eve_at[3] = {}, eve_rot[3] = {};
  size_t elig = 0;   // the seen actors that were eligible Monsters when taken (status line elig=)
  size_t tiered = 0; // those of them that got a tier (tiered=): over the same set as elig, so tiered/elig is the rate
  // The kept actors watch() saw dead (life 3), paid or not, with no plain one: their count. dead[q % kRingSize] holds
  // the GUID of death q (from 0).
  uint32_t deaths = 0;
  std::array<uint32_t, kRingSize> dead{};
};

// One spot as EVE sees it: metres away (3D), metres above her (negative below) and the clock hour from her facing
// (12 ahead, 3 right, 6 behind, 9 left). UE's yaw turns clockwise seen from above, as atan2(dy, dx) does here.
struct Way {
  uint32_t metres = 0;
  int32_t up = 0;
  uint32_t hour = 12;
};
inline Way way_to(const float eve[3], float yaw, const float at[3]) {
  const float dx = at[0] - eve[0], dy = at[1] - eve[1], dz = at[2] - eve[2];
  Way w;
  w.metres = uint32_t(std::lround(std::sqrt(dx * dx + dy * dy + dz * dz) / 100.f));
  w.up = int32_t(std::lround(dz / 100.f));
  float rel = std::atan2(dy, dx) * 57.29578f - yaw;
  rel = std::fmod(std::fmod(rel, 360.f) + 360.f, 360.f);
  const uint32_t h = uint32_t(std::lround(rel / 30.f)) % 12;
  w.hour = h == 0 ? 12 : h;
  return w;
}

// The nearest kSpots kept actors, nearest first: " tw=<tier>.<boss>.<metres>.<up>.<hour>;..." (" tw=-" with none or
// with EVE unread). A non-finite place is left out.
inline std::string way_words(const View &v) {
  std::vector<std::pair<Way, const Spot *>> ways;
  if (v.eve_ok && std::isfinite(v.eve_rot[1]))
    for (const Spot &s : v.spots)
      if (std::isfinite(s.at[0]) && std::isfinite(s.at[1]) && std::isfinite(s.at[2]))
        ways.push_back({way_to(v.eve_at, v.eve_rot[1], s.at), &s});
  std::sort(ways.begin(), ways.end(), [](const auto &a, const auto &b) { return a.first.metres < b.first.metres; });
  std::string s = " tw=";
  for (size_t i = 0; i < ways.size() && i < kSpots; ++i)
    s += (i ? ";" : "") + std::to_string(ways[i].second->tier) + '.' + (ways[i].second->boss ? '1' : '0') + '.' +
         std::to_string(ways[i].first.metres) + '.' + std::to_string(ways[i].first.up) + '.' +
         std::to_string(ways[i].first.hour);
  return ways.empty() ? s + '-' : s;
}

// The newest kills, oldest first: " tk=<seq>.<tier>.<boss>.<id>.<index>;..." (" tk=-" with none).
inline std::string ring_words(const View &v) {
  std::string s = " tk=";
  const uint32_t first = v.kills > kRingSize ? v.kills - uint32_t(kRingSize) : 0;
  for (uint32_t q = first; q < v.kills; ++q) {
    const Kill &k = v.ring[q % kRingSize];
    if (q != first)
      s += ';';
    s += std::to_string(k.seq) + '.' + std::to_string(k.tier) + '.' + (k.boss ? '1' : '0') + '.' +
         std::to_string(k.spawn_id) + '.' + std::to_string(k.spawn_index);
  }
  return v.kills ? s : s + '-';
}

// A kept actor's character as the game thread found it: fight/tiers/paint.lua colours the actor at that address.
struct Paint {
  uint8_t tier = 0;
  bool boss = false;
  uint64_t character = 0; // its ASBCharacter, 0 when not found
};

// " tc=<tier>.<boss>.<hex address>;..." (" tc=-" with none). Hex in lower case without 0x; a character of 0 is left
// out.
inline std::string paint_words(const std::vector<Paint> &p) {
  std::string s = " tc=";
  bool any = false;
  for (const Paint &x : p) {
    if (!x.character)
      continue;
    char hex[17];
    std::snprintf(hex, sizeof hex, "%llx", static_cast<unsigned long long>(x.character));
    s += (any ? ";" : "") + std::to_string(x.tier) + '.' + (x.boss ? '1' : '0') + '.' + hex;
    any = true;
  }
  return any ? s : s + '-';
}

// A kept actor's death with the character a look found for it: fight/tiers/traits.lua's frenzy and split start
// only on one. seq: the death's number, from 1 (View::deaths).
struct Died {
  uint32_t seq = 0;
  uint64_t character = 0;
};

// " td=<seq>.<hex address>;..." (" td=-" with none), oldest first. Hex as in tc=.
inline std::string dead_words(const std::vector<Died> &d) {
  std::string s = " td=";
  for (size_t i = 0; i < d.size(); ++i) {
    char hex[17];
    std::snprintf(hex, sizeof hex, "%llx", static_cast<unsigned long long>(d[i].character));
    s += (i ? ";" : "") + std::to_string(d[i].seq) + '.' + hex;
  }
  return d.empty() ? s + '-' : s;
}

// A dead kept actor whose body still lies there: fight/tiers/paint.lua keeps its look.
struct Body {
  uint32_t guid = 0;
  uint64_t character = 0;
};

// " tb=<hex address>;..." (" tb=-" with none), oldest first. Hex as in tc=.
inline std::string body_words(const std::vector<Body> &b) {
  std::string s = " tb=";
  for (size_t i = 0; i < b.size(); ++i) {
    char hex[17];
    std::snprintf(hex, sizeof hex, "%llx", static_cast<unsigned long long>(b[i].character));
    s += (i ? ";" : "") + std::string(hex);
  }
  return b.empty() ? s + '-' : s;
}

// The game thread's side of the deaths (tiers_game.inc's tiers_paint_look). Each look hands over the view's deaths
// and the characters it found for the marks. A new death gets the character the look before found for its actor: the
// address paint.lua coloured. A death of an actor no look found is left out. The newest kRingSize stay.
class Deaths {
public:
  void look(uint32_t deaths, const std::array<uint32_t, kRingSize> &dead, const std::vector<Mark> &marks,
            const std::vector<Paint> &found) {
    for (uint32_t q = std::max(seen_, deaths > kRingSize ? deaths - uint32_t(kRingSize) : 0); q < deaths; ++q)
      for (const auto &l : last_)
        if (l.first == dead[q % kRingSize]) {
          list_.push_back({q + 1, l.second});
          if (list_.size() > kRingSize)
            list_.erase(list_.begin());
          bodies_.push_back({l.first, l.second});
          if (bodies_.size() > kMaxBodies)
            bodies_.erase(bodies_.begin());
          break;
        }
    seen_ = deaths;
    last_.clear();
    for (size_t i = 0; i < marks.size() && i < found.size(); ++i)
      if (found[i].character)
        last_.push_back({marks[i].guid, found[i].character});
  }
  const std::vector<Died> &list() const { return list_; }
  // Drops each body whose GUID no longer gives the same character and each whose actor is alive again (SB pools
  // bodies). look_up(guid): {its ASBCharacter, 0 for none; its life state}.
  template <class Find> void keep_bodies(Find look_up) {
    bodies_.erase(std::remove_if(bodies_.begin(), bodies_.end(),
                                 [&](const Body &b) {
                                   const std::pair<uint64_t, int32_t> now = look_up(b.guid);
                                   return now.first != b.character || alive(now.second);
                                 }),
                  bodies_.end());
  }
  void clear_bodies() { bodies_.clear(); } // A map load: GUIDs start again.
  const std::vector<Body> &bodies() const { return bodies_; }
  static constexpr size_t kMaxBodies = 64;

private:
  uint32_t seen_ = 0;
  std::vector<std::pair<uint32_t, uint64_t>> last_; // the last look's GUIDs and characters
  std::vector<Died> list_;
  std::vector<Body> bodies_;
};

// sbo-status.txt's tiers line (fight/tiers/tiers.lua reads it): tiers=<on|off|held|faulted> why=<word> run=<this
// DLL's run> seen=<n> raised=<n> kept=<n> tk=<ring> tw=<ways> tc=<characters> td=<deaths>
// tb=<bodies>. tiers_worker.inc adds the remix words (fight/tiers/remix/remix.h's status_words).
inline std::string status_line(const char *state, const char *why, uint64_t run, const View &v,
                               const std::vector<Paint> &paint, const std::vector<Died> &died,
                               const std::vector<Body> &bodies) {
  return std::string("tiers=") + state + " why=" + why + " run=" + std::to_string(run) +
         " seen=" + std::to_string(v.seen) + " elig=" + std::to_string(v.elig) + " tiered=" + std::to_string(v.tiered) +
         " raised=" + std::to_string(v.raised) + " kept=" + std::to_string(v.kept) +
         ring_words(v) + way_words(v) + paint_words(paint) + dead_words(died) + body_words(bodies);
}

// A `tiers set` line as link/protocol.h parsed it: rates in millionths, effect ids.
inline Line line_of(const std::array<uint32_t, 2> &rate, const std::array<int32_t, 3> &effects) {
  Line l;
  l.hp = float(rate[0]) / 1e6f, l.atk = float(rate[1]) / 1e6f, l.effects = effects;
  return l;
}

// What watch() needs of a kept actor this turn.
struct Seen {
  bool present = false; // still in the logic actor map
  int32_t life = 0;
  uint32_t last_player = 0; // la +0x638
  bool placed = false;      // at read (FSBActor +0x4cc)
  float at[3] = {};
};

struct Group;

class Tiers {
public:
  // The boss line's MaxHP raise from Dusk on (base kRaiseFrom). Lua's `sbo tiers bosshp off` sends the boss lines with
  // no HP. Off: the attack raise only, as before Dusk.
  bool boss_hp = true;

  // `tiers set <n> ...`; false for n outside 1-12, a rate outside 0-10 (NaN too) or a negative effect id.
  bool set(int n, const Line &l) {
    if (n < 1 || n > 2 * kTiers || !(l.hp >= 0 && l.hp <= 10) || !(l.atk >= 0 && l.atk <= 10))
      return false;
    for (const int32_t id : l.effects)
      if (id < 0)
        return false;
    lines_[size_t(n - 1)] = l;
    lines_[size_t(n - 1)].set = true;
    return true;
  }
  void force(uint8_t f) { force_ = f <= kForceBoss ? f : kForceNone; }
  // `tiers seed <n> near` (the pair of a Coop session is linked): a death within kNearCm of our EVE pays her too.
  // Off (solo), only a death with our EVE as the last player pays. Named nearby: `near` is a Windows macro.
  void nearby(bool on) { nearby_ = on; }
  // The group `tiers on` hands over. Each spawn rolls from spawn_rng(its seed, the spawn key). A new seed, new lines or
  // another base roll every actor again: a guest's own seed before she joined, the host's line after it, her own again
  // when she leaves. The actors seen are forgotten. The next census moves each kept one's raise to its new line in place
  // (retier()). The same group again changes nothing: `tiers off` only stops the job, so the raises stay through an
  // off. nearby alone changes no tier.
  void run(const Group &g);
  // The first census in play after a load: the actors it did not find left the map, so they no longer count and a
  // kept one leaves with no pay. One still there (a warp, a camp rest or a respawn that kept it) keeps its tier: it is
  // never raised twice. Only after a walk of the whole map: a cut census would drop actors it did not reach.
  void forget_absent(const std::vector<Actor> &actors) {
    std::unordered_map<uint32_t, Taken> seen;
    for (const Actor &a : actors)
      if (const auto s = seen_.find(a.guid); s != seen_.end())
        seen.insert(*s);
    seen_.swap(seen);
    kept_.erase(std::remove_if(kept_.begin(), kept_.end(), [&](const Kept &k) { return !seen_.count(k.guid); }),
                kept_.end());
  }

  // The census over the actors of the map. rolling false (off or held): no actor is taken as seen, so it rolls when
  // rolling comes back; dead ones are still noted, so a pooled body that comes back alive rolls again. hp_value(guid)
  // gives an actor's stats for the raise.
  template <class StatsOf> std::vector<Raise> census(const std::vector<Actor> &actors, bool rolling, StatsOf stats_of) {
    std::vector<Raise> out;
    // Spawn places of the live active bosses: the Monsters spawned within kArenaCm of one (its fight's adds) do not
    // roll. Spawn places, not live ones: every game reads the same spawn place for one spawn key, so an add is held on
    // each game alike wherever the boss and the add walked. An add first seen there is taken as seen, so it does not
    // roll again while it lives. A game that first sees it after the boss died rolls it: this rule depends on each
    // game's first sight and story state, unlike the seed roll.
    std::vector<const Actor *> arenas;
    for (const Actor &a : actors)
      if (a.type == kTypeBoss && alive(a.life) && a.active && a.spawned)
        arenas.push_back(&a);
    const auto in_arena = [&](const Actor &a) {
      if (!a.spawned)
        return false;
      for (const Actor *b : arenas)
        if (within(a.spawn_at, b->spawn_at, kArenaCm))
          return true;
      return false;
    };
    for (const Actor &a : actors) {
      auto s = seen_.find(a.guid);
      auto k = std::find_if(kept_.begin(), kept_.end(), [&](const Kept &x) { return x.guid == a.guid; });
      // Another FSBActor under a GUID seen or kept before (run() forgets the seen ones): a new actor. The old one left
      // the map: its kept entry ends with no pay, so no retier() moves the new actor's rates by the old raise.
      if ((s != seen_.end() && s->second.fsb != a.fsb) || (k != kept_.end() && k->fsb != a.fsb)) {
        if (s != seen_.end())
          seen_.erase(s), s = seen_.end();
        if (k != kept_.end())
          kept_.erase(k), k = kept_.end();
      }
      if (s != seen_.end() && !(s->second.gone && alive(a.life))) {
        s->second.gone = s->second.gone || gone(a.life);
        continue;
      }
      if (!rolling)
        continue;
      if (!alive(a.life) && !gone(a.life))
        continue; // not made yet: look again next census
      if (!gone(a.life) && !a.active)
        continue; // parked by SB (a story boss before its event): look again once SB wakes it
      if (k != kept_.end() && k->stale && a.pending)
        continue; // dying while raised under the group before: watch() pays it at that tier
      const bool extra = density_extra(a.spawn_id, a.spawn_index);
      const bool can = !(gone(a.life) || a.pending || a.controlled || a.player || a.spawn_id == 0 || !(a.row.found || extra));
      const bool rolls = can && a.type == kTypeMonster && !a.row.scripted && !in_arena(a);
      seen_[a.guid] = {a.fsb, gone(a.life), rolls && !extra}; // seen dead at first sight: it rolls when it comes back alive
      // Raised under this group: never twice. A boss whose MaxHP its raise moved keeps that raise while it lives, also
      // under a new group: a lower MaxHP would hold its HP at its old floor (see above).
      if (k != kept_.end() && (!k->stale || (k->boss && k->hp.on)))
        continue;
      uint8_t tier = 0;
      bool boss = false, plain = false;
      if (can && a.type == kTypeBoss) {
        if (base_ == 0 || base_ >= kRaiseFrom)
          tier = boss_tier(), boss = tier != 0, plain = base_ != 0; // Lua sends the boss lines up to the base only
      } else if (rolls) {
        if (extra)
          ; // The difficulty tier's line only.
        else if (force_ == kForceBoss)
          tier = boss_tier(), boss = tier != 0;
        else if (force_ != kForceNone)
          tier = force_;
        else if (!only_) {
          Rng r = spawn_rng(seed_, a.spawn_id, a.spawn_index);
          tier = roll(r, base_);
        }
        if (tier != 0)
          force_ = kForceNone; // force boss with no boss line waits for one
      }
      uint8_t at = tier; // the tier whose line it gets: the higher one of its own and the difficulty tier
      if (rolls && !boss) {
        tier = lined(tier), plain = tier == 0;
        at = std::max(tier, base_ >= kRaiseFrom ? lined(base_) : uint8_t(0));
        if (plain)
          tier = at;
      }
      const Line *l = at ? &lines_[size_t(boss ? at + kTiers - 1 : at - 1)] : nullptr;
      if (l && !l->set)
        l = nullptr;
      if (rolls && l && !plain)
        seen_[a.guid].tiered = true;
      if (k != kept_.end()) { // raised under the group before: its raise moves to this group's line in place
        Raise r = retier(l, stats_of(a.guid), !boss, k->hp, k->atk); // a live boss gets no MaxHP raise late
        r.guid = a.guid, r.tier = tier, r.boss = boss;
        if (l && !(k->line == *l)) {
          // shortcut: the old line's effects stay on the actor (no removal call read in Ghidra). The new line adds
          // its other ids. SP's world lines carry none (spmenu.lua writes "-"). Read SB's removal before SP sends any.
          for (const int32_t id : l->effects)
            if (id != 0 && std::find(k->line.effects.begin(), k->line.effects.end(), id) == k->line.effects.end())
              r.effects.push_back(id);
          ++raised_;
        }
        if (l)
          k->tier = tier, k->boss = boss, k->line = *l, k->stale = false, k->plain = plain;
        else
          kept_.erase(k);
        if (!r.stats.empty() || !r.effects.empty())
          out.push_back(std::move(r));
        continue;
      }
      // No cap on the kept actors: they are the raised ones still in the map (watch() drops the rest). A cap fills by
      // this game's history, so the same spawn would stay plain on one game while another raises it.
      if (!l)
        continue;
      const Stats was = stats_of(a.guid);
      Raise r = raise_of(*l, was, !boss || boss_hp_on(a, *l, was));
      r.guid = a.guid, r.tier = tier, r.boss = boss;
      Kept n{a.guid, a.fsb, tier, boss, a.spawn_id, a.spawn_index, false, {}, false, *l, {}, {}, plain};
      for (const Raise::Stat &x : r.stats) // what a later retier() moves: the two rates (HP follows MaxHP in SetStat)
        if (x.id == kStatMaxHpRate)
          n.hp = {true, was.max_hp_rate, was.max_hp_rate + x.delta, l->hp};
        else if (x.id == kStatAttackRate)
          n.atk = {true, was.attack_rate, was.attack_rate + x.delta, l->atk};
      kept_.push_back(n);
      ++raised_;
      out.push_back(std::move(r));
    }
    return out;
  }

  // Each turn while not held: the kept bosses whose MaxHP their raise moved. max_hp(guid) gives stat 2 now (NaN when
  // not found). put(guid) puts the floor row that runs on it on again. Once after the raise, then at each change of
  // stat 2 (fight.scaling's raise after ours too), so every floor stays at its percent of the MaxHP the boss has.
  template <class MaxHp, class Put> void floors(MaxHp max_hp, Put put) {
    for (Kept &k : kept_) {
      if (!k.boss || !k.hp.on)
        continue;
      const float m = max_hp(k.guid);
      if (std::isfinite(m) && m > 0 && m != k.floor_max) {
        k.floor_max = m;
        put(k.guid);
      }
    }
  }

  // The kill watch over the kept actors, each turn. look(guid) gives what the map holds of it. Life 3 with our EVE as
  // the last player, or with nearby() on within kNearCm of her (eve_at, when eve_placed: in a Coop session the partner
  // may land the last hit), is a kill; any other life 3, 4 or 5, or an actor gone from the map leaves with no pay.
  // Every life 3 is a death of the view (View::deaths), paid or not. A plain raise is neither.
  template <class Look> void watch(uint32_t eve, bool eve_placed, const float eve_at[3], Look look) {
    for (size_t i = 0; i < kept_.size();) {
      const Seen s = look(kept_[i].guid);
      if (s.present && !gone(s.life)) {
        if (s.placed)
          std::copy(s.at, s.at + 3, kept_[i].at), kept_[i].placed = true;
        ++i;
        continue;
      }
      const float *at = s.placed ? s.at : kept_[i].placed ? kept_[i].at : nullptr;
      const bool ours = (eve != 0 && s.last_player == eve) || (nearby_ && eve_placed && at && close_to(eve_at, at));
      if (s.present && s.life == 3 && !kept_[i].plain)
        dead_[deaths_++ % kRingSize] = kept_[i].guid;
      if (s.present && s.life == 3 && ours && !kept_[i].plain) {
        const Kept &k = kept_[i];
        ring_[seq_ % kRingSize] = {seq_ + 1, k.tier, k.boss, k.spawn_id, k.spawn_index};
        ++seq_;
      }
      kept_.erase(kept_.begin() + std::ptrdiff_t(i));
    }
  }

  // Whether census() needs this actor's spawn row: one not seen yet or seen dead (a pooled body back alive rolls again)
  // or another FSBActor under that GUID (a new actor). Rows of the others are never read; a boss holds its arena by
  // its spawn place.
  bool needs_row(const Actor &a) const {
    const auto s = seen_.find(a.guid);
    return s == seen_.end() || s->second.gone || s->second.fsb != a.fsb;
  }
  View view() const {
    View v{seen_.size(), kept_.size(), raised_, seq_, ring_, {}, {}, false, {}, {}, 0, 0, deaths_, dead_};
    for (const auto &s : seen_)
      v.elig += s.second.elig ? 1 : 0, v.tiered += s.second.tiered ? 1 : 0;
    for (const Kept &k : kept_) {
      if (k.plain)
        continue;
      v.marks.push_back({k.guid, k.tier, k.boss});
      if (k.placed) {
        Spot s;
        s.tier = k.tier, s.boss = k.boss;
        std::copy(k.at, k.at + 3, s.at);
        v.spots.push_back(s);
      }
    }
    return v;
  }

  size_t seen() const { return seen_.size(); }
  uint32_t raised() const { return raised_; }
  size_t kept() const { return kept_.size(); }
  uint32_t kills() const { return seq_; }

  std::string ring_words() const { return tiers::ring_words(view()); }

private:
  struct Kept {
    uint32_t guid;
    uint64_t fsb; // its FSBActor when raised: another one under the GUID is a new actor
    uint8_t tier;
    bool boss;
    uint32_t spawn_id, spawn_index;
    bool placed;
    float at[3];
    bool stale;    // raised under a group run() replaced: the next census moves its raise (retier())
    Line line;     // the line of its raise
    Moved hp, atk; // the two rates its raise moved
    bool plain;    // raised by the difficulty tier alone (Group::base)
    float floor_max = 0; // a boss's MaxHP (stat 2) at the last floors() put, 0 before the first
  };
  // Whether a boss's raise moves its MaxHP: boss_hp from Dusk on, not in the prologue zone, the rate below the cap.
  bool boss_hp_on(const Actor &a, const Line &l, const Stats &s) const {
    return boss_hp && base_ >= kRaiseFrom && !prologue(a.spawn_id) &&
           s.max_hp_rate + (1 + s.max_hp_rate) * l.hp < kBossRateCap;
  }
  static bool within(const float a[3], const float b[3], float cm) {
    const float dx = a[0] - b[0], dy = a[1] - b[1], dz = a[2] - b[2];
    return dx * dx + dy * dy + dz * dz <= cm * cm;
  }
  static bool close_to(const float a[3], const float b[3]) { return within(a, b, kNearCm); }
  // The tier itself, or the highest one below it that has a line (an older SP sends 1-3 only); 0 with none.
  uint8_t lined(uint8_t tier) const {
    while (tier != 0 && !lines_[size_t(tier - 1)].set)
      --tier;
    return tier;
  }
  // The highest boss line Lua set (Lua sends lines 7-12 only up to SP's highest open tier); 0 with none.
  uint8_t boss_tier() const {
    for (uint8_t t = kTiers; t >= 1; --t)
      if (lines_[size_t(t + kTiers - 1)].set)
        return t;
    return 0;
  }

  struct Taken {
    uint64_t fsb;
    bool gone; // seen dead since it was taken
    bool elig;           // an eligible Monster when taken (it rolled)
    bool tiered = false; // it got a tier of its own: not by the base alone
  };
  std::array<Line, 2 * kTiers> lines_{};
  std::unordered_map<uint32_t, Taken> seen_; // GUID: its FSBActor and whether it was seen dead
  std::vector<Kept> kept_;
  std::array<Kill, kRingSize> ring_{};
  std::array<uint32_t, kRingSize> dead_{}; // the GUIDs of the newest deaths (View::dead)
  uint32_t seq_ = 0, raised_ = 0, deaths_ = 0;
  uint8_t force_ = kForceNone;
  uint32_t seed_ = 0;
  uint8_t base_ = 0;
  bool only_ = false;
  bool nearby_ = false;
};

// One group from Lua as the worker stages it: `tiers seed` starts one with no line (nearby: `tiers seed <n> near`,
// the pair is linked), `tiers base` gives it the difficulty tier, each `tiers set` adds a line and
// `tiers on` hands the whole group to the job. A group sent again while on never leaves the job off or with part of its
// lines.
struct Group {
  std::array<Line, 2 * kTiers> lines{};
  uint32_t seed = 0;
  bool nearby = false;
  // `tiers base <0-6>`: the difficulty tier. The roll's chance and odds follow it (kChance, kWeights). From kRaiseFrom on
  // every eligible Monster has at least its line and a boss its boss line. 0: no such tier. only (`tiers base <1-6>
  // only`): this save's world tiers are off, so no Monster rolls.
  uint8_t base = 0;
  bool only = false;
  // `tiers remix off`: no enemy remix (fight/tiers/remix/remix.h) for this group. On by default.
  bool remix = true;
  void start(uint32_t s, bool n) { lines = {}, seed = s, nearby = n, base = 0, only = false, remix = true; }
  // False for a line Tiers::set() refuses.
  bool add(int n, const Line &l) {
    if (!Tiers().set(n, l))
      return false;
    lines[size_t(n - 1)] = l;
    lines[size_t(n - 1)].set = true;
    return true;
  }
};

inline void Tiers::run(const Group &g) {
  nearby_ = g.nearby;
  if (g.seed == seed_ && g.lines == lines_ && g.base == base_ && g.only == only_)
    return;
  seed_ = g.seed, lines_ = g.lines, base_ = g.base, only_ = g.only;
  seen_.clear();
  for (Kept &k : kept_)
    k.stale = true;
}

} // namespace sbo::fight::tiers
