// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The enemies' look for SP's strains (online/modes/sp/foes.h). Every spfoes::kReadMs while SP's host asks for the show
// events (show_game.inc's spshow_ask), on the game thread at a frame with no logic task in flight, only where this game
// runs its own world (net mode 0). Reads only. SB's two lookups by GUID give each enemy's character, as
// game/pilot.h's find_character makes them. The first fault ends it until the game restarts.

namespace sbo::pose {
namespace {
std::atomic<bool> spfoes_faulted{false};
std::atomic<uint64_t> spfoes_fault_code{0}, spfoes_fault_rva{0}, spfoes_fault_address{0};
std::mutex spfoes_m;       // Copies only: no game read under it, so a fault never leaves it held.
spfoes::Look spfoes_look;  // Under spfoes_m.
uint64_t spfoes_at = 0;    // Under spfoes_m: when it was read, 0 before the first.
uint64_t spfoes_next = 0;  // The game thread's.

// online.modes.sp's copy of fight/tiers/tiers_game.inc's TiersFind: FindActor 0x141aae0d0 of SB's actor manager, then
// the registry's character map 0x14201d4e0 by the FSBActor's FGuid.
using SpfoesCharacterOf = void *(*)(void *map, const int32_t *guid);
struct SpfoesFind {
  uint64_t fsb(uint64_t manager, uint32_t guid) {
    return reinterpret_cast<uintptr_t>(
        game_function<FindFsb>(kFindFsb)(reinterpret_cast<void *>(manager), int32_t(guid)));
  }
  uint64_t character(uint64_t map, const int32_t *guid) {
    return reinterpret_cast<uintptr_t>(
        game_function<SpfoesCharacterOf>(kFindCharacter)(reinterpret_cast<void *>(map), guid));
  }
};
// Out of line for the __try in spfoes_tick.
__declspec(noinline) void spfoes_read(uint64_t now) {
  pilot::Globals s;
  if (pilot::logic_busy(sprun_read, base) || !pilot::globals(sprun_read, base, s))
    return; // The next frame tries again.
  spfoes_next = now + spfoes::kReadMs;
  const uintptr_t net = sprun_global(pilot::kNetCacheAt), client = sprun_global(travel::kClientAt);
  if (!game::plausible(net) || at<int32_t>(net + pilot::kNetMode) != 0 || !game::plausible(client))
    return;
  spfoes::Look look;
  if (!spfoes::walk(sprun_read, base, sprun_global(pilot::kLogicSingletonAt),
                    at<uint32_t>(client + slot::kPlayerGuid), look))
    return;
  SpfoesFind find;
  auto read = [](uint64_t from, void *out, size_t n) { return sprun_read(from, out, n); };
  for (spfoes::Foe &f : look.foes) {
    uint64_t fsb = 0, root = 0;
    f.address = pilot::find_character(find, read, objects, s, f.guid, fsb, root);
  }
  look.foes.erase(std::remove_if(look.foes.begin(), look.foes.end(), [](const spfoes::Foe &f) { return !f.address; }),
                  look.foes.end());
  std::lock_guard<std::mutex> lock(spfoes_m);
  spfoes_look = std::move(look), spfoes_at = now;
}
// Each frame on the pinned build before sbo off until the latch.
void spfoes_tick() {
  const uint64_t now = GetTickCount64();
  if (now < spfoes_next || !spshow_ask.asking())
    return;
  __try {
    spfoes_read(now);
  } __except (fault_filter(GetExceptionInformation(), spfoes_fault_code, spfoes_fault_rva, spfoes_fault_address)) {
    spfoes_faulted = true;
  }
}
// sbo-status.txt's spfoes line, for the worker.
std::string spfoes_status() {
  spfoes::Look look;
  uint64_t when = 0;
  {
    std::lock_guard<std::mutex> lock(spfoes_m);
    look = spfoes_look, when = spfoes_at;
  }
  return spfoes::status_line(spfoes_faulted                                              ? spfoes::State::fault
                             : blocked                                                   ? spfoes::State::off
                             : !when || GetTickCount64() > when + spfoes::kStaleMs ? spfoes::State::idle
                                                                                         : spfoes::State::in,
                             look);
}
} // namespace
} // namespace sbo::pose
