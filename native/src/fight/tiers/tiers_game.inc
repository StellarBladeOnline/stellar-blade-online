// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).

namespace sbo::pose {
namespace {
// ---- World tiers (fight/tiers/tiers.h): the game thread's hold and arm, the job on SB's logic thread ----
// The worker hands Lua's lines over under tiers_m; the job takes them with try_lock only. The game thread reads the
// hold each frame (a map load, the net mode, the zone's type, a cutscene, photo mode) and arms the job by
// fight/tiers/beat.h's rule. The job runs once per logic turn, pushing itself again from inside SB's drain as the
// fight's job does: a census every fight::kCensusTurns turns (new rolls only while nothing holds them), the kill
// watch every turn. Both threads run under this part's latch: the first fault ends world tiers for the run. Off ends
// the job: the raises already made stay on their actors, so the same group sent again changes nothing. A new group
// moves each kept raise to its new line at the next census (Tiers::run, retier()). After a fault or sbo off the raises
// already made stay on their actors until these leave the map. After sbo off the job ends at its next turn.
// SB's functions, called only from inside the job and as the fight's job calls them (glue/tick/fight_game_shared.inc):
// FindActor, the EventSpawnTable row by EventSpawnId, ApplyStat (stat, 0, delta, 0, no cause, 0, 0, 0, no notify,
// ignore NoDamage) and the effect call with the actor as its own caster. The game thread calls SB's zone row of the
// client's zone 0x141d01910 (game/sbo.h's kCurrentZoneRow), as SBO Xion's guard does, once the tables are made.
fight::tiers::Tiers tiers_core; // The logic thread's.
fight::tiers::Beat tiers_beat;
char tiers_map_said[200] = {}; // The refused actor map's values, written once before the latch; tiers_pass says them.
std::atomic<bool> tiers_faulted{false}, tiers_on{false};
std::atomic<bool> tiers_heard{false}; // A tiers line taken this run: the module talks (remix_game.inc's early patch).
std::atomic<uint64_t> tiers_fault_code{0}, tiers_fault_rva{0}, tiers_fault_address{0};
std::atomic<uint8_t> tiers_hold{uint8_t(fight::tiers::Hold::load)}; // The game thread's last read.
std::atomic<uint32_t> tiers_epoch{0};                               // Moved at each map load the game thread sees.
std::atomic<uint32_t> tiers_eve{0};                                 // Our EVE's GUID (client +0x58), 0 when unread.
// Lua's lines, under tiers_m: the worker's copy, numbered so the job takes each change once.
struct TiersWant {
  uint32_t seq = 0;
  fight::tiers::Group group; // the last group `tiers on` handed over: its seed, nearby, base and lines
  uint8_t force = 0;
  bool forced = false;
};
std::mutex tiers_m;
TiersWant tiers_want;
fight::tiers::Group tiers_next; // Under tiers_m: the group being sent, until its `tiers on`.
std::mutex tiers_view_m;          // The status line's copy.
fight::tiers::View tiers_view;    // Under tiers_view_m.
bool tiers_inited = false;        // The game thread's: the ring's vtable set.
// The logic thread's.
uint32_t tiers_seq = 0, tiers_epoch_seen = 0, tiers_census_turn = fight::kNever;
bool tiers_prune = false; // A load since the last whole walk in play: forget_absent() is due.
std::vector<fight::tiers::Actor> tiers_actors;
std::vector<uint64_t> tiers_las, tiers_fsbs; // Each census actor's logic actor and FSBActor, in tiers_actors' order.

// The logic thread's reads of one logic actor (fight's Engine::live without its alive and life filters: a dead actor
// counts for the census too). False when the slot holds no logic actor of that GUID.
bool tiers_read(uint64_t la, uint32_t guid, fight::tiers::Actor &a, uint64_t &fsb) {
  if (!game::plausible(la) || at<uint64_t>(la) != base + (fight::kActorVtable - game::kImageBase) ||
      at<uint32_t>(la + fight::kGuid) != guid)
    return false;
  fsb = at<uint64_t>(la + fight::kFsb);
  if (!game::plausible(fsb))
    return false;
  a = fight::tiers::Actor();
  a.guid = guid;
  a.fsb = fsb; // Logic actor +0x60 (ApplyStat 0x141ba9960 reads its FSBActor there): a new one is a new actor.
  a.controlled = at<uint8_t>(la + fight::kControlled) == 1;
  a.pending = at<uint8_t>(la + fight::kPendingDeath) != 0;
  a.spawn_id = at<uint32_t>(la + fight::kSpawnId);
  a.spawn_index = at<uint8_t>(la + fight::kSpawnIndex); // A byte: the constructor zeroes it at 0x141b9fbf9.
  a.life = at<int32_t>(fsb + fight::kLife);
  a.type = at<uint8_t>(fsb + fight::kActorType);
  a.active = at<uint8_t>(fsb + fight::tiers::kActive) != 0; // FSBActor +0x26a8, SetActiveActor 0x141a51c60's flag
  a.player = at<uint8_t>(fsb + fight::kPlayer) != 0;
  // Logic actor +0x624: its spawn place (cm), which CreateClientActor 0x141ba7f60 stores at 0x141ba8756 (fight/tiers/
  // tiers.h). A live boss holds back the Monsters spawned near its spawn place.
  for (int k = 0; k < 3; ++k)
    a.spawn_at[k] = at<float>(la + fight::tiers::kSpawnPlace + 4 * size_t(k));
  a.spawned = fight::tiers::spawn_set(a.spawn_at);
  return true;
}
// Stats 3, 4 and 28 at FSBActor +0x118 + 4t (SetStat 0x141a68770 stores stat t there, 0x141a6879b).
fight::tiers::Stats tiers_stats(uint64_t fsb) {
  const auto stat = [&](int t) { return at<float>(fsb + fight::kStatBase + 4 * size_t(t)); };
  fight::tiers::Stats s;
  s.max_hp_value = stat(fight::kMaxHpValue), s.max_hp_rate = stat(fight::tiers::kStatMaxHpRate);
  s.attack_rate = stat(fight::tiers::kStatAttackRate);
  return s;
}
// The census: the logic actor map walked as fight's Engine::walk walks it (at most fight::kMaxCensus slots), each
// actor read, its spawn row read when census() needs it, then SB's calls for each raise census() makes.
void tiers_census(uint64_t logic, bool rolling) {
  using namespace fight; // kMaxSlots is named fight:: below: game/table.h's sbo::pose::kMaxSlots (64) would hide it.
  const uint64_t data = at<uint64_t>(logic + kMapData), heap = at<uint64_t>(logic + kMapBitsHeap);
  const int32_t num = at<int32_t>(logic + kMapNum), bits = at<int32_t>(logic + kMapNumBits);
  const int32_t slots = std::min(num, bits);
  if (num < 0 || bits < 0 || num > fight::kMaxSlots || bits > fight::kMaxSlots || (slots && !game::plausible(data)) ||
      (heap ? !game::plausible(heap) : bits > kInlineBits)) {
    std::snprintf(tiers_map_said, sizeof tiers_map_said,
                  "tiers: actor map refused: logic 0x%llx data 0x%llx num %d bits %d heap 0x%llx",
                  static_cast<unsigned long long>(logic),
                  static_cast<unsigned long long>(data), num, bits, static_cast<unsigned long long>(heap));
    return tiers_beat.latch("map");
  }
  const uint64_t words = heap ? heap : logic + kMapBits;
  const uint64_t holder = at<uint64_t>(base + (kTables - game::kImageBase));
  const uint64_t tables = game::plausible(holder) ? at<uint64_t>(holder + kTablesAt) : 0;
  tiers_actors.clear(), tiers_las.clear(), tiers_fsbs.clear();
  tiers_actors.reserve(kMaxCensus), tiers_las.reserve(kMaxCensus), tiers_fsbs.reserve(kMaxCensus); // Once.
  for (int32_t w = 0; w * 32 < slots && tiers_actors.size() < kMaxCensus; ++w) {
    const uint32_t word = at<uint32_t>(words + 4 * uint64_t(w));
    for (int32_t b = 0; b < 32 && w * 32 + b < slots && tiers_actors.size() < kMaxCensus; ++b) {
      if (!(word >> b & 1))
        continue;
      const uint64_t element = data + uint64_t(w * 32 + b) * kElement;
      tiers::Actor a;
      uint64_t fsb = 0;
      const uint64_t la = at<uint64_t>(element + 8);
      if (!tiers_read(la, at<uint32_t>(element), a, fsb))
        continue;
      if (rolling && a.spawn_id && game::plausible(tables) && tiers_core.needs_row(a)) {
        const uint64_t row = reinterpret_cast<uintptr_t>(
            game_function<SpawnRow>(kSpawnRow)(reinterpret_cast<void *>(tables), 0, a.spawn_id));
        uint8_t block[tiers::kRowRead];
        if (game::plausible(row))
          std::memcpy(block, reinterpret_cast<const void *>(row), sizeof block);
        a.row = tiers::row_of(game::plausible(row) ? block : nullptr);
      }
      tiers_actors.push_back(a), tiers_las.push_back(la), tiers_fsbs.push_back(fsb);
    }
  }
  if (tiers_prune && rolling && tiers_actors.size() < kMaxCensus) { // The first whole walk in play after a load.
    tiers_prune = false;
    tiers_core.forget_absent(tiers_actors);
  }
  const auto index = [](uint32_t guid) {
    for (size_t i = 0; i < tiers_actors.size(); ++i)
      if (tiers_actors[i].guid == guid)
        return i;
    return tiers_actors.size();
  };
  const auto stats_of = [&](uint32_t guid) {
    const size_t i = index(guid);
    return i < tiers_fsbs.size() ? tiers_stats(tiers_fsbs[i]) : fight::tiers::Stats();
  };
  static const float kZero[3] = {};
  for (const tiers::Raise &r : tiers_core.census(tiers_actors, rolling, stats_of)) {
    void *const la = reinterpret_cast<void *>(tiers_las[index(r.guid)]);
    for (const tiers::Raise::Stat &s : r.stats)
      game_function<ApplyStat>(kApplyStat)(la, s.id, 0, s.delta, 0, nullptr, 0, 0, 0, 0, 1);
    // SB refuses an id with no EffectTable row: its lookup 0x141a9f940 (called at 0x141ad1b2c) gives null. The
    // effect call then returns null at once.
    for (const int32_t id : r.effects)
      game_function<ApplyEffect>(kApplyEffect)(reinterpret_cast<void *>(logic), la, la, id, kZero, 0, nullptr);
  }
}
// world.raids' raid_floor() (world/raids/raid_game.inc), copied for fight.tiers: the floor row that runs on the logic
// actor la (game/types.h's effect list: +0x170, count +0x178, each effect's EffectTable ID at +0x104, as 0x141ba7560
// walks it), 0 for none or a list it cannot read.
int32_t tiers_floor_row(uint64_t la) {
  const uint64_t list = at<uint64_t>(la + fight::kEffects);
  const int32_t num = at<int32_t>(la + fight::kEffectCount);
  if (num < 0 || num > fight::kMaxEffects || (num && !game::plausible(list)))
    return 0;
  int32_t row = 0;
  for (int32_t i = 0; i < num; ++i) {
    const uint64_t effect = at<uint64_t>(list + 8 * size_t(i));
    if (!game::plausible(effect))
      return 0;
    const int32_t id = at<int32_t>(effect + fight::kEffectId);
    row = fight::tiers::floor_row(id) ? id : row;
  }
  return row;
}
// Each turn while not held: the floor row of each kept boss whose MaxHP its raise moved goes on again once after the
// raise and at each change of its MaxHP (fight/tiers/tiers.h's floors()), with the boss as its own caster as the raise
// casts its rows. ApplyEffect starts it at once (6th argument 0).
void tiers_floors(uint64_t logic) {
  static const float kZero[3] = {};
  const auto find = [&](uint32_t guid, uint64_t &la, uint64_t &fsb) {
    la = reinterpret_cast<uintptr_t>(
        game_function<FindActor>(kFindActor)(reinterpret_cast<void *>(logic), int32_t(guid)));
    fight::tiers::Actor a;
    return la && tiers_read(la, guid, a, fsb) && fight::tiers::alive(a.life) && !a.pending;
  };
  tiers_core.floors(
      [&](uint32_t guid) {
        uint64_t la = 0, fsb = 0;
        return find(guid, la, fsb) ? at<float>(fsb + fight::kStatBase + 4 * size_t(fight::tiers::kStatMaxHp)) // +0x120
                                   : std::numeric_limits<float>::quiet_NaN();
      },
      [&](uint32_t guid) {
        uint64_t la = 0, fsb = 0;
        if (!find(guid, la, fsb))
          return;
        if (const int32_t row = tiers_floor_row(la))
          game_function<ApplyEffect>(kApplyEffect)(reinterpret_cast<void *>(logic), reinterpret_cast<void *>(la),
                                                   reinterpret_cast<void *>(la), row, kZero, 0, nullptr);
      });
}
// The kill watch: each kept actor found again by SB's lookup.
void tiers_eve_place(uint64_t logic, fight::tiers::View &v);
// v: this turn's view with our EVE's place (tiers_eve_place): a kill within 50 m of her pays.
void tiers_watch(uint64_t logic, const fight::tiers::View &v) {
  tiers_core.watch(tiers_eve.load(), v.eve_ok, v.eve_at, [&](uint32_t guid) {
    fight::tiers::Seen s;
    const uint64_t la = reinterpret_cast<uintptr_t>(
        game_function<FindActor>(kFindActor)(reinterpret_cast<void *>(logic), int32_t(guid)));
    fight::tiers::Actor a;
    uint64_t fsb = 0;
    if (la && tiers_read(la, guid, a, fsb)) {
      s.present = true, s.life = a.life, s.last_player = at<uint32_t>(la + fight::kLastPlayer);
      // FSBActor +0x4cc: its location, which FUN_14227d070 (from 0x141a52120) passes on as the game actor's place.
      for (int k = 0; k < 3; ++k)
        s.at[k] = at<float>(fsb + fight::kLocation + 4 * size_t(k));
      s.placed = true;
    }
    return s;
  });
}
// Our EVE's place and facing for the status line's tw= (the way to each kept actor): FSBActor +0x4cc and +0x4e4.
void tiers_eve_place(uint64_t logic, fight::tiers::View &v) {
  const uint32_t eve = tiers_eve.load();
  const uint64_t la = eve ? reinterpret_cast<uintptr_t>(
                                game_function<FindActor>(kFindActor)(reinterpret_cast<void *>(logic), int32_t(eve)))
                          : 0;
  fight::tiers::Actor a;
  uint64_t fsb = 0;
  if (!la || !tiers_read(la, eve, a, fsb))
    return;
  for (int k = 0; k < 3; ++k) {
    v.eve_at[k] = at<float>(fsb + fight::kLocation + 4 * size_t(k));
    v.eve_rot[k] = at<float>(fsb + fight::kFsbRotation + 4 * size_t(k));
  }
  v.eve_ok = true;
}
// One run of the job on SB's logic thread.
__declspec(noinline) void tiers_simulate_body(fight::Job &job) {
  const uint64_t block = base + (game::kGlobalsBlock - game::kImageBase);
  const uint64_t net = at<uint64_t>(block + fight::kNetAt), logic = at<uint64_t>(block + fight::kLogicAt);
  if (tiers_beat.stale(job)) // First, as fight's Engine::simulate: a stale job never latches the run.
    return;
  if (!game::plausible(logic))
    return tiers_beat.latch("nologic");
  const uint32_t turn = at<uint32_t>(logic + fight::kTurn);
  if (!tiers_beat.fresh(job, turn))
    return;
  // Off, sbo off or latched: no push, so the job ends. A net mode other than 0: no call; the arm comes back at 0.
  if (!tiers_on || blocked || tiers_beat.latched() || !game::plausible(net) ||
      at<int32_t>(net + fight::kNetMode) != 0)
    return;
  const uint64_t now = clock_us() / 1000;
  tiers_beat.worked(job, turn, now);
  if (tiers_m.try_lock()) {
    if (tiers_want.seq != tiers_seq) {
      tiers_seq = tiers_want.seq;
      tiers_core.run(tiers_want.group);
      if (std::exchange(tiers_want.forced, false))
        tiers_core.force(tiers_want.force);
    }
    tiers_m.unlock();
  }
  if (const uint32_t e = tiers_epoch; e != tiers_epoch_seen) { // A map load since the last turn.
    tiers_epoch_seen = e;
    tiers_prune = true; // Not a clear: an actor that stays through the load keeps its raise, once per actor life.
    tiers_census_turn = fight::kNever;
  }
  fight::tiers::View eve;
  tiers_eve_place(logic, eve);
  tiers_watch(logic, eve); // Before the census, so a death in this turn pays at the tier it had.
  if (tiers_census_turn == fight::kNever || turn < tiers_census_turn ||
      turn - tiers_census_turn >= fight::kCensusTurns) {
    tiers_census_turn = turn;
    tiers_census(logic, tiers_hold == uint8_t(fight::tiers::Hold::none));
  }
  if (tiers_hold == uint8_t(fight::tiers::Hold::none)) // After the census: a raise of this turn gets its floor now.
    tiers_floors(logic);
  fight::tiers::View v = tiers_core.view();
  v.eve_ok = eve.eve_ok;
  std::copy(eve.eve_at, eve.eve_at + 3, v.eve_at);
  std::copy(eve.eve_rot, eve.eve_rot + 3, v.eve_rot);
  if (tiers_view_m.try_lock()) {
    tiers_view = std::move(v);
    tiers_view_m.unlock();
  }
  if (!tiers_beat.latched())
    game_function<SendJob>(kSendJob)(nullptr, &job, 0); // Pushed from inside a drain: it lands on turn + 1.
}
// Slot 1, which SB's drain calls with the job on its logic thread. The first fault ends world tiers for the run.
void tiers_job_simulate(void *self) {
  __try {
    tiers_simulate_body(*static_cast<fight::Job *>(self));
  } __except (fault_filter(GetExceptionInformation(), tiers_fault_code, tiers_fault_rva, tiers_fault_address)) {
    tiers_beat.latch("fault");
    tiers_faulted = true;
  }
}
const JobVtable kTiersJobVtable = {fight::job_release, tiers_job_simulate, fight::job_nothing};

// ---- The colours: each kept actor's ASBCharacter for fight/tiers/paint.lua (status line tc=). Also the character of
// each kept actor that died, for fight/tiers/traits.lua's frenzy and split (td=, fight/tiers/tiers.h's Deaths).
// Also those whose body still lies there, whose look paint.lua keeps (tb=) ----
// The game thread finds each kept actor's character every kTiersPaintMs through SB's two read-only lookups by GUID, as
// game/pilot.h's find_character makes them: FSBActorManager::FindActor 0x141aae0d0 (glue/tick/pilot_game_shared.inc's
// kFindFsb; it logs (so allocates) only when its two maps disagree), then the registry's character map by the
// FSBActor's FGuid (+0x4a4) 0x14201d4e0 (kFindCharacter; 0 when pending kill or not an ASBCharacter). Never while a
// logic task runs: that task may grow both maps (pilot::logic_busy). Lua paints on its own game thread loop.
using TiersCharacterOf = void *(*)(void *map, const int32_t *guid); // 0x14201d4e0: (character map, int32 guid[4])
struct TiersFind {
  uint64_t fsb(uint64_t manager, uint32_t guid) {
    return reinterpret_cast<uintptr_t>(
        game_function<FindFsb>(kFindFsb)(reinterpret_cast<void *>(manager), int32_t(guid)));
  }
  uint64_t character(uint64_t map, const int32_t *guid) {
    return reinterpret_cast<uintptr_t>(
        game_function<TiersCharacterOf>(kFindCharacter)(reinterpret_cast<void *>(map), guid));
  }
};
constexpr uint64_t kTiersPaintMs = 250;
std::mutex tiers_paint_m;                    // The game thread writes, the worker reads.
std::vector<fight::tiers::Paint> tiers_paint; // Under tiers_paint_m.
uint64_t tiers_paint_next = 0;                // The game thread's.
std::vector<fight::tiers::Mark> tiers_marks;  // The game thread's copy of the view's marks.
uint32_t tiers_deaths_n = 0;                  // The game thread's copy of the view's deaths and dead.
std::array<uint32_t, fight::tiers::kRingSize> tiers_dead{};
fight::tiers::Deaths tiers_deaths;            // The game thread's.
std::vector<fight::tiers::Died> tiers_died;   // Under tiers_paint_m.
std::vector<fight::tiers::Body> tiers_bodies; // Under tiers_paint_m.
// Once per kTiersPaintMs while on and not loading: the character of each kept actor. A busy view or a logic task in
// flight: a later frame tries again.
__declspec(noinline) void tiers_paint_look() {
  const uint64_t now = clock_us() / 1000;
  if (now < tiers_paint_next)
    return;
  if (!tiers_view_m.try_lock())
    return;
  tiers_marks = tiers_view.marks;
  tiers_deaths_n = tiers_view.deaths, tiers_dead = tiers_view.dead;
  tiers_view_m.unlock();
  auto read = [](uint64_t a, void *out, size_t size) {
    std::memcpy(out, reinterpret_cast<const void *>(a), size);
    return true;
  };
  pilot::Globals s;
  if (pilot::logic_busy(read, base) || !pilot::globals(read, base, s))
    return;
  tiers_paint_next = now + kTiersPaintMs;
  std::vector<fight::tiers::Paint> found;
  found.reserve(tiers_marks.size());
  TiersFind f;
  for (const fight::tiers::Mark &m : tiers_marks) {
    uint64_t fsb = 0, root = 0;
    found.push_back({m.tier, m.boss, pilot::find_character(f, read, objects, s, m.guid, fsb, root)});
  }
  tiers_deaths.look(tiers_deaths_n, tiers_dead, tiers_marks, found);
  tiers_deaths.keep_bodies([&](uint32_t guid) {
    uint64_t fsb = 0, root = 0;
    const uint64_t character = pilot::find_character(f, read, objects, s, guid, fsb, root);
    return std::pair(character, character ? at<int32_t>(fsb + fight::kLife) : 0); // FSBActor +0x2600, as tiers_read()
  });
  std::lock_guard<std::mutex> lock(tiers_paint_m);
  tiers_paint = std::move(found);
  tiers_died = tiers_deaths.list();
  tiers_bodies = tiers_deaths.bodies();
}

// A plain read for game/types.h's photo_mode and world_paused: a fault is the latch's.
bool tiers_plain(uint64_t from, void *out, size_t n) {
  std::memcpy(out, reinterpret_cast<const void *>(from), n);
  return true;
}
// The game thread's frame: the map load (also while off, so the actors that left the map meanwhile are forgotten), then
// while on the rest of the hold, EVE's GUID and the arm.
__declspec(noinline) void tiers_frame(bool on) {
  using fight::tiers::Hold;
  const uint64_t block = base + (game::kGlobalsBlock - game::kImageBase);
  const uint64_t net = at<uint64_t>(block + fight::kNetAt), logic = at<uint64_t>(block + fight::kLogicAt),
                 world = at<uint64_t>(block + fight::kWorldAt);
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  const uintptr_t tables = at<uintptr_t>(base + (travel::kTablesAt - game::kImageBase));
  const bool made = game::plausible(client) && game::plausible(tables) && game::plausible(world) &&
                    game::plausible(logic) && game::plausible(net);
  const bool load = !made || at<int32_t>(client + travel::kFlow) != travel::kInGame ||
                    at<int32_t>(client + travel::kPhase) != travel::kPlaying;
  if (load && tiers_hold != uint8_t(Hold::load))
    ++tiers_epoch;
  if (load || !on) {
    tiers_hold = uint8_t(load ? Hold::load : Hold::none);
    std::lock_guard<std::mutex> lock(tiers_paint_m); // A load or off: no colour list.
    tiers_paint.clear();
    if (load)
      tiers_deaths.clear_bodies();
    tiers_bodies.clear();
    tiers_beat.arm(false, 0, false, 0, 0); // Forget the last arm: the next on arms at once.
    return;
  }
  const int32_t mode = at<int32_t>(net + fight::kNetMode);
  Hold h = mode != 0 ? Hold::net : Hold::none;
  if (h == Hold::none) {
    const uint64_t zone = at<uint64_t>(client + lobby::kZone); // A copy, as 0x141ce8050 passes its local.
    const uint8_t *row = game_function<const uint8_t *(*)(const uint64_t *)>(lobby::kCurrentZoneRow)(&zone);
    h = !row || row[lobby::kZoneType] != fight::tiers::kZonePublic ? Hold::zone
        : theater_was.plays || theater_faulted                ? Hold::theater
        : fight::photo_mode(base, tiers_plain)                ? Hold::photo
                                                              : Hold::none;
  }
  tiers_hold = uint8_t(h);
  tiers_eve = at<uint32_t>(client + slot::kPlayerGuid);
  const bool go = mode == 0;
  const uint32_t turn = go ? at<uint32_t>(logic + fight::kTurn) : 0;
  const uint64_t task = go ? at<uint64_t>(logic + fight::kTask) : 0;
  const bool paused = go && fight::world_paused(base, tiers_plain);
  if (fight::Job *j = tiers_beat.arm(go, turn, paused, task, clock_us() / 1000))
    game_function<SendJob>(kSendJob)(nullptr, j, 0);
  tiers_paint_look();
}
// Each frame on the pinned build before sbo off until the latch.
void tiers_tick() {
  if (!std::exchange(tiers_inited, true))
    tiers_beat.init(&kTiersJobVtable);
  __try {
    tiers_frame(tiers_on);
  } __except (fault_filter(GetExceptionInformation(), tiers_fault_code, tiers_fault_rva, tiers_fault_address)) {
    tiers_beat.latch("fault");
    tiers_faulted = true;
  }
}
} // namespace
} // namespace sbo::pose
