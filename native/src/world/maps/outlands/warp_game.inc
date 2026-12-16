// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Outlands' copy of world/maps/sboxion/warp_game.inc's sboxion_enter and sboxion_tick: outlands owns it; a fix here
// does not reach SBO Xion's.
// Part of glue/tick.cpp, one translation unit with it (see there).

namespace sbo::pose {
namespace {
// ---- Outlands' warp (world/maps/outlands/outlands.h), the game thread's calls ----
// The worker hands over a request with its number; the next frame takes it with try_lock only, makes the reads of the
// guard and, when every guard passes, SB's call, all in that frame, out of line under this part's own latch. Nothing
// runs between requests. The first fault ends the requests for the run. After sbo off the tick is not called, so a
// request not taken yet is never run.
// SB's functions, each called as SB's own code calls it (addresses in game/sbo.h): the type-5 test's zone row lookup
// 0x141d01910 (&FName; it makes the row's first use itself), the world row lookup 0x141ae2f70 (tables, unused, &FName)
// and the URL warp 0x141cdfa50.
using OutlandsZoneRowOf = uint8_t *(*)(const uint64_t *zone);
using OutlandsWorldRow = uint8_t *(*)(void *tables, uint64_t unused, const void *name);
using OutlandsUrlWarp = uint8_t (*)(void *client, const void *url, uint8_t net, const uint64_t *zone,
                                    const uint64_t *point, uint8_t arg6, uint8_t arg7, uint8_t arg8);
std::atomic<bool> outlands_faulted{false};
std::atomic<uint64_t> outlands_fault_code{0}, outlands_fault_rva{0}, outlands_fault_address{0};
std::mutex outlands_m;      // The worker's request.
outlands::Ask outlands_ask; // Under outlands_m.
// The answer to the last request handled (outlands::pack) and what its step read for the log. The details are written
// before the word; the worker reads them once the word changed.
std::atomic<uint64_t> outlands_done{0};
std::atomic<uint32_t> outlands_queue{0};
std::atomic<uint64_t> outlands_last{0};
std::atomic<uint8_t> outlands_type{0}; // The asked zone row's type.
uint32_t outlands_taken = 0;           // The game thread's own: the last request taken.

uintptr_t outlands_global(uint64_t where) { return at<uintptr_t>(base + (where - game::kImageBase)); }
// SB's save manager as its save call 0x141ce8050 reaches it (game/sbo.h), or 0 when a pointer on the way is
// implausible. Read only.
uintptr_t outlands_manager() {
  const uintptr_t world = outlands_global(lobby::kWorldContext);
  const uintptr_t instance = game::plausible(world) ? at<uintptr_t>(world + lobby::kGameInstance) : 0;
  const uintptr_t manager = game::plausible(instance) ? at<uintptr_t>(instance + lobby::kSaveManager) : 0;
  return game::plausible(manager) ? manager : 0;
}
// The guard's reads, in one frame. SB's functions are called only once the client, the world, the tables and the
// names are made: their getters allocate while their global is null.
outlands::Reads outlands_reads(uintptr_t client, bool online_save) {
  outlands::Reads r;
  r.online = online_save;
  const uintptr_t world = outlands_global(travel::kWorldAt);
  r.ready = game::plausible(client) && game::plausible(world) &&
            game::plausible(outlands_global(travel::kTablesAt)) && game::plausible(outlands_global(slot::kNames));
  if (!r.ready)
    return r;
  r.slot = at<int32_t>(client + slot::kEntered);      // +0x54: the slot the game entered.
  r.flow = at<int32_t>(client + travel::kFlow);       // +0xa00: 2 in game.
  r.phase = at<int32_t>(client + travel::kPhase);     // +0xb9c: 0xe playing.
  r.warp = at<uint8_t>(client + travel::kWarp);       // +0xa20: a warp is written.
  r.camp = at<uint8_t>(client + travel::kAsked);      // +0xb60: the death screen's camp request.
  r.reload = at<uint8_t>(client + slot::kReloading);  // +0x2f9c: SB's in-game reload under way.
  r.no_save = at<int32_t>(client + lobby::kNoSave);   // +0x100: 0x141ce8050 saves only on 0.
  r.bc = at<uint8_t>(client + lobby::kBc);            // +0x3688: Boss Challenge.
  r.bc_preset = at<uint8_t>(client + lobby::kBcPreset); // +0x3695: its preset type.
  r.zone = at<uint64_t>(client + lobby::kZone);       // +0x68: the current zone's FName.
  const uint64_t zone = r.zone; // A copy, as 0x141ce8050 passes its local.
  if (const uint8_t *row = game_function<OutlandsZoneRowOf>(lobby::kCurrentZoneRow)(&zone)) {
    r.zone_type = row[lobby::kZoneType];                              // Row +0x25: ZoneType.
    std::memcpy(&r.zone_id, row + outlands::kZoneId, sizeof r.zone_id); // Row +0x10: Id.
  }
  const uintptr_t actors = at<uintptr_t>(world + travel::kActors); // World +0xc8: the actor manager.
  r.logic = game::plausible(actors) && game_function<FindFsb>(kFindFsb)(reinterpret_cast<void *>(actors),
                                                                       at<int32_t>(client + slot::kPlayerGuid));
  // A theater as theater_game.inc last read it (every 100 ms); its fault leaves nothing to trust.
  r.theater = theater_was.plays || theater_faulted;
  // SB's photo mode with any camera: the manager is read from its global, never made (its getter 0x141add5a0
  // allocates).
  const uintptr_t photo = outlands_global(fight::kPhotoMode);
  r.photo = game::plausible(photo) && at<uint8_t>(photo + fight::kPhotoActive);
  return r;
}
void outlands_publish(uint8_t zone_type) {
  const uintptr_t manager = outlands_manager();
  outlands_queue = manager ? at<uint32_t>(manager + lobby::kQueue) : 0;   // +0x50: saves queued.
  outlands_last = manager ? at<uint64_t>(manager + lobby::kLastSave) : 0; // +0x60: the time of SB's last save.
  outlands_type = zone_type;
}
// sbo outlands: the guards, then the URL warp, the arrival place and the diary byte, in this frame. Out of line, since
// clang-cl catches a fault only in a function the __try calls.
__declspec(noinline) outlands::Why outlands_enter(const outlands::Ask &ask) {
  const uintptr_t client = outlands_global(travel::kClientAt);
  const outlands::Reads r = outlands_reads(client, ask.online);
  outlands::Target t;
  const uint8_t *world_row = nullptr;
  if (r.ready) {
    const uint8_t *zone_row = game_function<OutlandsZoneRowOf>(lobby::kCurrentZoneRow)(&ask.zone);
    t.zone_found = zone_row != nullptr;
    t.zone_type = zone_row ? zone_row[lobby::kZoneType] : 0; // Row +0x25.
    if (zone_row && t.zone_type == outlands::kBossChallenge) // Its world's row, by the zone row's WorldAlias (+0x14).
      world_row = game_function<OutlandsWorldRow>(lobby::kWorldRow)(
          reinterpret_cast<void *>(outlands_global(travel::kTablesAt)), 0, zone_row + lobby::kZoneWorld);
    t.world_found = world_row != nullptr;
  }
  const outlands::Why why = outlands::enter_guard(r, t);
  outlands_publish(t.zone_type);
  if (why != outlands::Why::none)
    return why;
  // The point is None: its index as SB's own code reads it, number 0.
  const uint64_t point = at<uint32_t>(base + (outlands::kNoneName - game::kImageBase));
  // The world row's UMapPath (+0x18), no net, the zone, no point, then 1, 1, 0 as SBO Xion passes them.
  if (game_function<OutlandsUrlWarp>(lobby::kUrlWarp)(reinterpret_cast<void *>(client), world_row + lobby::kWorldUrl,
                                                      0, &ask.zone, &point, 1, 1, 0) != 1)
    return outlands::Why::game;
  // The call zeroed the block's location and rotation: ours go in now, so SB's arrival keeps them (outlands.h).
  const float place[3] = {float(ask.at[0]), float(ask.at[1]), float(ask.at[2])};
  const float turn[3] = {0.f, float(ask.at[3]), 0.f}; // Pitch, yaw, roll.
  std::memcpy(reinterpret_cast<void *>(client + outlands::kWarpLocation), place, sizeof place);
  std::memcpy(reinterpret_cast<void *>(client + outlands::kWarpRotation), turn, sizeof turn);
  // As SBO Xion does right after its warp: the first type-5 tick writes no Boss Challenge diary (+0x3689).
  *reinterpret_cast<uint8_t *>(client + lobby::kSkipDiary) = 1;
  return outlands::Why::none;
}
// Each frame on the pinned build before sbo off until the latch: a request not taken yet runs once.
void outlands_tick() {
  outlands::Ask ask;
  if (!outlands_m.try_lock())
    return;
  ask = outlands_ask;
  outlands_m.unlock();
  if (ask.asks == outlands_taken)
    return;
  outlands_taken = ask.asks;
  outlands::Answer a;
  a.asks = ask.asks, a.verb = ask.verb, a.why = outlands::Why::fault; // What a fault leaves.
  __try {
    a.why = outlands_enter(ask);
  } __except (fault_filter(GetExceptionInformation(), outlands_fault_code, outlands_fault_rva,
                           outlands_fault_address)) {
    outlands_faulted = true;
  }
  outlands_done = outlands::pack(a);
}
} // namespace
} // namespace sbo::pose
