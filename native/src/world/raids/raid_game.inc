// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// Raid bosses, the game half (world/raids/raid.h): the game thread reads the guards each frame and arms the job while a
// boss is asked, up or owes a despawn; the job on SB's logic thread runs raid.h's turn. A spawn: NewActor with no
// EventSpawn row (id 0, index 0: no zone storage, no quest event, no respawn, nothing saved), then, on the first watch
// with its stats set, the raid's MaxHP rate (stat 4), the HP it gains (stat 1) and attack rate (stat 28) added with
// ApplyStat, as fight/tiers/tiers_game.inc raises them. The watch:
// FindActor of our GUID each turn. A despawn: SB's despawn job, as fight.enemies' unmake sends it. SB's functions are
// glue/tick/fight_game_shared.inc's, called only from inside our job, as the fight's job calls them. The "world" of
// raid.h is a map-load count: a load after the ask refuses the spawn or ends the boss. Both threads run under this
// part's latch: the first fault ends raid bosses for the run. After sbo off or a latch the job's next run is its last:
// it despawns the live bosses (raid.h's finish) and pushes no more. A fault in the job despawns them in its handler
// when the fault was in this DLL, as fight's lift_after_fault does.

namespace sbo::pose {
namespace {
// world.raids' copies of fight/enemies/fight_game.inc's NewActor and Despawn types. NewActor 0x141ad24d0: the logic
// singleton, the charId, where, the rotation (pitch, yaw, roll), not a player (0) and its player ID (0), the
// EventSpawnId and SpawnIndex, the row's +0x14 field (0: no row), 0, 1, no extra data, 0, flag 0 and 0: the new logic
// actor, or null. Despawn 0x141b08a30: the job sender, the logic turn and the actor's GUID.
using RaidNewActor = void *(*)(void *logic, int32_t chr, const float *at, const float *rot, uint8_t player,
                               uint32_t player_id, uint32_t id, uint8_t index, uint64_t row_field, uint8_t, uint8_t,
                               const void *extra, uint8_t, uint8_t flag, uint64_t);
using RaidDespawn = void (*)(void *sender, uint32_t turn, uint32_t guid);
constexpr float kRaidPairApart = 300; // cm between a pair's two bosses at the spawn
bool raid_raised[raids::Raid::kBodies] = {}; // Under raid_m: each boss up has had its raise,
bool raid_floored[raids::Raid::kBodies] = {}; // and its floor once more after it.
raids::Fight raid_fights[raids::Raid::kBodies]; // Under raid_m: each boss's two log lines.
raids::Raid raid_core; // Under raid_m: raid_worker.inc asks and drops, the job turns and watches.
raids::Beat raid_beat;
std::mutex raid_m;                                 // raid_core (raid_worker.inc's): the worker locks, the job tries.
bool raid_held = false; // The logic thread's: the job holds raid_m (a fault there would leave it locked).
std::atomic<bool> raid_faulted{false}, raid_wants{false};
std::atomic<uint64_t> raid_fault_code{0}, raid_fault_rva{0}, raid_fault_address{0};
std::atomic<uint32_t> raid_epoch{0};                // Moved at each map load the game thread sees.
std::atomic<bool> raid_loading{true}, raid_theater{false}, raid_photo{false};
std::atomic<uint8_t> raid_zone_type{0};
std::atomic<int32_t> raid_respawn{0};
std::atomic<uint32_t> raid_eve{0};
bool raid_inited = false; // The game thread's: the ring's vtable set.
std::atomic<uint32_t> raid_boss[raids::Raid::kBodies] = {};      // The job's: each boss up's GUID, else 0.
std::atomic<uint64_t> raid_character[raids::Raid::kBodies] = {}; // The game thread's raid_look: its ASBCharacter.
raids::Look raid_looks[raids::Raid::kBodies]; // The game thread's.
std::atomic<uint32_t> raid_fallen[raids::Raid::kBodies] = {}; // The job's: each dead body to cover (raid.h), else 0.
raids::Cover raid_covers[raids::Raid::kBodies];               // The game thread's,
raids::Clock raid_cover_clock;                                // and their time.
std::atomic<bool> raid_cover_faulted{false};                  // The game thread's: no cover for the run.
std::mutex raid_said_m;
std::vector<std::string> raid_said; // Under raid_said_m: raid_look's lines, which raid_worker.inc's raid_status logs.
std::atomic<uint64_t> raid_spawn_ms{0}; // The job's: when it last called NewActor, for the frame gaps told.
raids::Gaps raid_gaps;                  // The game thread's.
std::mutex raid_warm_m;
std::vector<std::string> raid_warm_ask; // Under raid_warm_m: the worker's newest raid warm, none for off,
bool raid_warm_new = false;             // not taken by the game thread yet,
raids::Warm raid_warm_state = raids::Warm::none; // and what Lua is told.
std::atomic<bool> raid_warm_faulted{false};

raids::Env raid_env() {
  raids::Env e;
  e.theater = raid_theater, e.photo = raid_photo, e.world = raid_epoch, e.zone_type = raid_zone_type;
  e.respawn = raid_respawn, e.eve = raid_eve;
  return e;
}

// The logic actor of guid through FindActor, checked as tiers_read checks it, and its FSBActor; false when gone.
bool raid_find(uint64_t logic, uint32_t guid, uint64_t &la, uint64_t &fsb) {
  la = reinterpret_cast<uintptr_t>(
      game_function<FindActor>(kFindActor)(reinterpret_cast<void *>(logic), int32_t(guid)));
  if (!game::plausible(la) || at<uint64_t>(la) != base + (fight::kActorVtable - game::kImageBase) ||
      at<uint32_t>(la + fight::kGuid) != guid)
    return false;
  fsb = at<uint64_t>(la + fight::kFsb); // Logic actor +0x60, the FSBActor ApplyStat 0x141ba9960 reads.
  return game::plausible(fsb);
}

// The raid's raise, once per boss on the first watch whose stat 3 (MaxHPValue, FSBActor +0x124) is set: NewActor can
// return before the stats are filled. SetStat 0x141a68770 makes stat 2 (MaxHP) = (1 + stat 4) x stat 3 and clamps
// stat 1 (HP) to it, so a rate raise r adds stat 3 x r of HP to keep the boss full, as tiers.h's raise_of does.
// ApplyStat (stat, 0, delta, 0, no cause, 0, 0, 0, no notify, ignore NoDamage), as tiers_census calls it.
void raid_raise(uint64_t la, const raids::Spawn &s, float max_hp_value) {
  if (s.hp > 0) {
    game_function<ApplyStat>(kApplyStat)(reinterpret_cast<void *>(la), raids::kStatMaxHpRate, 0, s.hp, 0, nullptr, 0,
                                         0, 0, 0, 1);
    game_function<ApplyStat>(kApplyStat)(reinterpret_cast<void *>(la), raids::kStatHp, 0, max_hp_value * s.hp, 0,
                                         nullptr, 0, 0, 0, 0, 1);
  }
  if (s.atk > 0)
    game_function<ApplyStat>(kApplyStat)(reinterpret_cast<void *>(la), raids::kStatAttackRate, 0, s.atk, 0, nullptr,
                                         0, 0, 0, 0, 1);
}

// SB's despawn job for our GUID g when FindActor still has it.
void raid_despawn(uint64_t logic, uint32_t turn, uint32_t g) {
  uint64_t la = 0, fsb = 0, sender = at<uint64_t>(base + (fight::kJobSender - game::kImageBase));
  if (raid_find(logic, g, la, fsb) && game::plausible(sender)) // FUN_141b08a30(sender, turn, guid)
    game_function<RaidDespawn>(kDespawn)(reinterpret_cast<void *>(sender), turn, g);
}

void raid_say(const char *line); // below
// EVE's MaxHP for the log, 0 while she is not found.
float raid_eve_max_hp(uint64_t logic, uint32_t eve) {
  uint64_t la = 0, fsb = 0;
  return eve && raid_find(logic, eve, la, fsb) ? at<float>(fsb + fight::kStatBase + 4 * size_t(raids::kStatMaxHp)) : 0;
}
// The last line of each fight that is over: killed, or gone and why. A boss the raid no longer names (sbo off, or a new
// spawn asked right after a drop) was dropped. No read of the game.
__declspec(noinline) void raid_tell_over() {
  for (int i = 0; i < raids::Raid::kBodies; ++i) {
    const raids::State s = raid_core.state();
    const bool named = raid_core.guid(i) == raid_fights[i].guid;
    if (named && s == raids::State::up && !raid_core.down(i))
      continue;
    const std::string how = !named                                                   ? "gone (drop)"
                            : s == raids::State::up || s == raids::State::killed ? "killed"
                            : std::string(raids::state_word(s)) + " (" + raids::why_word(raid_core.why()) + ")";
    const std::string line = raid_fights[i].over(how, clock_us() / 1000);
    if (!line.empty())
      raid_say(line.c_str());
  }
}
// One turn's read of boss i for its fight's lines.
__declspec(noinline) void raid_tell_up(int i, float max_hp, float attack, float eve) {
  const std::string line =
      raid_fights[i].up(raid_core.guid(i), raid_core.spawn().tier, max_hp, attack, eve, clock_us() / 1000);
  if (!line.empty())
    raid_say(line.c_str());
}

// f(id) for each effect row that runs on the logic actor la (game/types.h's kEffects), false at a list it cannot read.
template <class F> bool raid_effects(uint64_t la, F &&f) {
  const uint64_t list = at<uint64_t>(la + fight::kEffects);
  const int32_t num = at<int32_t>(la + fight::kEffectCount);
  if (num < 0 || num > fight::kMaxEffects || (num && !game::plausible(list)))
    return false;
  for (int32_t i = 0; i < num; ++i) {
    const uint64_t effect = at<uint64_t>(list + 8 * size_t(i));
    if (!game::plausible(effect))
      return false;
    f(at<int32_t>(effect + fight::kEffectId));
  }
  return true;
}
// One EffectTable row on a boss, put on itself as fight/tiers/tiers_game.inc puts its rows on an enemy.
__declspec(noinline) void raid_put(uint64_t logic, uint64_t la, uint32_t guid, int32_t row, const char *why) {
  static const float kZero[3] = {};
  void *const boss = reinterpret_cast<void *>(la);
  const bool put = game_function<ApplyEffect>(kApplyEffect)(reinterpret_cast<void *>(logic), boss, boss, row, kZero, 0,
                                                            nullptr) != nullptr;
  raid_say(("raid boss " + std::to_string(guid) + " " + why + ": effect " + std::to_string(row) +
            (put ? " put" : " refused"))
               .c_str());
}
// Boss i the turn after its raise: the floor it spawned with once more, so that it is a percentage of the raised MaxHP.
__declspec(noinline) void raid_floor(uint64_t logic, uint64_t la, uint32_t guid) {
  int32_t row = 0;
  if (raid_effects(la, [&](int32_t id) { row = raids::floor_row(id) ? id : row; }) && row)
    raid_put(logic, la, guid, row, "floor after the raise");
}
// A boss at a floor or at 1 HP that only the story ends (raid.h's phase_row): the row that takes it on, at most one
// each kHeldMs.
__declspec(noinline) void raid_phase(int i, uint64_t logic, uint64_t la, uint64_t fsb) {
  static uint64_t last[raids::Raid::kBodies] = {}; // the job's
  static raids::Orbs orbs;                         // the job's
  const int32_t char_id = i ? raid_core.spawn().char2 : raid_core.spawn().char_id;
  const auto stat = [&](int n) { return at<float>(fsb + fight::kStatBase + 4 * size_t(n)); };
  const float hp = stat(raids::kStatHp), floor = at<float>(fsb + fight::kMinimumHp);
  if (char_id != raids::kOrbBoss && hp > 1 && !(floor > 0 && hp <= floor))
    return;
  const uint64_t now = clock_us() / 1000;
  if (last[i] && now - last[i] < raids::kHeldMs)
    return;
  int32_t ids[fight::kMaxEffects], n = 0;
  if (!raid_effects(la, [&](int32_t id) { ids[n++] = id; }))
    return;
  const auto runs = [&](int32_t id) { return std::find(ids, ids + n, id) != ids + n; };
  const bool missed = char_id == raids::kOrbBoss &&
                      orbs.missed(runs(raids::kOrbsOut), reinterpret_cast<const float *>(fsb + fight::kLocation));
  const int32_t row = missed ? raids::kOrbsShot : raids::phase_row(char_id, hp, floor, stat(raids::kStatMaxHp), runs);
  if (!row)
    return;
  last[i] = now;
  raid_put(logic, la, raid_core.guid(i), row,
           missed    ? "away from its orbs"
           : hp <= 1 ? "held at 1 HP"
                     : "held at its floor");
}

// The last run's work under raid_m (sbo off when off, else a latch): raid.h's finish, each live boss despawned now.
void raid_finish(bool off, uint64_t logic, uint32_t turn) {
  raid_core.finish(off, [&](uint32_t g) { raid_despawn(logic, turn, g); });
  for (auto &b : raid_boss)
    b = 0;
  raid_tell_over();
}

// One turn's work under raid_m: a despawn owed, then raid.h's turn.
void raid_turn(uint64_t logic, uint32_t turn) {
  if (const uint32_t g = raid_core.take_despawn())
    raid_despawn(logic, turn, g);
  const raids::Env e = raid_env();
  switch (raid_core.turn(e)) {
  case raids::Do::spawn: {
    const raids::Spawn &s = raid_core.spawn();
    const float rot[3] = {0, s.yaw, 0}; // pitch, yaw, roll
    // The first boss on the spot; a pair's second kRaidPairApart cm to the side of the first's facing.
    const float side = (s.yaw + 90.0f) * 3.14159265f / 180.0f;
    const float where[2][3] = {{s.x, s.y, s.z},
                               {s.x + kRaidPairApart * std::cos(side), s.y + kRaidPairApart * std::sin(side), s.z}};
    const int32_t chars[2] = {s.char_id, s.char2};
    uint32_t guid[2] = {};
    raid_spawn_ms = clock_us() / 1000;
    for (int i = 0; i < 2; ++i) {
      if (i == 1 && (!s.char2 || !guid[0]))
        break;
      const uint64_t la = reinterpret_cast<uintptr_t>(game_function<RaidNewActor>(kNewActor)(
          reinterpret_cast<void *>(logic), chars[i], where[i], rot, 0, 0, s.spawn_id, uint8_t(s.spawn_index), 0, 0,
          1, nullptr, 0, 0, 0));
      if (game::plausible(la))
        guid[i] = at<uint32_t>(la + fight::kGuid);
      raid_raised[i] = raid_floored[i] = false; // the raise waits for the first watch that reads stat 3
    }
    raid_core.spawned(guid[0], guid[1]);
    break;
  }
  case raids::Do::watch: {
    raids::Seen seen[raids::Raid::kBodies];
    const float eve = raid_eve_max_hp(logic, e.eve);
    for (int i = 0; i < raids::Raid::kBodies; ++i) {
      uint64_t la = 0, fsb = 0;
      if (!raid_core.guid(i) || raid_core.down(i) || !raid_find(logic, raid_core.guid(i), la, fsb))
        continue;
      seen[i].found = true;
      seen[i].life = at<int32_t>(fsb + fight::kLife);                                 // FSBActor +0x2600
      const float max_hp_value = at<float>(fsb + fight::kStatBase + 4 * size_t(raids::kStatMaxHpValue)); // +0x124
      if (!raid_raised[i] && max_hp_value > 0) {
        raid_raise(la, raid_core.spawn(), max_hp_value);
        raid_raised[i] = true;
      } else if (raid_raised[i] && !raids::dead(seen[i].life)) { // From the turn after the raise on.
        if (!raid_floored[i]) {
          raid_floored[i] = true;
          raid_floor(logic, la, raid_core.guid(i));
        }
        raid_tell_up(i, at<float>(fsb + fight::kStatBase + 4 * size_t(raids::kStatMaxHp)), // +0x120
                     at<float>(fsb + fight::kStatBase + 4 * size_t(raids::kStatAttack)), eve); // +0x180
      }
      seen[i].hp = int32_t(at<float>(fsb + fight::kStatBase + 4 * size_t(raids::kStatHp))); // stat 1, HP
      seen[i].last_player = at<uint32_t>(la + fight::kLastPlayer);                    // logic actor +0x638
      if (raid_raised[i] && !raids::dead(seen[i].life))
        raid_phase(i, logic, la, fsb);
      if (raids::dead(seen[i].life)) { // once: a boss down is not read again
        const int32_t char_id = i ? raid_core.spawn().char2 : raid_core.spawn().char_id;
        *reinterpret_cast<float *>(la + raids::kBodyTime) =
            raids::body_time(at<float>(la + raids::kBodyTime), char_id, !raid_cover_faulted);
        if (raids::covered(char_id))
          raid_fallen[i] = raid_core.guid(i);
      }
    }
    raid_core.watch(seen, e);
    break;
  }
  case raids::Do::none:
    break;
  }
  for (int i = 0; i < raids::Raid::kBodies; ++i)
    raid_boss[i] = raid_core.state() == raids::State::up && !raid_core.down(i) ? raid_core.guid(i) : 0;
  raid_tell_over();
}

__declspec(noinline) void raid_simulate_body(fight::Job &job) {
  const uint64_t block = base + (game::kGlobalsBlock - game::kImageBase);
  const uint64_t net = at<uint64_t>(block + fight::kNetAt), logic = at<uint64_t>(block + fight::kLogicAt);
  if (raid_beat.stale(job))
    return;
  if (!game::plausible(logic))
    return raid_beat.latch("nologic");
  const uint32_t turn = at<uint32_t>(logic + fight::kTurn);
  if (!raid_beat.fresh(job, turn))
    return;
  if (!game::plausible(net) || at<int32_t>(net + fight::kNetMode) != 0)
    return;
  const bool off = blocked, last = off || raid_beat.latched(); // sbo off or a latch: this run is the last.
  raid_beat.worked(job, turn, clock_us() / 1000);
  bool more = true;
  if (raid_m.try_lock()) { // Busy: the worker holds it for a moment; the next turn runs.
    raid_held = true;
    if (last) {
      raid_finish(off, logic, turn);
      more = false;
    } else {
      raid_turn(logic, turn);
      const raids::State st = raid_core.state();
      more = st == raids::State::asked || st == raids::State::up || raid_core.owes();
    }
    raid_wants = more;
    raid_held = false;
    raid_m.unlock();
  }
  if (more && (last || !raid_beat.latched())) // A last run that found raid_m busy tries again next turn.
    game_function<SendJob>(kSendJob)(nullptr, &job, 0); // Pushed from inside a drain: it lands on turn + 1.
}
// After a fault in the job, still on the logic thread: raid_m back when the fault came under it. The live bosses
// despawn once when the fault was in this DLL (one of our reads, so the game's state is whole); they stay when it was
// in the game's code, or when a fault comes here too.
__declspec(noinline) void raid_finish_body() {
  const uint64_t logic = at<uint64_t>(base + (game::kGlobalsBlock - game::kImageBase) + fight::kLogicAt);
  if (game::plausible(logic))
    raid_finish(false, logic, at<uint32_t>(logic + fight::kTurn));
}
void raid_finish_guarded() {
  __try {
    raid_finish_body();
  } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
  }
}
void raid_after_fault() {
  if (!std::exchange(raid_held, false))
    raid_m.lock();
  if (fault_in_dll(raid_fault_rva))
    raid_finish_guarded();
  raid_core.finish(false, [](uint32_t) {}); // Latched; what was not sent stays to the game, owed by no later run.
  raid_wants = false;
  raid_m.unlock();
}
void raid_job_simulate(void *self) {
  __try {
    raid_simulate_body(*static_cast<fight::Job *>(self));
  } __except (fault_filter(GetExceptionInformation(), raid_fault_code, raid_fault_rva, raid_fault_address)) {
    raid_beat.latch("fault");
    raid_after_fault();
    raid_faulted = true;
  }
}
const JobVtable kRaidJobVtable = {fight::job_release, raid_job_simulate, fight::job_nothing};

bool raid_plain(uint64_t from, void *out, size_t n) {
  std::memcpy(out, reinterpret_cast<const void *>(from), n);
  return true;
}
// ---- The colour: the boss's ASBCharacter for world/raids/zones/paint.lua (status line ch=) ----
// world.raids' copy of fight/tiers/tiers_game.inc's TiersFind and tiers_paint_look (enemy-tiers branch), for one GUID.
// The game thread finds the boss's character every kRaidLookMs through SB's two read-only lookups by GUID, as
// game/pilot.h's find_character makes them: FSBActorManager::FindActor 0x141aae0d0 (glue/tick/pilot_game_shared.inc's
// kFindFsb), then the registry's character map by the FSBActor's FGuid (+0x4a4) 0x14201d4e0 (kFindCharacter; 0 when
// pending kill or not an ASBCharacter). Never while a logic task runs: that task may grow both maps
// (pilot::logic_busy).
using RaidCharacterOf = void *(*)(void *map, const int32_t *guid); // 0x14201d4e0: (character map, int32 guid[4])
struct RaidFindCharacter {
  uint64_t fsb(uint64_t manager, uint32_t guid) {
    return reinterpret_cast<uintptr_t>(
        game_function<FindFsb>(kFindFsb)(reinterpret_cast<void *>(manager), int32_t(guid)));
  }
  uint64_t character(uint64_t map, const int32_t *guid) {
    return reinterpret_cast<uintptr_t>(
        game_function<RaidCharacterOf>(kFindCharacter)(reinterpret_cast<void *>(map), guid));
  }
};
using RaidSetDraw = void (*)(void *fsb, float cm); // raid.h's kSetDrawDistance
// No read of the game while the lock is held: a fault would leave it locked.
__declspec(noinline) void raid_say(const char *line) {
  std::lock_guard<std::mutex> lock(raid_said_m);
  raid_said.push_back(line);
}
// ---- The shows on a boss (raid.h's kCoverShow and kFallShow) ----
using RaidNewStage = int32_t *(*)(void *registry, int32_t *out, uint8_t release_when_done);
using RaidAddShow = int32_t (*)(void *registry, const int32_t *handle, const FStringArg *show, uint8_t as_given,
                                float rate, float delay, uint8_t step_gate, uint8_t b4d);
using RaidSetMainActor = void (*)(void *registry, const int32_t *handle, const void *actor_guid);
// A show on the actor of fsb. Null when it plays, else why not.
template <size_t C, size_t N>
const char *raid_show_play(const pilot::Globals &s, uint64_t fsb, const char16_t (&name)[C],
                           const char *const (&assets)[N]) {
  for (const char *path : assets)
    if (!bike_find(path))
      return "the show is not in memory";
  if (!s.shows)
    return "no show manager";
  void *reg = reinterpret_cast<void *>(s.reg);
  int32_t handle[4] = {};
  game_function<RaidNewStage>(raids::kNewHandle)(reg, handle, 1);
  if (!(handle[0] || handle[1] || handle[2] || handle[3]))
    return "no stage";
  const FStringArg show{name, int32_t(C), int32_t(C)}; // C: with its NUL.
  if (game_function<RaidAddShow>(raids::kAddShow)(reg, handle, &show, 0, 1.0f, 0.0f, 1, 0) < 0)
    return "the show is not found";
  game_function<RaidSetMainActor>(raids::kSetMainActor)(reg, handle,
                                                        reinterpret_cast<const void *>(fsb + pilot::kFsbGuid));
  return nullptr;
}
// The warp at the place of a boss that comes into sight (raid.h's kArriveMs). Null when it plays, else why not. Its own
// latch: after a fault bosses come into sight without it.
bool raid_arrive_faulted = false; // The game thread's.
__declspec(noinline) const char *raid_arrive_play(const pilot::Globals &s, uint64_t fsb) {
  return raid_show_play(s, fsb, raids::kCoverShow, raids::kCoverAssets);
}
const char *raid_arrive(const pilot::Globals &s, uint64_t fsb) {
  if (raid_arrive_faulted)
    return "a fault before";
  __try {
    return raid_arrive_play(s, fsb);
  } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
    raid_arrive_faulted = true;
    return "a fault, off until the game restarts";
  }
}
// A boss's character ch was found, with its FSBActor and root component: at the first look the warp plays at its
// place, then its draw distance is set and logged, with EVE's distance (-1: EVE not found). kGroundMs later its height
// again, which shows a fall through ground not loaded yet.
void raid_seen(const pilot::Globals &s, raids::Look &l, uint32_t guid, uint64_t now, uint64_t ch, uint64_t fsb,
               uint64_t root, uint64_t eve) {
  const auto place = reinterpret_cast<const float *>(root + pose::kWorldTransform + 0x10); // its world translation
  char line[240];
  if (l.first(guid, now)) {
    l.z = place[2];
    const char *why = raid_arrive(s, fsb);
    if (!why)
      l.arrive(now);
    std::snprintf(line, sizeof line, "raid boss %u arrives: %s%s", guid, why ? "no warp, " : "warp at its place",
                  why ? why : "");
    raid_say(line);
  }
  if (l.draw(guid, now)) {
    const float before = at<float>(fsb + raids::kFsbDraw);
    float metres = -1;
    if (game::plausible(eve)) {
      const auto e = reinterpret_cast<const float *>(eve + fight::kLocation); // FSBActor +0x4cc
      metres = std::sqrt((place[0] - e[0]) * (place[0] - e[0]) + (place[1] - e[1]) * (place[1] - e[1]) +
                         (place[2] - e[2]) * (place[2] - e[2])) / 100;
    }
    game_function<RaidSetDraw>(raids::kSetDrawDistance)(reinterpret_cast<void *>(fsb), raids::kDrawCm);
    std::snprintf(line, sizeof line,
                  "raid boss %u seen: %.0f m from EVE, draw %.0f to %.0f cm (its character %.0f, SB's default %.0f), "
                  "height %.0f",
                  guid, metres, before, at<float>(fsb + raids::kFsbDraw), at<float>(ch + raids::kCharacterDraw),
                  at<float>(base + (raids::kDefaultDraw - game::kImageBase)), l.z);
    raid_say(line);
  } else if (l.ground(guid, now)) {
    std::snprintf(line, sizeof line, "raid boss %u ground: height %.0f 3 s after %.0f", guid, place[2], l.z);
    raid_say(line);
  }
}
// ---- raid warm: the boss's blueprint classes loaded ahead (raid.h) ----
// One request at a time, as glue/tick/keep_game.inc asks SB's streamable manager. The keep holds its handles for the
// run; a boss's are let go when Lua says off or asks for another boss, so they do not add up. The handle's release is
// world.raids' copy of vehicles/bike/bike_game.inc's bike_release. Its own latch: after a fault the raid spawns
// without it. sbo off keeps the last handle until the game ends.
using RaidControllerCall = void (*)(uintptr_t controller);
using RaidControllerDelete = void (*)(uintptr_t controller, uint32_t flags);
// The game thread's: the paths asked, their handle {object, reference controller}, whether it still loads, the time of
// the ask and of the next look.
std::vector<std::string> raid_warm_paths;
uintptr_t raid_warm_handle[2] = {};
bool raid_warm_loads = false;
uint64_t raid_warm_since = 0, raid_warm_next = 0;

// No read of the game under raid_warm_m: a fault would leave it locked.
bool raid_warm_take() {
  std::lock_guard<std::mutex> lock(raid_warm_m);
  if (!raid_warm_new)
    return false;
  raid_warm_new = false;
  raid_warm_paths.swap(raid_warm_ask);
  return true;
}
__declspec(noinline) void raid_warm_tell(raids::Warm s) {
  std::lock_guard<std::mutex> lock(raid_warm_m);
  if (!raid_warm_new) // A newer ask: its own state stands.
    raid_warm_state = s;
}
// The TSharedPtr's end, as SB drops one inside 0x1445c5440 and 0x1445c2af0: the strong count (controller +8) down, at
// 0 DestroyObject (its vtable's first), then the weak count (+0xc) down, at 0 the deleting destructor (the second).
void raid_warm_release() {
  const uintptr_t ctrl = raid_warm_handle[1];
  raid_warm_handle[0] = raid_warm_handle[1] = 0;
  raid_warm_loads = false;
  if (!ctrl)
    return;
  const uintptr_t vtable = at<uintptr_t>(ctrl);
  if (_InterlockedDecrement(reinterpret_cast<volatile long *>(ctrl + bike::kStrong)) != 0)
    return;
  reinterpret_cast<RaidControllerCall>(at<uintptr_t>(vtable))(ctrl);
  if (_InterlockedDecrement(reinterpret_cast<volatile long *>(ctrl + bike::kWeak)) == 0)
    reinterpret_cast<RaidControllerDelete>(at<uintptr_t>(vtable + 8))(ctrl, 1);
}
// One request for raid_warm_paths: the array from GMalloc, handed to SB with the call. False with no handle.
bool raid_warm_request() {
  const uintptr_t engine = at<uintptr_t>(base + (bike::kEngineAt - game::kImageBase));
  const uintptr_t manager = game::plausible(engine) ? at<uintptr_t>(engine + bike::kAssetManager) : 0;
  const uintptr_t gmalloc = at<uintptr_t>(base + (kGMalloc - game::kImageBase));
  if (!game::plausible(manager) || !game::plausible(gmalloc))
    return false;
  const size_t count = raid_warm_paths.size();
  auto *paths = static_cast<SoftPath *>(reinterpret_cast<Malloc>(at<uintptr_t>(at<uintptr_t>(gmalloc) + kMallocSlot))(
      reinterpret_cast<void *>(gmalloc), count * sizeof(SoftPath), 0));
  if (!paths)
    return false;
  for (size_t k = 0; k < count; ++k)
    paths[k] = SoftPath{bike_name(raid_warm_paths[k].c_str(), 1), {}};
  PathsArg array{paths, int32_t(count), int32_t(count)};
  uint64_t delegate[2] = {};
  FStringArg debug_name{};
  game_function<RequestAsyncLoad>(bike::kRequestAsyncLoad)(manager + bike::kStreamable, raid_warm_handle, &array,
                                                           delegate, bike::kPriority, 0, 0, &debug_name);
  return raid_warm_handle[0] && raid_warm_handle[1];
}
// Each frame not loading a map: a new ask takes the place of the last one; a request under way is read every
// kWarmPollMs. The loaded flag comes for a path that did not load too, so each is then looked for in memory.
__declspec(noinline) void raid_warm_step(uint64_t now) {
  if (raid_warm_take()) {
    raid_warm_release();
    if (raid_warm_paths.empty())
      return raid_warm_tell(raids::Warm::none);
    if (!raid_warm_request()) {
      raid_warm_release();
      return raid_warm_tell(raids::Warm::failed);
    }
    raid_warm_loads = true, raid_warm_since = now, raid_warm_next = now;
  }
  if (!raid_warm_loads || now < raid_warm_next)
    return;
  raid_warm_next = now + raids::kWarmPollMs;
  const bool canceled = at<uint8_t>(raid_warm_handle[0] + bike::kCanceled);
  if (!canceled && !at<uint8_t>(raid_warm_handle[0] + bike::kLoaded))
    return;
  raid_warm_loads = false;
  size_t in = 0;
  for (const std::string &p : raid_warm_paths)
    in += bike_find(p.c_str()) != 0;
  raid_warm_tell(!canceled && in == raid_warm_paths.size() ? raids::Warm::ready : raids::Warm::failed);
  char line[320];
  std::snprintf(line, sizeof line, "raid warm: %zu of %zu in memory after %llu ms%s: %s", in, raid_warm_paths.size(),
                static_cast<unsigned long long>(now - raid_warm_since), canceled ? " (canceled)" : "",
                raid_warm_paths[0].c_str());
  raid_say(line);
}
void raid_warm_tick(uint64_t now) {
  if (raid_warm_faulted)
    return;
  __try {
    raid_warm_step(now);
  } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
    raid_warm_faulted = true;
    raid_warm_tell(raids::Warm::failed);
    raid_say("raid warm: a fault, off until the game restarts; bosses spawn without it");
  }
}

// ---- The frame gaps around a spawn (raid.h's Gaps) ----
// One line per gap: its ms, the ms since NewActor and since the boss's character was found, then the first boss's
// battle mode (FSBActor +0xb58), its AI's target (+0x9b8, an FSBActor) and the metres between EVE and it. The last
// three only with no logic task in flight, as raid_look reads.
__declspec(noinline) void raid_gap(uint64_t ms, uint64_t now) {
  char line[240], seen[32] = "not yet", boss[96] = "not read";
  if (raid_looks[0].guid && raid_looks[0].guid == raid_boss[0])
    std::snprintf(seen, sizeof seen, "%llu ms ago", static_cast<unsigned long long>(now - raid_looks[0].since));
  pilot::Globals s;
  if (!pilot::logic_busy(raid_plain, base) && pilot::globals(raid_plain, base, s) && raid_boss[0]) {
    RaidFindCharacter f;
    const uint64_t fsb = f.fsb(s.manager, raid_boss[0]), eve = f.fsb(s.manager, raid_eve);
    if (game::plausible(fsb) && game::plausible(eve)) {
      const uint64_t target = at<uint64_t>(fsb + pilot::kAiTarget);
      float d2 = 0;
      for (int k = 0; k < 3; ++k) {
        const float d = at<float>(fsb + fight::kLocation + 4 * size_t(k)) -
                        at<float>(eve + fight::kLocation + 4 * size_t(k)); // FSBActor +0x4cc
        d2 += d * d;
      }
      std::snprintf(boss, sizeof boss, "battle %d, target %s, %.0f m from EVE", at<uint8_t>(fsb + fight::kBattleFlag),
                    !target ? "none" : target == eve ? "EVE" : "other", std::sqrt(d2) / 100);
    }
  }
  std::snprintf(line, sizeof line, "raid gap %llu ms: %llu ms after the spawn, character seen %s, %s",
                static_cast<unsigned long long>(ms), static_cast<unsigned long long>(now - raid_spawn_ms), seen, boss);
  raid_say(line);
}

constexpr uint64_t kRaidLookMs = 250;
uint64_t raid_look_next = 0; // The game thread's.
// Once per kRaidLookMs while not loading: the character of each boss up, 0 with none, and raid_seen's once-per-boss
// work. A logic task in flight: a later frame tries again.
__declspec(noinline) void raid_look() {
  uint32_t guid[raids::Raid::kBodies];
  bool any = false;
  for (int i = 0; i < raids::Raid::kBodies; ++i) {
    guid[i] = raid_boss[i];
    if (!guid[i])
      raid_character[i] = 0, raid_looks[i] = raids::Look{};
    any = any || guid[i];
  }
  const uint64_t now = clock_us() / 1000;
  if (!any || now < raid_look_next)
    return;
  pilot::Globals s;
  if (pilot::logic_busy(raid_plain, base) || !pilot::globals(raid_plain, base, s))
    return;
  raid_look_next = now + kRaidLookMs;
  RaidFindCharacter f;
  for (int i = 0; i < raids::Raid::kBodies; ++i) {
    uint64_t fsb = 0, root = 0;
    if (guid[i])
      raid_character[i] = pilot::find_character(f, raid_plain, objects, s, guid[i], fsb, root);
    if (guid[i] && raid_character[i]) {
      raid_seen(s, raid_looks[i], guid[i], now, raid_character[i], fsb, root, f.fsb(s.manager, raid_eve));
      if (!raid_looks[i].drawn) // Under its warp: the next look when its draw distance is due.
        raid_look_next = std::min(raid_look_next, raid_looks[i].draw_at);
    }
  }
}

// ---- The cover of a dead body (raid.h's Cover) ----
using RaidHideCharacter = void (*)(void *character, uint8_t hide, uint8_t);
// Tachy's fall on her body ch (raid.h's kFallShow). Null when it plays, else why not.
const char *raid_fall_play(const pilot::Globals &s, uint64_t ch, uint64_t fsb) {
  const uint64_t list = at<uint64_t>(ch + raids::kCustomAnims);
  if (!game::plausible(list) || at<int32_t>(ch + raids::kCustomAnims + 8) <= raids::kKnockDownFront)
    return "no list of her animations";
  const auto &anim = *reinterpret_cast<const FStringArg *>(list + sizeof(FStringArg) * raids::kKnockDownFront);
  if (anim.num != int32_t(std::size(raids::kFallPath)) || !game::plausible(reinterpret_cast<uintptr_t>(anim.data)) ||
      std::memcmp(anim.data, raids::kFallPath, sizeof raids::kFallPath) != 0)
    return "her knockdown animation is another one";
  return raid_show_play(s, fsb, raids::kFallShow, raids::kFallAssets);
}
// The fall is on her body ch (raid.h's kFallSeenMs).
bool raid_fall_plays(uint64_t ch) {
  const uint64_t clip = bike_find(raids::kFallAssets[1]), slots = at<uint64_t>(ch + anim::kSlots);
  if (!clip || !game::plausible(slots))
    return false;
  const uint64_t name = at<uint64_t>(clip + pilot::kObjectName);
  for (int32_t k = 0, n = at<int32_t>(ch + anim::kSlotCount); k < n; ++k) {
    const uint64_t slot = slots + raids::kSlotBytes * size_t(k);
    if (at<uint8_t>(slot + anim::kSlotPlaying) && at<uint64_t>(slot + anim::kSlotName) == name &&
        at<float>(slot + anim::kSlotWeight) > 0)
      return true;
  }
  return false;
}
void raid_hide(uint64_t ch) {
  game_function<RaidHideCharacter>(raids::kHideCharacter)(reinterpret_cast<void *>(ch), 1, 0);
}
// Each frame not loading a map while a body waits for a step. A logic task in flight: the next frame tries again.
__declspec(noinline) void raid_cover_step(uint64_t now) {
  for (int i = 0; i < raids::Raid::kBodies; ++i) {
    using C = raids::Cover;
    C &c = raid_covers[i];
    const uint32_t guid = raid_fallen[i];
    pilot::Globals s;
    if ((c.step(guid, now) == C::none && c.next != C::warp) || pilot::logic_busy(raid_plain, base) ||
        !pilot::globals(raid_plain, base, s))
      continue;
    RaidFindCharacter f;
    uint64_t fsb = 0, root = 0;
    const uint64_t ch = pilot::find_character(f, raid_plain, objects, s, guid, fsb, root);
    char line[160];
    if (!ch) { // SB removed her body, or its character is not made.
      c.next = C::none;
      std::snprintf(line, sizeof line, "raid boss %u dead: its character is gone", guid);
      raid_say(line);
      continue;
    }
    if (c.next == C::warp && c.lost(raid_fall_plays(ch), now)) {
      std::snprintf(line, sizeof line, "raid boss %u dead: its fall does not play", guid);
      raid_say(line);
    }
    for (C::Do todo; (todo = c.step(guid, now)) != C::none;) { // A step not played: the next one in this frame.
      const char *why = nullptr;
      if (todo == C::fall)
        why = raid_fall_play(s, ch, fsb);
      else if (todo == C::warp)
        why = raid_show_play(s, fsb, raids::kCoverShow, raids::kCoverAssets);
      else
        raid_hide(ch);
      c.made(!why, now);
      const char *what = todo == C::fall ? "she goes down" : todo == C::warp ? "warp over its body" : "hidden";
      std::snprintf(line, sizeof line, "raid boss %u dead: %s%s%s", guid, what, why ? " not played, " : "",
                    why ? why : "");
      raid_say(line);
    }
  }
}
// After a fault in a step: each dead body hidden at once, so none stands there until SB removes it.
__declspec(noinline) void raid_cover_hide() {
  pilot::Globals s;
  if (pilot::logic_busy(raid_plain, base) || !pilot::globals(raid_plain, base, s))
    return;
  for (const auto &guid : raid_fallen) {
    RaidFindCharacter f;
    uint64_t fsb = 0, root = 0;
    if (const uint64_t ch = guid ? pilot::find_character(f, raid_plain, objects, s, guid, fsb, root) : 0)
      raid_hide(ch);
  }
}
void raid_cover_hide_guarded() {
  __try {
    raid_cover_hide();
  } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
  }
}
void raid_cover_tick(uint64_t now) {
  if (raid_cover_faulted)
    return;
  __try {
    raid_cover_step(now);
  } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
    raid_cover_faulted = true;
    raid_cover_hide_guarded();
    raid_say("raid cover: a fault, off until the game restarts; the next body goes after 0.6 s");
  }
}

// The game thread's frame: the guards raid.h's turn reads, then the arm while a boss is wanted.
__declspec(noinline) void raid_frame() {
  const uint64_t block = base + (game::kGlobalsBlock - game::kImageBase);
  const uint64_t net = at<uint64_t>(block + fight::kNetAt), logic = at<uint64_t>(block + fight::kLogicAt),
                 world = at<uint64_t>(block + fight::kWorldAt);
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  const uintptr_t tables = at<uintptr_t>(base + (travel::kTablesAt - game::kImageBase));
  const bool made = game::plausible(client) && game::plausible(tables) && game::plausible(world) &&
                    game::plausible(logic) && game::plausible(net);
  const bool load = !made || at<int32_t>(client + travel::kFlow) != travel::kInGame ||
                    at<int32_t>(client + travel::kPhase) != travel::kPlaying;
  if (load && !raid_loading)
    ++raid_epoch;
  raid_loading = load;
  if (load) {
    for (auto &c : raid_character)
      c = 0;
    // A GUID may come back on the next map. 0 also ends the body's Cover at its next step.
    for (auto &g : raid_fallen)
      g = 0;
    raid_gaps.stop();
    raid_beat.arm(false, 0, false, 0, 0);
    return;
  }
  const uint64_t now = clock_us() / 1000;
  if (const uint64_t ms = raid_gaps.frame(now, raid_spawn_ms))
    raid_gap(ms, now);
  raid_warm_tick(now);
  raid_look();
  raid_cover_tick(raid_cover_clock.at(now, raid_photo || fight::world_paused(base, raid_plain)));
  const uint64_t zone = at<uint64_t>(client + lobby::kZone); // A copy, as 0x141ce8050 passes its local.
  const uint8_t *row = game_function<const uint8_t *(*)(const uint64_t *)>(lobby::kCurrentZoneRow)(&zone);
  raid_zone_type = row ? row[lobby::kZoneType] : 0;          // ZoneTable row +0x25, ESBZoneType
  raid_theater = theater_was.plays || theater_faulted;
  raid_photo = fight::photo_mode(base, raid_plain);
  raid_respawn = at<int32_t>(world + travel::kRespawn);       // world +0x1c4
  raid_eve = at<uint32_t>(client + slot::kPlayerGuid);         // client +0x58
  const int32_t mode = at<int32_t>(net + fight::kNetMode);
  const bool go = raid_wants && mode == 0; // After sbo off too, until the job's last run despawned our bosses.
  const uint32_t turn = go ? at<uint32_t>(logic + fight::kTurn) : 0;
  const uint64_t task = go ? at<uint64_t>(logic + fight::kTask) : 0;
  const bool paused = go && fight::world_paused(base, raid_plain);
  if (fight::Job *j = raid_beat.arm(go, turn, paused, task, clock_us() / 1000))
    game_function<SendJob>(kSendJob)(nullptr, j, 0);
}
// Each frame on the pinned build until the latch, while sbo off has not come or raid_wants holds: after sbo off until
// the job's last run despawned our bosses.
void raid_tick() {
  if (!std::exchange(raid_inited, true))
    raid_beat.init(&kRaidJobVtable);
  __try {
    raid_frame();
  } __except (fault_filter(GetExceptionInformation(), raid_fault_code, raid_fault_rva, raid_fault_address)) {
    raid_beat.latch("fault");
    raid_faulted = true;
  }
}
} // namespace
} // namespace sbo::pose
