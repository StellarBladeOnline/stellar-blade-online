// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight/tiers/tiers_game.inc: its group, hold,
// map-load count and latch.
// World tiers' enemy remixes, the game half (fight/tiers/remix/remix.h). SpawnRequest::Execute's call to NewActor
// (0x141c11e66) is turned to the int3 pad 0x141c11821, which jumps to remix_new_actor. That function has NewActor's
// signature: it decides the character ID inside its fault guard, then calls NewActor 0x141ad24d0 outside it with every
// other argument as Execute passed it. It runs on the thread that runs Execute; it waits on no lock.
// The game thread, each frame on the pinned build (also after sbo off, to take the patch out):
// - fixes the remix's seed and difficulty tier once each map load (tiers_epoch) is over and the group is on, and at a
//   new seed (a guest taking the host's group). A tier change in the middle of a map waits for the next load, so a
//   respawn gets the same body on both games of a Coop session.
// - writes the pad, then swaps the call in one 16-byte compare-and-swap, while world tiers are on, the group's remix
//   switch is on, the map's tier is Dusk or higher, before sbo off and before a fault. Otherwise it swaps the call back
//   (the pad stays: no thread runs it then). Bytes other than the expected ones refuse the patch for the run.
// - publishes one word for the hook: the seed, the tier and live (patched, and no hold by the net mode, a cutscene or
//   photo mode). A map load and another zone do not hold: the hook reads the spawn row's own zone.
// - from each map load until the map's tier is fixed (the tiers group comes back about 5.5 s after the save loads,
//   after most of the map's spawns), patches the call too while the tiers module talks and the remix switch is on.
//   The word then says record: the hook keeps SB's enemy and records each spawn that passes the gates that need no
//   seed and no tier. The first fix after the load draws them (remix.h's wants_of) and asks for their bodies.
// - loads each remix body's blueprint class the hook asked for (RequestAsyncLoad, as world/raids' warm does) and marks
//   it ready once found in memory. The hook makes a remix only of a ready body. Before that it keeps SB's enemy: a body
//   whose class is not in memory would load in one frame when EVE comes near. At a map load the classes the last map
//   did not ask for are let go.
// Both halves run under this part's latch: the first fault ends remixes for the run.

namespace sbo::pose {
namespace {
namespace rx = fight::tiers::remix;
// fight.tiers' copy of world/raids/raid_game.inc's RaidNewActor type: NewActor 0x141ad24d0 takes the logic singleton,
// the charId, where, the rotation, player (0) and player ID, the EventSpawnId and SpawnIndex (a byte), the row's +0x14
// field, 0, 1, the request's +0x38, 0, the request's +0x34 byte and 0 from Execute (0x141c11e2e to 0x141c11e66).
using RemixNewActor = void *(*)(void *logic, int32_t chr, const float *at, const float *rot, uint8_t player,
                                uint32_t player_id, uint32_t id, uint8_t index, uint64_t row_field, uint8_t, uint8_t,
                                const void *extra, uint8_t, uint8_t flag, uint64_t);
// 0x1422925c0: (unused, a spawn point's FName by value, its formation index, out place, out rotation): 1 when found.
using RemixSpawnPlace = uint8_t (*)(uint64_t unused, uint64_t name, uint32_t index, float *at, float *rot);
using RemixZoneRow = const uint8_t *(*)(const uint64_t *zone); // game/sbo.h's kCurrentZoneRow 0x141d01910

// The hook's word: remix.h's word_of.
std::atomic<uint64_t> remix_word{0};
std::atomic<uint32_t> remix_want{0}, remix_ready{0}; // Bit i: kGuests[i] asked by the hook since the load; in memory.
std::atomic<uint32_t> remix_swaps{0}, remix_cold{0}; // Since the map load: remixes made; kept for a body not loaded.
std::atomic<uint32_t> remix_gates[rx::kGateCount] = {}; // Since the map load: remix.h's Gate counts.
std::atomic<bool> remix_faulted{false}, remix_refused{false};
// For the status line: the state (RemixState), the map's tier, the bodies asked and ready. The game thread writes it.
enum class RemixState : uint8_t { off, dawn, held, on, faulted, refused };
std::atomic<uint32_t> remix_view{0};
std::atomic<uint64_t> remix_fault_code{0}, remix_fault_rva{0}, remix_fault_address{0};
// The game thread's.
bool remix_patched = false, remix_patch_faulted = false, remix_switch = true, remix_group_on = false;
uint32_t remix_epoch_seen = 0, remix_seed = 0, remix_group_seed = 0;
uint8_t remix_tier = 0, remix_group_tier = 0;
bool remix_fixed = false;
rx::CampRest remix_camp; // The game thread's: a camp rest under way (remix.h).
uint32_t remix_asked = 0, remix_failed = 0; // Bits: a load asked (or held), a load that found nothing.
uintptr_t remix_handle[rx::kGuestCount][2] = {};
uint64_t remix_since[rx::kGuestCount] = {}, remix_next = 0;
constexpr uint64_t kRemixPollMs = 250;
// The remixes made, for the log: the hook adds under try_lock only, the game thread takes them.
struct RemixMade {
  uint32_t spawn, from;
  uint8_t index, guest;
};
std::mutex remix_made_m;
RemixMade remix_made[16];
uint32_t remix_made_n = 0, remix_made_lost = 0; // Under remix_made_m.
// The spawns recorded before the map's tier was fixed: the hook adds under try_lock only, the game thread draws them.
std::mutex remix_ring_m;
rx::Seen remix_ring[rx::kRing];
uint32_t remix_ring_n = 0; // Under remix_ring_m.
// The game thread's: when it saw the load, and whether the line of the first live frame after it was said.
uint64_t remix_load_ms = 0, remix_last_ms = 0;
bool remix_live_said = true;
uint32_t remix_made_seen = 0; // The game thread's: the guests made since the load, for the frame gap at a first make.
std::mutex remix_said_m;
std::vector<std::string> remix_said; // Under remix_said_m: the game thread's lines, which tiers_pass logs.

void remix_say(std::string line) {
  std::lock_guard<std::mutex> lock(remix_said_m);
  if (remix_said.size() < 64)
    remix_said.push_back(std::move(line));
}

// ---- The hook ----
// The gates that need no seed and no tier, for the spawn at place of spawn row id: remix.h's Gate that drops it, or
// kGateCount when it passes.
rx::Gate remix_gate(const float *place, uint32_t id) {
  const uint64_t holder = at<uint64_t>(base + (fight::kTables - game::kImageBase));
  const uint64_t tables = game::plausible(holder) ? at<uint64_t>(holder + fight::kTablesAt) : 0;
  if (!game::plausible(tables))
    return rx::kGateRow;
  const auto row_by_id = [&](uint32_t spawn) {
    return reinterpret_cast<uintptr_t>(game_function<SpawnRow>(kSpawnRow)(reinterpret_cast<void *>(tables), 0, spawn));
  };
  const uintptr_t row = row_by_id(id);
  if (!game::plausible(row))
    return rx::kGateRow;
  uint8_t block[rx::kRowRead];
  std::memcpy(block, reinterpret_cast<const void *>(row), sizeof block);
  const uint32_t none = at<uint32_t>(base + (world::kNoneName - game::kImageBase));
  if (!rx::row_ok(block, none))
    return rx::kGateRow;
  // The row's own zone: Public only (ZoneTable +0x25), by the lookup Execute makes itself at 0x141c11f39.
  const uint64_t zone = game::get<uint64_t>(block, rx::kZone);
  const uint8_t *zone_row = game_function<RemixZoneRow>(lobby::kCurrentZoneRow)(&zone);
  if (!zone_row || zone_row[lobby::kZoneType] != fight::tiers::kZonePublic)
    return rx::kGateZone;
  // Design 2.4: no remix near a story boss's spawn point. The registry is only read: SB makes it when it is not there
  // (0x141a98bc0), so without it nothing is asked and no boss holds the spawn back.
  const bool registry = game::plausible(at<uintptr_t>(base + (travel::kRegistryAt - game::kImageBase)));
  rx::Boss bosses[sizeof rx::kBossRows / sizeof rx::kBossRows[0]];
  size_t n = 0;
  for (const uint32_t b : rx::kBossRows) {
    const uintptr_t boss = row_by_id(b);
    if (!game::plausible(boss))
      continue;
    rx::Boss &x = bosses[n++];
    float rot[4] = {};
    x.found = registry && game_function<RemixSpawnPlace>(rx::kSpawnPlace)(0, at<uint64_t>(boss + rx::kSpawnPoint), 0,
                                                                            x.at, rot) == 1;
  }
  return rx::near_boss(place, bosses, n) ? rx::kGateBoss : rx::kGateCount;
}
// The spawn's remix: the character NewActor gets. chr when no rule lets one through.
__declspec(noinline) int32_t remix_decide(uint64_t word, int32_t chr, const float *place, uint32_t id, uint8_t index) {
  ++remix_gates[rx::kGateCalls];
  const int g = rx::choose(uint32_t(word), uint8_t(word >> 32), uint32_t(chr), id, index);
  if (g < 0)
    return chr;
  ++remix_gates[rx::kGateDrawn];
  if (const rx::Gate drop = remix_gate(place, id); drop != rx::kGateCount)
    return ++remix_gates[drop], chr;
  const uint32_t bit = 1u << g;
  // Every slot body of the original's area and rank loads now, so the next spawns of that area find them in memory.
  const rx::Body *o = rx::original(uint32_t(chr));
  remix_want.fetch_or(bit | rx::area_wants(uint32_t(word), uint8_t(word >> 32), o->area, o->rank));
  if (!(remix_ready.load() & bit)) {
    ++remix_cold;
    return chr;
  }
  ++remix_swaps;
  if (remix_made_m.try_lock()) {
    if (remix_made_n < std::size(remix_made))
      remix_made[remix_made_n++] = {id, uint32_t(chr), index, uint8_t(g)};
    else
      ++remix_made_lost;
    remix_made_m.unlock();
  }
  return int32_t(rx::kGuests[size_t(g)].body.id);
}
// Before the map's tier is fixed: the spawn recorded when it passes the gates that need no seed and no tier.
__declspec(noinline) void remix_record(int32_t chr, const float *place, uint32_t id, uint8_t index) {
  if (!rx::may_remix(uint32_t(chr), id) || remix_gate(place, id) != rx::kGateCount)
    return;
  ++remix_gates[rx::kGatePre];
  if (remix_ring_m.try_lock()) {
    if (remix_ring_n < rx::kRing)
      remix_ring[remix_ring_n++] = {uint32_t(chr), id, index};
    remix_ring_m.unlock();
  }
}
int32_t remix_pick(int32_t chr, const float *place, uint32_t id, uint8_t index) {
  const uint64_t word = remix_word.load();
  const bool live = word >> rx::kLiveBit & 1, record = word >> rx::kRecordBit & 1;
  if (!(live || record) || remix_faulted || !place)
    return chr;
  __try {
    if (!live)
      return remix_record(chr, place, id, index), chr;
    return remix_decide(word, chr, place, id, index);
  } __except (fault_filter(GetExceptionInformation(), remix_fault_code, remix_fault_rva, remix_fault_address)) {
    remix_faulted = true;
    return chr;
  }
}
// The pad jumps here from Execute's call: NewActor's own arguments, one of them changed.
void *remix_new_actor(void *logic, int32_t chr, const float *place, const float *rot, uint8_t player,
                      uint32_t player_id, uint32_t id, uint8_t index, uint64_t row_field, uint8_t a9, uint8_t a10,
                      const void *extra, uint8_t a12, uint8_t flag, uint64_t a14) {
  const int32_t made = remix_pick(chr, place, id, index);
  return game_function<RemixNewActor>(kNewActor)(logic, made, place, rot, player, player_id, id, index, row_field, a9,
                                                 a10, extra, a12, flag, a14);
}

// ---- The patch ----
bool remix_protect(void *at, size_t n, DWORD &old) { return VirtualProtect(at, n, PAGE_EXECUTE_READWRITE, &old) != 0; }
// clang-cl turns the 128-bit compare-and-swap into a library call unless the function may use CMPXCHG16B, which every
// CPU 64-bit Windows 8.1 and later runs on has.
#if defined(__clang__)
#define SBO_REMIX_CX16 __attribute__((target("cx16")))
#else
#define SBO_REMIX_CX16
#endif
// The pad, then the call (on true); the call alone (false). False when a byte is not as expected or a page would not
// become writable: the patch is then refused for the run.
SBO_REMIX_CX16 bool remix_write(bool on) {
  auto *pad = reinterpret_cast<uint8_t *>(base + (rx::kPad - game::kImageBase));
  auto *block = reinterpret_cast<uint8_t *>(base + (rx::kBlock - game::kImageBase));
  uint8_t mine[rx::kFarJump], from[16], to[16];
  rx::jump(mine, reinterpret_cast<uintptr_t>(&remix_new_actor));
  rx::block_of(from, !on), rx::block_of(to, on);
  if (std::memcmp(block, from, 16) != 0)
    return false;
  DWORD old = 0;
  if (on) {
    if (std::memcmp(pad - sizeof rx::kBeforePad, rx::kBeforePad, sizeof rx::kBeforePad) != 0 ||
        !rx::pad_ready(pad, mine) || !remix_protect(pad, rx::kFarJump, old))
      return false;
    std::memcpy(pad, mine, rx::kFarJump);
    VirtualProtect(pad, rx::kFarJump, old, &old);
    FlushInstructionCache(GetCurrentProcess(), pad, rx::kFarJump);
  }
  if (!remix_protect(block, 16, old))
    return false;
  int64_t want[2], compare[2];
  std::memcpy(want, to, 16), std::memcpy(compare, from, 16);
  const bool swapped = InterlockedCompareExchange128(reinterpret_cast<volatile LONG64 *>(block), want[1], want[0],
                                                     reinterpret_cast<LONG64 *>(compare)) != 0;
  VirtualProtect(block, 16, old, &old);
  FlushInstructionCache(GetCurrentProcess(), block, 16);
  return swapped;
}
// 1 written, 0 refused, -1 a fault.
int remix_try_write(bool on) {
  __try {
    return remix_write(on) ? 1 : 0;
  } __except (fault_filter(GetExceptionInformation(), remix_fault_code, remix_fault_rva, remix_fault_address)) {
    return -1;
  }
}
void remix_patch(bool want) {
  if (remix_patch_faulted)
    return;
  const rx::Patch p = rx::patch(want, blocked, remix_faulted, remix_refused, remix_patched);
  if (p == rx::Patch::keep)
    return;
  const int r = remix_try_write(p == rx::Patch::write);
  if (r == 1)
    return void(remix_patched = p == rx::Patch::write);
  if (r < 0)
    remix_patch_faulted = remix_faulted = true;
  else
    remix_refused = true;
  remix_say(p == rx::Patch::write ? "tiers remix: Execute's call is not as expected, no remix until the game restarts"
                                  : "tiers remix: the call could not be put back, remixes stay off");
}

// ---- The warm: fight.tiers' copy of world/raids/raid_game.inc's raid_warm_release and raid_warm_request, one
// request per body ----
using RemixControllerCall = void (*)(uintptr_t controller);
using RemixControllerDelete = void (*)(uintptr_t controller, uint32_t flags);
void remix_release(size_t i) {
  const uintptr_t ctrl = remix_handle[i][1];
  remix_handle[i][0] = remix_handle[i][1] = 0;
  if (!ctrl)
    return;
  const uintptr_t vtable = at<uintptr_t>(ctrl);
  if (_InterlockedDecrement(reinterpret_cast<volatile long *>(ctrl + bike::kStrong)) != 0)
    return;
  reinterpret_cast<RemixControllerCall>(at<uintptr_t>(vtable))(ctrl);
  if (_InterlockedDecrement(reinterpret_cast<volatile long *>(ctrl + bike::kWeak)) == 0)
    reinterpret_cast<RemixControllerDelete>(at<uintptr_t>(vtable + 8))(ctrl, 1);
}
bool remix_request(size_t i) {
  const uintptr_t engine = at<uintptr_t>(base + (bike::kEngineAt - game::kImageBase));
  const uintptr_t manager = game::plausible(engine) ? at<uintptr_t>(engine + bike::kAssetManager) : 0;
  const uintptr_t gmalloc = at<uintptr_t>(base + (kGMalloc - game::kImageBase));
  if (!game::plausible(manager) || !game::plausible(gmalloc))
    return false;
  auto *paths = static_cast<SoftPath *>(reinterpret_cast<Malloc>(at<uintptr_t>(at<uintptr_t>(gmalloc) + kMallocSlot))(
      reinterpret_cast<void *>(gmalloc), sizeof(SoftPath), 0));
  if (!paths)
    return false;
  paths[0] = SoftPath{bike_name(rx::kGuests[i].path, 1), {}};
  PathsArg array{paths, 1, 1};
  uint64_t delegate[2] = {};
  FStringArg debug_name{};
  game_function<RequestAsyncLoad>(bike::kRequestAsyncLoad)(manager + bike::kStreamable, remix_handle[i], &array,
                                                           delegate, bike::kPriority, 0, 0, &debug_name);
  return remix_handle[i][0] && remix_handle[i][1];
}
// One body out of memory: no spawn takes it from now on.
void remix_drop(size_t i) {
  const uint32_t bit = 1u << i;
  remix_ready.fetch_and(~bit);
  remix_release(i);
  remix_asked &= ~bit;
}
// At a map load: the bodies the last map did not ask for and the failed ones are let go (the failed are asked again).
void remix_let_go() {
  const uint32_t go = rx::let_go_of(remix_asked, remix_want.exchange(0), remix_failed);
  for (size_t i = 0; i < rx::kGuestCount; ++i)
    if (go >> i & 1)
      remix_drop(i);
  remix_failed = 0;
}
// One new request a frame; the loads under way read every kRemixPollMs. Not while a map loads. At the map tier's body
// cap (remix.h's room) a body the map does not want is let go first; with none, nothing new is asked.
void remix_warm(uint64_t now) {
  uint32_t want = remix_want.load() & ~remix_asked & ~remix_failed;
  if (want) {
    // A failed body holds no memory: it takes no place under the cap.
    const int r = rx::room(remix_asked & ~remix_failed, remix_want.load(), remix_tier);
    if (r != rx::kMayAsk) {
      if (r >= 0) {
        remix_say(std::string("tiers remix: ") + rx::kGuests[size_t(r)].body.name + " let go for a body of this map");
        remix_drop(size_t(r));
      }
      want = 0;
    }
  }
  for (size_t i = 0; want && i < rx::kGuestCount; ++i)
    if (want >> i & 1) {
      remix_asked |= 1u << i;
      if (!remix_request(i)) {
        remix_release(i);
        remix_failed |= 1u << i;
        remix_say(std::string("tiers remix: no load for ") + rx::kGuests[i].body.name);
      }
      remix_since[i] = now;
      break;
    }
  if (now < remix_next)
    return;
  remix_next = now + kRemixPollMs;
  for (size_t i = 0; i < rx::kGuestCount; ++i) {
    const uint32_t bit = 1u << i;
    if (!(remix_asked & bit) || (remix_ready.load() & bit) || (remix_failed & bit) || !remix_handle[i][0])
      continue;
    const bool canceled = at<uint8_t>(remix_handle[i][0] + bike::kCanceled);
    if (!canceled && !at<uint8_t>(remix_handle[i][0] + bike::kLoaded))
      continue;
    const bool in = !canceled && bike_find(rx::kGuests[i].path) != 0;
    if (in)
      remix_ready.fetch_or(bit);
    else
      remix_failed |= bit;
    char line[200];
    std::snprintf(line, sizeof line, "tiers remix: %s %s after %llu ms", rx::kGuests[i].body.name,
                  in ? "in memory" : "not found", static_cast<unsigned long long>(now - remix_since[i]));
    remix_say(line);
  }
}

// ---- The frame ----
// The logic actors in the actor map now, read as tiers_census walks it (game/types.h's logic +0x170 to +0x198), for
// the line of the first live frame after a load. -1 when the map is not readable; a fault here ends nothing.
int32_t remix_present() {
  __try {
    const uint64_t logic = at<uint64_t>(base + (game::kGlobalsBlock - game::kImageBase) + fight::kLogicAt);
    if (!game::plausible(logic))
      return -1;
    const uint64_t heap = at<uint64_t>(logic + fight::kMapBitsHeap);
    const int32_t num = at<int32_t>(logic + fight::kMapNum), bits = at<int32_t>(logic + fight::kMapNumBits);
    if (num < 0 || bits < 0 || num > fight::kMaxSlots || bits > fight::kMaxSlots ||
        (heap ? !game::plausible(heap) : bits > fight::kInlineBits))
      return -1;
    const uint64_t words = heap ? heap : logic + fight::kMapBits;
    return int32_t(rx::present(reinterpret_cast<const uint32_t *>(words), std::min(num, bits)));
  } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
    return -1;
  }
}
__declspec(noinline) void remix_frame(uint64_t now) {
  using fight::tiers::Hold;
  if (tiers_m.try_lock()) { // The worker holds it only to copy a line.
    remix_group_on = tiers_on, remix_switch = tiers_want.group.remix;
    remix_group_seed = tiers_want.group.seed, remix_group_tier = tiers_want.group.base;
    tiers_m.unlock();
  }
  const uint32_t epoch = tiers_epoch.load();
  const bool load = epoch != remix_epoch_seen;
  if (load) {
    remix_epoch_seen = epoch;
    remix_let_go();
    remix_swaps = 0, remix_cold = 0;
    for (auto &g : remix_gates)
      g = 0;
    std::lock_guard<std::mutex> lock(remix_ring_m);
    remix_ring_n = 0;
    remix_load_ms = now, remix_live_said = false, remix_made_seen = 0;
  }
  const uint64_t gap = remix_last_ms ? now - remix_last_ms : 0;
  remix_last_ms = now;
  const Hold h = Hold(tiers_hold.load());
  const bool was_fixed = remix_fixed && !load;
  if (load || !remix_fixed || remix_group_seed != remix_seed) {
    const bool changed = remix_group_seed != remix_seed || remix_group_tier != remix_tier;
    // Fixed once the load is over and the group is back: Lua sends tiers off while the map loads.
    remix_seed = remix_group_seed, remix_tier = remix_group_tier, remix_fixed = remix_group_on && h != Hold::load;
    if (changed && remix_group_on) {
      char line[120];
      std::snprintf(line, sizeof line, "tiers remix: tier %u, seed %u until the next map load", remix_tier,
                    remix_seed);
      remix_say(line);
    }
  }
  const bool sound = !tiers_faulted && !tiers_beat.latched();
  const bool live_want = remix_group_on && remix_switch && remix_tier >= rx::kFromTier && sound;
  const bool want = sound && rx::wanted(tiers_heard, remix_switch, remix_group_on, remix_fixed, remix_tier);
  // The camp rest (remix.h's CampRest): world global travel::kWorldAt (0x1470373d0), its +0x1a0 camp-request flag and
  // its +0x1c4 request type (travel::kRespawn).
  const bool theater = theater_was.plays || theater_faulted;
  const uintptr_t world = at<uintptr_t>(base + (travel::kWorldAt - game::kImageBase));
  if (game::plausible(world))
    remix_camp.step(at<uint8_t>(world + rx::kCampFlag), at<int32_t>(world + travel::kRespawn), theater);
  else
    remix_camp.on = false;
  // tiers_frame reads photo mode only in a Public zone, and not under a theater; here also in another zone and in a
  // camp rest's theater (never during a load or net mode).
  const bool photo =
      (h == Hold::zone || (h == Hold::theater && remix_camp.on)) && fight::photo_mode(base, tiers_plain);
  const bool free = !blocked && !remix_faulted && !rx::held(h, theater, photo, remix_camp.on);
  const bool live = live_want && remix_patched && free;
  if (!live) // Off before the call goes back.
    remix_word = 0;
  remix_patch(want);
  const bool record = !live && want && !remix_group_on && remix_patched && free;
  if ((live || record) && remix_patched)
    remix_word = rx::word_of(live, record, remix_seed, remix_tier);
  if (!was_fixed && remix_fixed) { // The first fix after the load: the spawns recorded before it ask for their bodies.
    uint32_t n = 0, asked = 0;
    {
      std::lock_guard<std::mutex> lock(remix_ring_m);
      n = remix_ring_n;
      if (remix_group_on && remix_switch)
        asked = rx::wants_of(remix_seed, remix_tier, remix_ring, n);
      remix_ring_n = 0;
    }
    remix_want.fetch_or(asked);
    if (n)
      remix_say("tiers remix: " + std::to_string(n) + " spawns recorded before the tier, " +
                std::to_string(rx::bits(asked)) + " bodies asked for them");
  }
  if (live && !std::exchange(remix_live_said, true)) {
    char line[160];
    std::snprintf(line, sizeof line, "tiers remix: live %llu ms after the load, %d logic actors already in the map",
                  static_cast<unsigned long long>(now - remix_load_ms), remix_present());
    remix_say(line);
  }
  if (!blocked && h != Hold::load)
    remix_warm(now);
  RemixMade made[std::size(remix_made)];
  uint32_t n = 0, lost = 0;
  {
    std::lock_guard<std::mutex> lock(remix_made_m);
    n = remix_made_n, lost = std::exchange(remix_made_lost, 0);
    std::copy(remix_made, remix_made + n, made);
    remix_made_n = 0;
  }
  for (uint32_t i = 0; i < n; ++i) {
    const rx::Body *o = rx::original(made[i].from);
    char line[200];
    std::snprintf(line, sizeof line, "tiers remix: spawn %u.%u: %s made as %s", made[i].spawn, made[i].index,
                  o ? o->name : "?", rx::kGuests[made[i].guest].body.name);
    remix_say(line);
    if (!(std::exchange(remix_made_seen, remix_made_seen | 1u << made[i].guest) >> made[i].guest & 1) &&
        gap > rx::kGapMs) {
      std::snprintf(line, sizeof line, "tiers remix: frame of %llu ms at the first %s",
                    static_cast<unsigned long long>(gap), rx::kGuests[made[i].guest].body.name);
      remix_say(line);
    }
  }
  if (lost)
    remix_say("tiers remix: " + std::to_string(lost) + " more remixes made, not listed");
}
// Each frame on the pinned build, also after sbo off and after world tiers' latch, so the call goes back.
void remix_tick() {
  if (!remix_faulted) {
    __try {
      remix_frame(clock_us() / 1000);
    } __except (fault_filter(GetExceptionInformation(), remix_fault_code, remix_fault_rva, remix_fault_address)) {
      remix_faulted = true;
    }
  }
  if (remix_faulted) { // Off, then the call back under its own guard.
    remix_word = 0;
    remix_patch(false);
  }
  const RemixState state = remix_faulted ? RemixState::faulted
                           : remix_refused ? RemixState::refused
                           : !remix_group_on || !remix_switch || blocked || tiers_faulted || tiers_beat.latched()
                               ? RemixState::off
                           : remix_tier < rx::kFromTier ? RemixState::dawn
                           : remix_word.load() >> rx::kLiveBit & 1 ? RemixState::on
                                                         : RemixState::held;
  remix_view = uint32_t(state) | uint32_t(remix_tier) << 8 | uint32_t(rx::bits(remix_asked)) << 16 |
               uint32_t(rx::bits(remix_ready.load())) << 24;
}
// tiers_status's remix words (remix.h's status_words).
std::string remix_status_words() {
  static const char *const kWords[] = {"off", "dawn", "held", "on", "faulted", "refused"};
  const uint32_t v = remix_view.load();
  return rx::status_words(kWords[std::min<uint32_t>(v & 0xff, 5)], uint8_t(v >> 8), remix_swaps, remix_cold, v >> 24,
                          v >> 16 & 0xff) +
         [] {
           uint32_t g[rx::kGateCount];
           for (size_t i = 0; i < rx::kGateCount; ++i)
             g[i] = remix_gates[i].load();
           return rx::gate_words(g);
         }();
}
} // namespace
} // namespace sbo::pose
