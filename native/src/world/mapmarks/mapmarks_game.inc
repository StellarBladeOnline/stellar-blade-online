// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_game_shared.inc: its game_function and
// fault_filter.
// SB's map in SBO Xion (world/mapmarks/mapmarks.h), the game thread's side: each frame a look whether EVE is in SBO
// Xion's zone, the row and the map key's bytes given or put back when that changes, the map volume's box, and the two
// hooks of the map page.
// Own SEH latch. The hooks run SB's function outside the guard, so a fault in SB's own code is never taken for ours.

namespace sbo::pose {
namespace {
std::mutex mapmarks_m;
sbo::mapmarks::Marks mapmarks_asked;             // Under mapmarks_m: what Lua wants.
std::atomic<uint32_t> mapmarks_asks{0};          // One more at each of Lua's lines.
std::atomic<bool> mapmarks_want{false}, mapmarks_faulted{false};
std::atomic<bool> mapmarks_open{false};          // The row is SBO Xion's now: the hooks act.
std::atomic<const char *> mapmarks_refused{nullptr}; // mapmarks.h's take(), or key: the word of what was refused.
std::atomic<uint32_t> mapmarks_built{0};
std::atomic<uint64_t> mapmarks_fault_code{0}, mapmarks_fault_rva{0}, mapmarks_fault_address{0};
// The game thread's.
sbo::mapmarks::Entries mapmarks_list;
uint32_t mapmarks_taken = 0; // The ask mapmarks_list was made from.
bool mapmarks_fresh = false; // The list changed since the page last took it.
sbo::mapmarks::Held mapmarks_row;
uint64_t mapmarks_zone = 0;

struct MapmarksGame {
  bool read(uint64_t address, void *out, size_t n) { return safe_read(address, out, n); }
  void write(uint64_t address, const void *in, size_t n) { std::memcpy(reinterpret_cast<void *>(address), in, n); }
  uint64_t name(const char *text) {
    wchar_t wide[32];
    uint32_t n = 0;
    for (; text[n] && n < 31; ++n)
      wide[n] = wchar_t(text[n]);
    wide[n] = 0;
    const NameView view{wide, n, false};
    uint64_t out = 0;
    game_function<MakeName>(kMakeName)(&out, &view, 1, 0); // 1: FNAME_Add.
    return out;
  }
  uint64_t object(uint64_t weak) { return game_function<uintptr_t (*)(uintptr_t)>(story::kWeak)(weak); }
  uint64_t pair(uint64_t map, uint64_t name) {
    int32_t index = -1;
    game_function<MapFind>(kMapFind)(reinterpret_cast<const void *>(map), &index, name);
    return index < 0 ? 0 : at<uintptr_t>(map) + uint64_t(index) * kRowPair;
  }
  uint64_t row(uint64_t table, uint64_t name) {
    const uint64_t found = pair(table + kRowMap, name);
    return found ? at<uintptr_t>(found + kPairRow) : 0;
  }
  bool column(uint64_t table, uint64_t name) {
    int32_t place = -1;
    game_function<MapFind>(sbo::mapmarks::kColumnFind)(reinterpret_cast<const void *>(table + sbo::mapmarks::kIndex),
                                                       &place, name);
    return place >= 0;
  }
  void index(uint64_t table, uint64_t row, uint64_t value, uint64_t column) {
    // The one field SB's function reads of the column's property is its offset in the block: 0, where the value is.
    alignas(8) const uint8_t property[sbo::mapmarks::kPropertyOffset + 4] = {};
    struct Column {
      uint64_t name;
      const void *property;
    } const one{column, property};
    struct {
      const Column *data;
      int32_t num, max;
    } const columns{&one, 1, 1};
    using Add = void (*)(uint64_t table, const uint64_t *row, const void *block, const void *columns);
    game_function<Add>(sbo::mapmarks::kIndexAdd)(table, &row, &value, &columns);
  }
};

// Four bytes of the map key's function, from from to to in one locked compare-and-swap (each four lie in one cache
// line). SB runs them on this thread only.
bool mapmarks_code(uint64_t address, uint32_t from, uint32_t to) {
  void *const place = reinterpret_cast<void *>(base + (address - game::kImageBase));
  DWORD old = 0;
  if (!VirtualProtect(place, sizeof from, PAGE_EXECUTE_READWRITE, &old))
    return false;
  const LONG held = InterlockedCompareExchange(static_cast<volatile LONG *>(place), LONG(to), LONG(from));
  VirtualProtect(place, sizeof from, old, &old);
  FlushInstructionCache(GetCurrentProcess(), place, sizeof from);
  return held == LONG(from);
}
// The map key opens the map in SBO Xion, or is SB's again. False when one of its two places was not as expected.
bool mapmarks_key(bool ours) {
  using namespace sbo::mapmarks;
  const bool zone = ours ? mapmarks_code(kKeyTest, kKeyTheirs, kKeyOurs) : mapmarks_code(kKeyTest, kKeyOurs, kKeyTheirs);
  const bool earned = ours ? mapmarks_code(kKeyEarned, kEarnedTheirs, kEarnedOurs)
                           : mapmarks_code(kKeyEarned, kEarnedOurs, kEarnedTheirs);
  return zone && earned;
}

__declspec(noinline) void mapmarks_body() {
  using namespace sbo::mapmarks;
  MapmarksGame g;
  if (!mapmarks_zone)
    mapmarks_zone = g.name(kZone);
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  const bool here = mapmarks_want && !blocked && game::plausible(client) &&
                    at<int32_t>(client + travel::kFlow) == travel::kInGame &&
                    at<uint64_t>(client + lobby::kZone) == mapmarks_zone;
  if (here && mapmarks_taken != mapmarks_asks && mapmarks_m.try_lock()) {
    mapmarks_taken = mapmarks_asks;
    mapmarks_list.make(mapmarks_asked, g.name(kTag), [&g](const char *text) { return g.name(text); });
    mapmarks_m.unlock();
    mapmarks_fresh = true;
  }
  if ((here == mapmarks_open && !here) || pilot::logic_busy(safe_read, base))
    return;
  if (mapmarks_open)
    stretch(g, base, here);
  if (here == mapmarks_open)
    return;
  if (!here) {
    mapmarks_open = false;
    give_back(g, mapmarks_row);
    mapmarks_key(false);
    mapmarks_refused = nullptr; // A refused key is tried again at the next arrival.
    return;
  }
  if (mapmarks_refused)
    return;
  if (const char *const why = take(g, base, mapmarks_row)) {
    mapmarks_refused = why;
    return;
  }
  if (!mapmarks_key(true)) // Another mod's bytes, or the page stayed read-only: no key, the menu's tab.
    mapmarks_refused = "key";
  mapmarks_open = true;
}
// Each frame on the pinned build until the latch; after sbo off only until SB's row is back.
void mapmarks_tick() {
  if (!mapmarks_want && !mapmarks_open)
    return;
  __try {
    mapmarks_body();
  } __except (
      fault_filter(GetExceptionInformation(), mapmarks_fault_code, mapmarks_fault_rva, mapmarks_fault_address)) {
    mapmarks_faulted = true;
    mapmarks_open = false;
    mapmarks_key(false); // The row stays: its memory is in doubt.
  }
}

// The two slots' hooks (mapmarks_worker.inc puts them in).
using MapPageTick = void (*)(void *page, float seconds);
using MapPageUnlocked = uint8_t (*)(void *page);
__declspec(noinline) bool mapmarks_before(uintptr_t page) {
  MapmarksGame g;
  const bool given = sbo::mapmarks::before(g, page, mapmarks_list.list, mapmarks_fresh);
  if (given)
    mapmarks_fresh = false, ++mapmarks_built;
  return given;
}
void mapmarks_page_tick(void *page, float seconds) {
  bool given = false;
  if (mapmarks_open && !mapmarks_faulted) {
    __try {
      given = mapmarks_before(reinterpret_cast<uintptr_t>(page));
    } __except (
        fault_filter(GetExceptionInformation(), mapmarks_fault_code, mapmarks_fault_rva, mapmarks_fault_address)) {
      mapmarks_faulted = true;
    }
  }
  game_function<MapPageTick>(sbo::mapmarks::kTick)(page, seconds);
  if (given) {
    MapmarksGame g;
    sbo::mapmarks::after(g, reinterpret_cast<uintptr_t>(page));
  }
}
uint8_t mapmarks_page_unlocked(void *page) {
  return mapmarks_open && !mapmarks_faulted ? 1 : game_function<MapPageUnlocked>(sbo::mapmarks::kUnlocked)(page);
}
} // namespace
} // namespace sbo::pose
