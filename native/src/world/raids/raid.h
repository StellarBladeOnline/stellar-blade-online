// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Raid bosses' native half, free of Windows: the parse of `raid spawn`'s fields, the spawn guards, the states, the
// death rule, the killer match and sbo-status.txt's raid line (world/raids/raid.lua reads it). The logic job on SB's
// logic thread fills Env and Seen each turn, asks turn() what to do, makes the call and reports back with spawned()
// or watch(). tests/native/world/raids/raid_test.cpp checks this file.
//
// The facts (build 26123051, read in Ghidra):
// - ZoneTable row byte +0x25 is ESBZoneType (enumerators at 0x145e29730): 0 None, 1 Public, 2 TrainningRoom,
//   3 SpiritRoom, 4 TestZone, 5 BossChallenge, 6 Nikke. The boss spawns only in a Public zone.
// - FSBActor +0x2600 is ESBActorLifeState (enumerators at 0x145e279d0): 0 None, 1 Spawn, 2 Coma, 3 Dead, 4 Despawn,
//   5 Destroy, 6 Spawning. 0x141a6f32c writes 3 at death. 4 and 5 come only from the despawn path (the actor
//   manager's list 0x141ab0810, then the actor tick 0x141a590e0), with or without a death before. Only 3 is a death.
// - Logic actor +0x638 is the logic death's fallback killer GUID (0x141bafd31). EVE's own GUID is client +0x58.
//   Equal and not 0 is a kill by EVE. A kill whose cause argument was set may read 0 here: killer=0, no pay. It is
//   set when the boss targeted EVE or her hit landed (game/types.h's kLastPlayer): EVE engaged it, not only hit last.
// - World +0x1c4 is the camp process type (ESBInteractCamp at 0x145e2b1a0: 0 Interact, 1 InteractWithResetZone,
//   2 OnlyResetZone). 0x141ca7040 sets it to 1 at rest. 2 is a respawn request (read in game, game/travel.h).
// - Logic actor +0x324 (float) is a dead body's time left in s. The logic death 0x141baf820 sets it from the
//   CharacterTable row's DespawnTimeAfterDeath (+0x2a0) once the life reads 3. The logic actor's tick 0x141ba1810
//   counts it down and calls the despawn 0x141b08a30 below 0. A negative one is left alone: that body stays.
#pragma once

#include "game/keep.h" // path_ok

#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

namespace sbo::raids {

constexpr uint8_t kZonePublic = 1;   // ESBZoneType Zone_Public (0x145e29730)
constexpr int32_t kLifeDead = 3;     // ESBActorLifeState_Dead at FSBActor +0x2600, written at death by 0x141a6f32c
constexpr int32_t kRespawning = 2;   // world +0x1c4 from a respawn request on
constexpr float kMaxRate = 50;       // catalogue hp and atk rates: 0 to 50
// FSBActor stats (fight/tiers/tiers.h reads the same): 1 HP; 4 MaxHPRate, MaxHP = (1 + stat 4) x stat 3 (SetStat
// 0x141a68770), and HP gains the raise too; 28 PhysicAttackRate, which derives stat 26.
constexpr int kStatHp = 1, kStatMaxHpValue = 3, kStatMaxHpRate = 4, kStatAttackRate = 28;
// Read for the fight's log lines: 2 MaxHP (FSBActor +0x120) and 26 PhysicAttackPower (+0x180), which is
// (1 + stat 28) x stat 27. SetStat 0x141a68770 writes both.
constexpr int kStatMaxHp = 2, kStatAttack = 26;

// The death rule: 4 (Despawn) and 5 (Destroy) also follow a plain despawn, so they are not a kill.
inline bool dead(int32_t life) { return life == kLifeDead; }

constexpr size_t kBodyTime = 0x324; // logic actor: a dead body's time left
constexpr float kMaxBody = 10;      // s: the longest of the raid bosses' rows, Tachy's 134.5 left out
// Tachy's CharacterTable row (RL_B_Tachy_001, world/raids/zones/bodies.lua). Her death show M_Tachy_Dead has no
// animation and her row names no despawn show, so her body would stand in a T-pose until it goes.
constexpr int32_t kTachy = 985040110;
constexpr float kTachyBody = 1.8f; // s: her fall and the warp below, before the fall's show ends (2 s)
constexpr float kTachyBare = 0.6f; // s: with no cover, after a fault in it
// The time left a raid boss's dead body gets: SB's, kMaxBody at most, less for Tachy. covers: her cover still works.
inline float body_time(float left, int32_t char_id, bool covers) {
  const float most = char_id != kTachy ? kMaxBody : covers ? kTachyBody : kTachyBare;
  return left > most ? most : left;
}

// Five raid bosses need help at a floor. Four of them cannot die alone: a MinimumHP row holds their HP, and what ends
// it is the story's, which a raid has not. The watch puts the game's own row on such a boss while its HP is at its floor (stat 107 of game/types.h):
// - Providence (RL_B_ExoSuit_001): the last steps of its M_ExoSuit_AreaExplosion put MinimumHP_30p on it. Only the
//   stance M_ExoSuit_Phase3 ends that row, and it starts below 30 %: FUN_141a66760 (check 2, UnderRate) asks for HP
//   (FSBActor +0x11c) / MaxHP (+0x120) strictly under 30 x 0.01 (0x14674f354). The story plays a scene there
//   (game/boss_rows.h's Nest_10 rows). MinimumHP_Dispel lets the next hit take it below.
// - Raven (RL_B_Raven_001): M_Raven_PhaseChange starts her phase 2, whose stance ends the floor. A scene puts it.
// - Scarlet (RL_B_Scarlet_001): M_Scarlet_PhaseChangeStart opens the skills that end in her phase 2. An event puts it
//   (NK_Boss_Scarlet_E_ActorEff_003). It lasts 90 s, so it comes again should she not get through them in that time.
//   Her phase 2 puts MinimumHP_5p, which no row ends: the story plays her last scene there.
// - Mann (CHAL_XION_M_Mann_01): M_Mann_PhaseChange starts his phase 2, whose skill M_Mann_PhaseChange ends his last
//   floor. An event puts it (Xion_Boss_Mann_E_ActorEff_006).
// - The Unidentified Naytiba (RL_B_RavenBeast_001): at the 40 % floor of its phase 2 its own skill
//   M_RavenBeast_PhaseChange3 starts phase 3 and moves EVE to a place of the story arena (M_RavenBeast_PhaseChange3_Move4). In a raid she falls
//   to her death there. So the row of phase 3 comes first. Its stance ends the floor.
// Mann and the two Royal Guards stand at 1 HP after that: their rows carry Passive_Immortal, whose end is the story's
// as well. Passive_Immortal_Dispel ends it, as EVE's backstab does: the next hit kills.
// The others end their floors with their own skills. IDs: EffectTable and CharacterTable of build 26123051.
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
    {985040120, kFloorDispel, 0, 0, 0.305f}, // over its last floor (30 %), under the one before (31 %)
    {985040119, 5053001, 0, 0, 1},
    {985040122, 5961992, 5961001, 0, 1}, // then: M_Scarlet_Phase2
    {985040122, kFloorDispel, 0, 5961001, 0.055f},
    {205901000, 5901018, 0, 0, 1},
    {985040118, 5042002, 5042002, 5042001, 0.405f}, // M_RavenBeast_Phase2 to M_RavenBeast_Phase3
};
constexpr uint64_t kHeldMs = 1000; // between two of them, should SB refuse one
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
// The Unidentified Naytiba (RL_B_RavenBeast_001) flies off once in each of its phases 2 and 3 (its skill
// M_RavenBeast_FlyRoutine1) and fires three orbs at the place it stands on. Its stance takes no damage in that time.
// All three shot down: M_RavenBeast_FlyRoutine1_Dispel ends the stance and it falls, stunned. All three landed on it:
// its kill strike. In a raid it flies to its story arena and zones/home.lua puts it back, where no orb lands. So it
// gets the row of three orbs shot down.
// IDs: CharacterTable and EffectTable of build 26123051. EffectCombinationTable 500020 and 500021 count the orbs.
constexpr int32_t kOrbBoss = 985040118;
constexpr int32_t kOrbsOut = 5042226;  // M_RavenBeast_FlyRoutine1FX: on from the shot to the stance's end
constexpr int32_t kOrbsShot = 5042229; // M_RavenBeast_FlyRoutine1_Dispel
constexpr float kOrbsMissCm = 2000;    // from the place it fired at
struct Orbs {
  bool out = false;
  float at[2] = {};
  // Each turn. running: kOrbsOut is on it. pos: its place now. True while its orbs cannot reach it.
  bool missed(bool running, const float *pos) {
    if (running && !out)
      at[0] = pos[0], at[1] = pos[1];
    out = running;
    return out && std::hypot(pos[0] - at[0], pos[1] - at[1]) > kOrbsMissCm;
  }
};
// MinimumHP_95p to MinimumHP_0.5p: each holds a percentage of the MaxHP its boss has when the row starts.
// SB puts a boss's first one on at its spawn, before the raid's raise, so it goes on once more after the raise.
constexpr int32_t kFirstFloor = 1001300, kLastFloor = 1001322;
inline bool floor_row(int32_t id) { return id >= kFirstFloor && id <= kLastFloor; }

// What Tachy's body does in that time: she goes down with a show of her own animation, then goes away under
// M_Common_WarpLarge, the despawn show SB plays for other large monsters.
// FUN_141ab0810 plays a row's despawn show with these calls, in this order, on the registry 0x1470373c8:
// - FUN_14228a1b0(registry, out handle, byte): a new stage and its handle, all 0 with no stage. The byte goes to the
//   stage's +0xa6. With 1 the show tick FUN_1425bdf30 drops the stage once its shows ended. SB passes 0 and keeps the
//   handle in the actor; we keep none, so we pass 1.
// - FUN_14228ab60(registry, handle, FString *show, 0, rate 1, delay 0, 1, 0): adds the show. 0 puts the show's path
//   under /Game/Art/Show/. The answer is its slot, -1 when the show is not found.
// - FUN_14228a790(registry, handle, FSBActor +0x4a4): the actor it plays on.
// kCoverMs later the body is hidden with FUN_142044220(ASBCharacter *, byte hide, byte), as SB's shows hide a character
// (FUN_142434590). It sets the character's +0x3042, which keeps it hidden, and AActor::bHidden (+0x58, bit 0x20). The
// last byte counts only for a show again. SB pools its characters (FUN_142405a40). Taking one from the pool again
// (FUN_142121f40) clears +0x3042 through FUN_142121710, then bHidden through the vtable's +0x338 (0x142043d70): the next
// Tachy is in sight. It does not clear a component's own hidden flag. The show's particles have no follow flag: they
// stay at the spot. All on the game thread only.
constexpr uint64_t kNewHandle = 0x14228a1b0, kAddShow = 0x14228ab60, kSetMainActor = 0x14228a790,
                   kHideCharacter = 0x142044220;
constexpr char16_t kCoverShow[] = u"Despawn/M_Common_WarpLarge";
// Loaded ahead with every boss's class (raid warm, zones/bodies.lua's B.WARP), the fall's assets with hers (B.EXTRA).
// One not in memory: that show is not played, for AddShow would load it in the frame.
constexpr const char *kCoverAssets[] = {
    "/Game/Art/Show/Despawn/M_Common_WarpLarge.M_Common_WarpLarge",
    "/Game/Art/FX/Char/Monster/Common/Warp/NS_monsterWarp_Large.NS_monsterWarp_Large",
    "/Game/Sound/Skill/Common/M_Warp_L_Cue.M_Warp_L_Cue"};
constexpr uint64_t kCoverMs = 150; // The show's own length (EndTime 0.15 s).

// The fall: the show SB's effect KnockDownBackward_Boss plays to knock a boss down. Its one key is an animation key
// (2 s, it holds the last pose) with bUseCharacterCustomAnim and CustomAnim KnockDown_Start_Front. For such a key
// FUN_142439300 takes the path from the character's own list, TArray<FString> at ASBCharacter +0x1318 (count +0x1320),
// at the key's ESBCharacterCustomAnim. FUN_142276b20 fills it, called from FUN_141a77b10 with 0x28 for
// KnockDown_Start_Front (the enum's 40). The show is played only where that entry is kFallPath: with an empty entry
// FUN_1420b7800 plays nothing and she would stand there. Her pelvis is at 13 cm after 0.53 s and lies still from
// 0.93 s on (the animation's bone keys in the game's pak).
constexpr char16_t kFallShow[] = u"Condition/Result_State_KnockDown_S_Bw_Boss";
constexpr char16_t kFallPath[] = u"Animation/Result_State_KnockDown_S_Fw"; // under her folder, as the list has it
constexpr const char *kFallAssets[] = {
    "/Game/Art/Show/Condition/Result_State_KnockDown_S_Bw_Boss.Result_State_KnockDown_S_Bw_Boss",
    "/Game/Art/Character/Monster/CH_M_NA_21/Animation/Result_State_KnockDown_S_Fw.Result_State_KnockDown_S_Fw"};
constexpr size_t kCustomAnims = 0x1318; // ASBCharacter: the list's data, its count at +8
constexpr int32_t kKnockDownFront = 0x28;
constexpr uint64_t kFallMs = 1200; // from the fall to the warp
// Whether it plays: FUN_1420b7800 refuses it without a word where the slot holds a play of a higher priority. So each
// frame until the warp one of her custom animation slots (game/anim.h, 0x70 bytes each in FUN_1420b2d70) has to hold
// the fall's name, be playing and have a weight: UpdateCustomAnimWeight FUN_1420ab760 writes 0 where the slot's node
// does not play. The key has no blend in and holds its end, so the weight is there from the start to the warp.
constexpr size_t kSlotBytes = 0x70;
constexpr uint64_t kFallSeenMs = 100; // the time its show gets to start it

inline bool covered(int32_t char_id) { return char_id == kTachy; }
// The game thread's steps for one body: the fall, kFallMs later the warp, kCoverMs later the hide, each once. A step
// that could not be played gives way to the next in the same frame, so she never stands there. Times are Clock's.
struct Cover {
  enum Do : uint8_t { none, fall, warp, hide };
  uint32_t guid = 0;
  Do next = none;
  uint64_t due = 0;                           // when next is
  Do step(uint32_t fallen, uint64_t now_ms) { // fallen: the dead body's GUID, 0 for none
    if (fallen != guid)
      guid = fallen, next = fallen ? fall : none, due = 0;
    return now_ms >= due ? next : none;
  }
  // The step of step() was made. played: its show is on the body.
  void made(bool played, uint64_t now_ms) {
    due = played ? now_ms + (next == fall ? kFallMs : kCoverMs) : 0;
    next = next == fall ? warp : next == warp ? hide : none;
  }
  // Asked each frame between the fall and the warp: true once when the fall is not on her body. The warp is due then.
  bool lost(bool plays, uint64_t now_ms) {
    if (next != warp || plays || now_ms >= due || now_ms + kFallMs < due + kFallSeenMs)
      return false;
    due = now_ms;
    return true;
  }
};
// The ms of the world: it stands still in a pause and in photo mode, as her fall and her body's time do.
struct Clock {
  uint64_t last = 0, held = 0;
  uint64_t at(uint64_t now_ms, bool still) { // each frame
    if (still && last)
      held += now_ms - last;
    last = now_ms;
    return now_ms - held;
  }
};

// SB's draw distance of one actor. FUN_141a86890(FSBActor *, float cm) stores it at FSBActor +0x5c0, then writes the
// character's +0xb8 (its DrawDistance) and marks its meshes for a new render state: the game thread only.
// FUN_141a6a150 calls it with the EventSpawn row's +0x4c. Our bosses have no row, so +0x5c0 stays 0 and FUN_141a868e0
// takes the global 0x146d3241c instead (FUN_141aac720 fills it from SB's config, 5000 cm by default).
constexpr uint64_t kSetDrawDistance = 0x141a86890, kDefaultDraw = 0x146d3241c;
constexpr size_t kFsbDraw = 0x5c0, kCharacterDraw = 0xb8;
constexpr float kDrawCm = 12000;    // Past the zones' 100 m leash (world/raids/zones/rules.lua).
// A boss comes into sight under the same warp. Until kSetDrawDistance is called at its first look, SB's default keeps a
// boss 90 m away out of sight: the warp plays there first and the call follows kArriveMs later. Its particles do not
// hang on the boss's draw distance: their key's player FUN_14245cdb0 and the spawn in it FUN_14245bc20 test none.
constexpr uint64_t kArriveMs = 150;
constexpr uint64_t kGroundMs = 3000; // The second read of a boss's height, for the log.

// The game thread's looks at one boss (raid_game.inc's raid_look): what is done once per boss. A new Look once it goes.
struct Look {
  uint32_t guid = 0;
  uint64_t since = 0;
  float z = 0; // the boss's height at the first look
  bool grounded = false, drawn = false;
  uint64_t draw_at = 0; // when its draw distance is due
  // The first look that has guid's character.
  bool first(uint32_t g, uint64_t now_ms) {
    if (!g || g == guid)
      return false;
    guid = g, since = draw_at = now_ms, grounded = drawn = false;
    return true;
  }
  void arrive(uint64_t now_ms) { draw_at = now_ms + kArriveMs; } // The warp plays at its place.
  // Once, when its draw distance is due.
  bool draw(uint32_t g, uint64_t now_ms) {
    if (!g || g != guid || drawn || now_ms < draw_at)
      return false;
    return drawn = true;
  }
  // Once, kGroundMs after it.
  bool ground(uint32_t g, uint64_t now_ms) {
    if (!g || g != guid || grounded || now_ms < since + kGroundMs)
      return false;
    return grounded = true;
  }
};

// raid warm: the boss's blueprint classes loaded ahead of its spawn by SB's async loader (raid_game.inc's
// raid_warm_step). NewActor's character otherwise loads them on the game thread in one frame. The state for Lua: failed
// when a path is not in memory after the load, so the spawn loads it as before.
constexpr int kMaxWarm = 6;
constexpr uint64_t kWarmPollMs = 250;
enum class Warm : uint8_t { none, loading, ready, failed };
// The words after `raid warm`: "off" (no path) or 1 to kMaxWarm object paths as the keep takes them.
inline bool parse_warm(const std::string &text, std::vector<std::string> &paths) {
  paths.clear();
  std::istringstream in(text);
  for (std::string w; in >> w;)
    paths.push_back(w);
  if (paths.size() == 1 && paths[0] == "off") {
    paths.clear();
    return true;
  }
  for (const std::string &p : paths)
    if (!keep::path_ok(p))
      return false;
  return !paths.empty() && paths.size() <= size_t(kMaxWarm);
}
// sbo-status.txt's raid_warm=<state> <every path asked, separated by spaces, or ->, the line after raid=.
inline std::string warm_line(Warm s, const std::vector<std::string> &paths) {
  static const char *const w[] = {"none", "loading", "ready", "failed"};
  std::string line = std::string("raid_warm=") + w[int(s)] + (paths.empty() ? " -" : "");
  for (const std::string &p : paths)
    line += " " + p;
  return line;
}

// The frame gaps the log tells around a boss's spawn: over kGapMs, in a frame that began at most kGapAfterMs after it.
constexpr uint64_t kGapMs = 50, kGapAfterMs = 10000;
struct Gaps {
  uint64_t last = 0;
  // This frame's gap in ms when it is one to tell, else 0. spawn: the time of the last spawn, 0 for none.
  uint64_t frame(uint64_t now_ms, uint64_t spawn) {
    const uint64_t from = last ? last : now_ms;
    last = now_ms;
    return spawn && now_ms >= spawn && now_ms - from > kGapMs && from <= spawn + kGapAfterMs ? now_ms - from : 0;
  }
  void stop() { last = 0; } // A map load: its frames are no hitch.
};

// `raid spawn <tier> <char> <spawn id> <index> <x> <y> <z> <yaw> <hp> <atk> [<char 2>]`, the words after `raid spawn`.
// char 2: a pair fight's second CharacterTable row, spawned beside the first; 0 or absent for one boss.
struct Spawn {
  int tier = 0;
  int32_t char_id = 0, char2 = 0;
  uint32_t spawn_id = 0, spawn_index = 0;
  float x = 0, y = 0, z = 0, yaw = 0, hp = 0, atk = 0;
};

namespace detail {
inline bool whole(const std::string &w, long long lo, long long hi, long long &out) {
  char *end = nullptr;
  out = std::strtoll(w.c_str(), &end, 10);
  return !w.empty() && *end == '\0' && out >= lo && out <= hi;
}
inline bool real(const std::string &w, float &out) {
  char *end = nullptr;
  out = std::strtof(w.c_str(), &end);
  return !w.empty() && *end == '\0' && std::isfinite(out);
}
} // namespace detail

// False for a field count other than 10 or 11, a tier outside 1-6, a negative id, an index outside 0-255, a place or
// yaw not finite or a rate outside 0-50. Char 0 is taken: NewActor returns null for it and the job answers nospawn.
inline bool parse_spawn(const std::string &line, Spawn &s) {
  std::istringstream in(line);
  std::string w[12];
  int n = 0;
  while (n < 12 && in >> w[n])
    ++n;
  if (n != 10 && n != 11)
    return false;
  long long second = 0;
  if (n == 11 && !detail::whole(w[10], 0, INT32_MAX, second))
    return false;
  long long v[4];
  const long long hi[4] = {6, INT32_MAX, UINT32_MAX, UINT8_MAX}; // SpawnIndex: NewActor's byte, logic actor +0x620.
  for (int i = 0; i < 4; ++i)
    if (!detail::whole(w[i], i == 0 ? 1 : 0, hi[i], v[i]))
      return false;
  float f[6];
  for (int i = 0; i < 6; ++i)
    if (!detail::real(w[4 + i], f[i]))
      return false;
  if (!(f[4] >= 0 && f[4] <= kMaxRate && f[5] >= 0 && f[5] <= kMaxRate))
    return false;
  s.tier = int(v[0]), s.char_id = int32_t(v[1]), s.spawn_id = uint32_t(v[2]), s.spawn_index = uint32_t(v[3]);
  s.x = f[0], s.y = f[1], s.z = f[2], s.yaw = f[3], s.hp = f[4], s.atk = f[5], s.char2 = int32_t(second);
  return true;
}

enum class State { off, idle, asked, up, killed, gone, fault, refused };
// nospot: kept for older status readers; no longer given (every raid zone spot is read in game).
enum class Why { none, theater, photo, eve, world, zone, nospawn, lost, drop, nospot };
enum class Do { none, spawn, watch }; // what the job does this turn

inline const char *state_word(State s) {
  static const char *const w[] = {"off", "idle", "asked", "up", "killed", "gone", "fault", "refused"};
  return w[int(s)];
}
inline const char *why_word(Why y) {
  static const char *const w[] = {"none",    "theater", "photo", "eve",  "world",
                                  "zone",    "nospawn", "lost",  "drop", "nospot"};
  return w[int(y)];
}

// The job's reads of the turn.
struct Env {
  bool theater = false, photo = false;
  uint32_t world = 0;    // the world FName's index at client +0x60
  uint8_t zone_type = 0; // ZoneTable row +0x25 of the zone at client +0x68; 0 without a row
  int32_t respawn = 0;   // world +0x1c4
  uint32_t eve = 0;      // client +0x58
};

// What FindActor gave for our GUID.
struct Seen {
  bool found = false;
  int32_t life = 0;         // FSBActor +0x2600
  int32_t hp = 0;           // stat 1
  uint32_t last_player = 0; // logic actor +0x638
};

// The log's two lines of one boss's fight: once it is up with its raise in its stats, and once it ends.
struct Fight {
  uint32_t guid = 0; // the boss the first line told of, 0 for none
  uint64_t since = 0;
  float max_hp = 0, attack = 0, eve = 0; // stats 2 and 26 and EVE's stat 2 at the last read; 0: not read
  // One turn's read of the boss alive. The first line, or "".
  std::string up(uint32_t g, int tier, float hp, float atk, float eve_hp, uint64_t now_ms) {
    const bool first = g != guid;
    if (first)
      since = now_ms, eve = 0;
    guid = g, max_hp = hp, attack = atk;
    if (eve_hp > 0)
      eve = eve_hp; // A turn that does not find her keeps the last one.
    return first ? "raid boss " + std::to_string(g) + " up: raid tier " + std::to_string(tier) + ", " + numbers() : "";
  }
  // The boss the first line told of is over (how: killed, or gone and why). The last line, or "" without a first.
  std::string over(const std::string &how, uint64_t now_ms) {
    if (!guid)
      return "";
    const std::string line = "raid boss " + std::to_string(guid) + " " + how + " after " +
                             std::to_string((now_ms - since) / 1000) + " s: " + numbers();
    guid = 0;
    return line;
  }

private:
  static std::string whole(float v) { return v > 0 ? std::to_string(std::llround(v)) : "unread"; }
  std::string numbers() const {
    return "MaxHP " + whole(max_hp) + ", attack " + whole(attack) + " (stat 26), EVE's MaxHP " + whole(eve);
  }
};

class Raid {
public:
  static constexpr int kBodies = 2; // a pair fight's two bosses at most

  // `raid spawn`. world: the world FName index the game thread read at the ask. False while off, faulted or with a
  // boss of ours asked or alive.
  bool ask_spawn(const Spawn &s, uint32_t world) {
    if (state_ == State::off || state_ == State::fault || state_ == State::asked || state_ == State::up)
      return false;
    spawn_ = s, world_ = world, hp_ = 0, by_ = 0, killer_ = false;
    ++asks_;
    clear_bodies();
    set(State::asked, Why::none);
    return true;
  }

  // One turn of the logic job. Asked: the guards in order, then Do::spawn. Up: Do::watch, also in a cutscene or
  // photo mode, which only stop a spawn.
  Do turn(const Env &e) {
    if (state_ == State::up)
      return Do::watch;
    if (state_ != State::asked)
      return Do::none;
    const Why w = e.theater                  ? Why::theater
                  : e.photo                  ? Why::photo
                  : e.respawn >= kRespawning ? Why::eve
                  : e.world != world_        ? Why::world
                  : e.zone_type != kZonePublic ? Why::zone
                                               : Why::none;
    if (w != Why::none) {
      set(State::refused, w);
      return Do::none;
    }
    return Do::spawn;
  }

  // An asked spawn refused before any game read (the glue's: no spot is read in game yet).
  void refuse(Why w) {
    if (state_ == State::asked)
      set(State::refused, w);
  }

  // NewActor's answers: the GUIDs, 0 for a null actor. The first is the raid: 0 refuses with nospawn (a second made
  // anyway despawns). A null second leaves one boss up.
  void spawned(uint32_t guid, uint32_t guid2 = 0) {
    if (state_ != State::asked)
      return;
    if (guid == 0) {
      despawn_[0] = guid2;
      return set(State::refused, Why::nospawn);
    }
    guid_[0] = guid, guid_[1] = guid2;
    set(State::up, Why::none);
  }

  // The watch of one turn while up: seen[i] for guid(i); a boss already dead or not spawned is not read. One lost
  // while alive ends the raid (lost); the raid is killed once every boss is dead, killer when EVE's GUID killed one.
  void watch(const Seen *seen, const Env &e) {
    if (state_ != State::up)
      return;
    int32_t hp = 0;
    for (int i = 0; i < kBodies; ++i) {
      if (!guid_[i] || down_[i])
        continue;
      if (!seen[i].found) { // gone without a death: the other boss, if any, despawns
        down_[i] = true;
        return end(Why::lost);
      }
      if (dead(seen[i].life)) {
        down_[i] = true, by_ = seen[i].last_player;
        killer_ = killer_ || (e.eve != 0 && seen[i].last_player == e.eve);
      } else {
        hp += seen[i].hp;
      }
    }
    hp_ = hp;
    if (!alive_count())
      return set(State::killed, Why::none);
    if (e.respawn >= kRespawning)
      return end(Why::eve);
    if (e.world != world_)
      return end(Why::world);
  }
  void watch(const Seen &s, const Env &e) { // one boss
    const Seen seen[kBodies] = {s, Seen{}};
    watch(seen, e);
  }

  // `raid drop`: our bosses despawn. A raid already over keeps its state.
  void drop() {
    if (state_ == State::up)
      end(Why::drop);
    else if (state_ == State::asked)
      set(State::gone, Why::drop);
  }

  // sbo off and on. Off despawns the live bosses once and refuses every spawn.
  void set_off(bool off) {
    if (state_ == State::fault || off == (state_ == State::off))
      return;
    if (!off)
      return set(State::idle, Why::none);
    uint32_t owed[kBodies] = {};
    if (state_ == State::up)
      for (int i = 0; i < kBodies; ++i)
        owed[i] = down_[i] ? 0 : guid_[i];
    *this = Raid{};
    state_ = State::off;
    for (int i = 0; i < kBodies; ++i)
      despawn_[i] = owed[i];
  }

  // A fault caught by the part's guard: latched until the game restarts. The live bosses despawn once.
  void fault() {
    if (state_ == State::up)
      owe_alive();
    set(State::fault, why_);
  }

  // The job's last run (raid_game.inc), after sbo off (off) or a latch: the core ends as set_off or fault does and
  // send(guid) despawns each live boss it owes at once, a pair's two in that run, since no turn follows.
  template <class Send> void finish(bool off, Send &&send) {
    if (off)
      set_off(true);
    else
      fault();
    while (const uint32_t g = take_despawn())
      send(g);
  }

  // A GUID the job sends to the despawn job, once each; 0 for none. The job tries FindActor first.
  uint32_t take_despawn() {
    for (uint32_t &g : despawn_)
      if (g)
        return std::exchange(g, 0u);
    return 0;
  }

  // A despawn the job still owes: the job runs until it took them.
  bool owes() const { return despawn_[0] != 0 || despawn_[1] != 0; }
  State state() const { return state_; }
  Why why() const { return why_; }
  uint32_t guid(int i = 0) const { return guid_[i]; }
  bool down(int i) const { return down_[i]; } // guid(i) died this raid
  bool killer() const { return killer_; }
  const Spawn &spawn() const { return spawn_; }

  // raid=<state> why=<word> tier=<t> guid=<n> hp=<n> killer=<0|1> by=<guid> world=<fname index> guid2=<n>
  // asks=<n>. hp: the bosses alive, summed. guid2: a pair's second boss, 0 for one boss. asks: the spawns taken, so
  // Lua tells a refusal from the same one before it.
  std::string status_line() const {
    return std::string("raid=") + state_word(state_) + " why=" + why_word(why_) + " tier=" +
           std::to_string(spawn_.tier) + " guid=" + std::to_string(guid_[0]) + " hp=" + std::to_string(hp_) +
           " killer=" + (killer_ ? "1" : "0") + " by=" + std::to_string(by_) + " world=" + std::to_string(world_) +
           " guid2=" + std::to_string(guid_[1]) + " asks=" + std::to_string(asks_);
  }

private:
  void set(State s, Why w) { state_ = s, why_ = w; }
  int alive_count() const {
    int n = 0;
    for (int i = 0; i < kBodies; ++i)
      n += guid_[i] && !down_[i];
    return n;
  }
  void owe_alive() {
    for (int i = 0; i < kBodies; ++i)
      if (guid_[i] && !down_[i])
        despawn_[i] = guid_[i];
  }
  void clear_bodies() {
    for (int i = 0; i < kBodies; ++i)
      guid_[i] = 0, down_[i] = false;
  }
  void end(Why w) {
    owe_alive();
    set(State::gone, w);
  }

  State state_ = State::idle;
  Why why_ = Why::none;
  Spawn spawn_;
  uint32_t world_ = 0, by_ = 0, asks_ = 0;
  uint32_t guid_[kBodies] = {}, despawn_[kBodies] = {};
  bool down_[kBodies] = {};
  int32_t hp_ = 0;
  bool killer_ = false;
};

} // namespace sbo::raids
