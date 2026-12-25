// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online.modes.sp's copy of world.raids' boss watch (world/raids/raid_game.inc) and of fight.scaling's hold and actor
// walk (fight/scaling/scaling_game.inc), for the bosses of an SP run (phase.h).
// Part of glue/tick.cpp, one translation unit with it (see there).

namespace sbo::pose {
namespace {
// ---- SP's bosses held by a row that only the story ends ----
// The game thread reads the hold each frame and arms the job by the Beat's rule. The job runs once per turn on SB's
// logic thread and pushes itself again. Each fight::kCensusTurns turns it walks the actor map for phase.h's bosses.
// Each turn it finds them again by GUID, reads them and puts at most one effect row on each. Only a live SP run arms
// it: the same characters in the story, a Boss Challenge or a raid are never touched. Both threads run under this
// part's latch: the first fault ends it for the game run and SP's own Lua fallbacks go on.
std::atomic<bool> spboss_faulted{false};
std::atomic<uint64_t> spboss_fault_code{0}, spboss_fault_rva{0}, spboss_fault_address{0};
std::atomic<spboss::Hold> spboss_hold{spboss::Hold::load}; // The game thread's last read.
std::atomic<uint32_t> spboss_epoch{0};                     // Moved at each map load the game thread sees.
std::atomic<uint32_t> spboss_bodies{0}, spboss_rows{0};    // For the status line.
std::mutex spboss_said_m;
std::vector<std::string> spboss_said; // Under spboss_said_m: the job's lines, which bosses_worker.inc logs.
spboss::Beat spboss_beat;
bool spboss_inited = false; // The game thread's: the ring's vtable set.
// The logic thread's.
spboss::Bodies spboss_list;
uint32_t spboss_epoch_seen = 0, spboss_census_turn = fight::kNever;

constexpr size_t kSpbossActive = 0x26a8; // FSBActor: active (SetActiveActor 0x141a51c60 compares and stores it)
constexpr size_t kSpbossHome = 0x624;    // Logic actor: its spawn place, 3 floats (CreateClientActor 0x141ba7f60)
constexpr int kSpbossHp = 1, kSpbossMaxHp = 2; // SetStat 0x141a68770 derives MaxHP from stats 3 and 4

// The FSBActor of a logic actor when the slot still holds guid's, else 0.
uint64_t spboss_fsb(uint64_t la, uint32_t guid) {
  if (!game::plausible(la) || at<uint64_t>(la) != base + (fight::kActorVtable - game::kImageBase) ||
      at<uint32_t>(la + fight::kGuid) != guid)
    return 0;
  const uint64_t fsb = at<uint64_t>(la + fight::kFsb);
  return game::plausible(fsb) ? fsb : 0;
}
// The walk of the logic actor map for at most spboss::kMaxBodies bosses.
void spboss_census(uint64_t logic) {
  using namespace fight; // kMaxSlots is named fight:: below: game/table.h's sbo::pose::kMaxSlots (64) would hide it.
  const uint64_t data = at<uint64_t>(logic + kMapData), heap = at<uint64_t>(logic + kMapBitsHeap);
  const int32_t num = at<int32_t>(logic + kMapNum), bits = at<int32_t>(logic + kMapNumBits);
  const int32_t slots = std::min(num, bits);
  if (num < 0 || bits < 0 || num > fight::kMaxSlots || bits > fight::kMaxSlots || (slots && !game::plausible(data)) ||
      (heap ? !game::plausible(heap) : bits > kInlineBits))
    return spboss_beat.latch("map");
  const uint64_t words = heap ? heap : logic + kMapBits;
  spboss::Body found[spboss::kMaxBodies];
  size_t n = 0;
  for (int32_t i = 0; i < slots && n < spboss::kMaxBodies; ++i) {
    if (!(at<uint32_t>(words + 4 * uint64_t(i >> 5)) >> (i & 31) & 1))
      continue;
    const uint64_t element = data + uint64_t(i) * kElement, la = at<uint64_t>(element + 8);
    const uint32_t guid = at<uint32_t>(element);
    const uint64_t fsb = spboss_fsb(la, guid);
    if (!fsb || !spboss::boss(at<int32_t>(la + kCharId)))
      continue;
    const int32_t life = at<int32_t>(fsb + kLife);
    if (life >= 3 && life <= 5) // Dead, Despawn, Destroy.
      continue;
    found[n].guid = guid, found[n].fsb = fsb, found[n].char_id = at<int32_t>(la + kCharId);
    ++n;
  }
  spboss_list.set(found, n);
  spboss_bodies = uint32_t(n);
}
// One boss's turn: its reads, all before the put, then the row phase.h asks for.
__declspec(noinline) void spboss_body(uint64_t logic, spboss::Body &b) {
  const uint64_t la = reinterpret_cast<uintptr_t>(
      game_function<FindActor>(kFindActor)(reinterpret_cast<void *>(logic), int32_t(b.guid)));
  const uint64_t fsb = spboss_fsb(la, b.guid);
  if (!fsb || fsb != b.fsb || at<int32_t>(fsb + fight::kLife) != 1 || at<uint8_t>(la + fight::kPendingDeath) ||
      !at<uint8_t>(fsb + kSpbossActive))
    return;
  const uint64_t list = at<uint64_t>(la + fight::kEffects);
  const int32_t count = at<int32_t>(la + fight::kEffectCount);
  if (count < 0 || count > fight::kMaxEffects || (count && !game::plausible(list)))
    return;
  int32_t ids[fight::kMaxEffects];
  for (int32_t i = 0; i < count; ++i) {
    const uint64_t effect = at<uint64_t>(list + 8 * size_t(i));
    if (!game::plausible(effect))
      return;
    ids[i] = at<int32_t>(effect + fight::kEffectId);
  }
  spboss::Look l;
  l.hp = at<float>(fsb + fight::kStatBase + 4 * size_t(kSpbossHp));
  l.max_hp = at<float>(fsb + fight::kStatBase + 4 * size_t(kSpbossMaxHp));
  l.floor = at<float>(fsb + fight::kMinimumHp);
  for (size_t i = 0; i < 2; ++i) {
    l.pos[i] = at<float>(fsb + fight::kLocation + 4 * i);
    l.home[i] = at<float>(la + kSpbossHome + 4 * i);
  }
  l.ids = ids, l.count = count;
  const spboss::Put p = b.next(l, clock_us() / 1000);
  if (!p.row)
    return;
  static const float kZero[3] = {};
  void *const self = reinterpret_cast<void *>(la);
  const bool put = game_function<ApplyEffect>(kApplyEffect)(reinterpret_cast<void *>(logic), self, self, p.row, kZero,
                                                            0, nullptr) != nullptr;
  if (put)
    ++spboss_rows;
  const std::string line = "sp boss " + std::to_string(b.guid) + " " + std::to_string(b.char_id) + " " + p.why +
                           ": effect " + std::to_string(p.row) + (put ? " put" : " refused");
  std::lock_guard<std::mutex> lock(spboss_said_m);
  spboss_said.push_back(line);
}
// One run of the job on SB's logic thread.
__declspec(noinline) void spboss_simulate_body(fight::Job &job) {
  const uint64_t block = base + (game::kGlobalsBlock - game::kImageBase);
  const uint64_t net = at<uint64_t>(block + fight::kNetAt), logic = at<uint64_t>(block + fight::kLogicAt);
  if (spboss_beat.stale(job))
    return;
  if (!game::plausible(logic))
    return spboss_beat.latch("nologic");
  const uint32_t turn = at<uint32_t>(logic + fight::kTurn);
  if (!spboss_beat.fresh(job, turn))
    return;
  // sbo off, a latch or a hold: no push, so the job ends. The game thread arms it again after a hold.
  if (blocked || spboss_beat.latched() || spboss_hold != spboss::Hold::none || !game::plausible(net) ||
      at<int32_t>(net + fight::kNetMode) != 0)
    return;
  spboss_beat.worked(job, turn, clock_us() / 1000);
  if (const uint32_t e = spboss_epoch; e != spboss_epoch_seen) {
    spboss_epoch_seen = e;
    spboss_list = {}; // Another map may use the GUIDs again.
    spboss_census_turn = fight::kNever;
  }
  if (spboss_census_turn == fight::kNever || turn < spboss_census_turn ||
      turn - spboss_census_turn >= fight::kCensusTurns) {
    spboss_census_turn = turn;
    spboss_census(logic);
  }
  for (size_t i = 0; i < spboss_list.count; ++i)
    spboss_body(logic, spboss_list.list[i]);
  if (!spboss_beat.latched())
    game_function<SendJob>(kSendJob)(nullptr, &job, 0); // Pushed from inside a drain: it lands on turn + 1.
}
// Slot 1, which SB's drain calls with the job on its logic thread.
void spboss_job_simulate(void *self) {
  __try {
    spboss_simulate_body(*static_cast<fight::Job *>(self));
  } __except (fault_filter(GetExceptionInformation(), spboss_fault_code, spboss_fault_rva, spboss_fault_address)) {
    spboss_beat.latch("fault");
    spboss_faulted = true;
  }
}
const JobVtable kSpbossJobVtable = {fight::job_release, spboss_job_simulate, fight::job_nothing};

// A plain read for game/types.h's photo_mode and world_paused: a fault is the latch's.
bool spboss_plain(uint64_t from, void *out, size_t n) {
  std::memcpy(out, reinterpret_cast<const void *>(from), n);
  return true;
}
// The game thread's frame: the hold, then the arm.
__declspec(noinline) void spboss_frame() {
  using spboss::Hold;
  const uint64_t block = base + (game::kGlobalsBlock - game::kImageBase);
  const uint64_t net = at<uint64_t>(block + fight::kNetAt), logic = at<uint64_t>(block + fight::kLogicAt),
                 world = at<uint64_t>(block + fight::kWorldAt);
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  const uintptr_t tables = at<uintptr_t>(base + (travel::kTablesAt - game::kImageBase));
  const bool made = game::plausible(client) && game::plausible(tables) && game::plausible(world) &&
                    game::plausible(logic) && game::plausible(net);
  const bool load = !made || at<int32_t>(client + travel::kFlow) != travel::kInGame ||
                    at<int32_t>(client + travel::kPhase) != travel::kPlaying;
  if (load && spboss_hold != Hold::load)
    ++spboss_epoch;
  const Hold h = load ? Hold::load
                      : spboss::hold(sprun_faulted, sprun_trip == sprun::Trip::arrived,
                                     at<uint8_t>(client + lobby::kBc), // +0x3688, the run byte (0x141ce4298)
                                     at<int32_t>(net + fight::kNetMode), theater_was.plays || theater_faulted,
                                     fight::photo_mode(base, spboss_plain));
  spboss_hold = h;
  if (h != Hold::none) {
    spboss_bodies = 0;
    spboss_beat.arm(false, 0, false, 0, 0); // Forget the last arm: the next one comes at once.
    return;
  }
  if (fight::Job *j = spboss_beat.arm(true, at<uint32_t>(logic + fight::kTurn), fight::world_paused(base, spboss_plain),
                                      at<uint64_t>(logic + fight::kTask), clock_us() / 1000))
    game_function<SendJob>(kSendJob)(nullptr, j, 0);
}
// Each frame on the pinned build before sbo off until the latch.
void spboss_tick() {
  if (!std::exchange(spboss_inited, true))
    spboss_beat.init(&kSpbossJobVtable);
  __try {
    spboss_frame();
  } __except (fault_filter(GetExceptionInformation(), spboss_fault_code, spboss_fault_rva, spboss_fault_address)) {
    spboss_beat.latch("fault");
    spboss_faulted = true;
  }
}
} // namespace
} // namespace sbo::pose
