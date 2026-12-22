// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_worker_shared.inc: its swap_slot,
// slot_value and fault_where.
// SB's map in SBO Xion, the worker's side (world/mapmarks/mapmarks.h): Lua's lines, the map page's two vtable slots,
// the status line and the log.

namespace sbo::pose {
namespace {
// Two aligned 8-byte stores into the map page's vtable, as region_tabs_worker.inc makes. Each is a compare-and-swap:
// put in from SB's value only, taken out from our hook only, so another mod's value is never overwritten.
struct MapmarksSlot {
  uint64_t slot, theirs, ours;
  const char *what;
  Filter state = Filter::untried;
};
MapmarksSlot mapmarks_slots[] = {
    {sbo::mapmarks::kTickSlot, sbo::mapmarks::kTick, reinterpret_cast<uintptr_t>(&mapmarks_page_tick), "tick"},
    {sbo::mapmarks::kUnlockedSlot, sbo::mapmarks::kUnlocked, reinterpret_cast<uintptr_t>(&mapmarks_page_unlocked),
     "unlocked"},
};
bool mapmarks_told_open = false;
void mapmarks_install() {
  for (MapmarksSlot &s : mapmarks_slots) {
    if (s.state != Filter::untried)
      continue;
    const uint64_t theirs = base + (s.theirs - game::kImageBase);
    uint64_t held = 0;
    const bool page = swap_slot(s.slot, theirs, s.ours, held);
    s.state = page && held == theirs ? Filter::on : Filter::refused;
    if (s.state == Filter::refused)
      say(std::string("mapmarks: the map page's ") + s.what + " slot refused, " +
          (page ? "it holds " + slot_value(held) : "its page would not become writable"));
  }
}
bool mapmarks_hooked() {
  return mapmarks_slots[0].state == Filter::on && mapmarks_slots[1].state == Filter::on;
}
} // namespace

// "mapmarks set <marks>" (Request::text, mapmarks.h's parse) and "mapmarks off" (Request::text empty). Returns the line
// for the log.
std::string ask_mapmarks(const sbo::Request &request) {
  if (!game_pinned || blocked || mapmarks_faulted)
    return std::string("mapmarks: refused ") +
           (blocked ? "after sbo off" : !game_pinned ? "off the pinned build" : "after its fault");
  sbo::mapmarks::Marks marks;
  if (!request.text.empty() && !sbo::mapmarks::parse(request.text, marks))
    return "mapmarks: refused, not 1 to " + std::to_string(sbo::mapmarks::kMaxMarks) + " marks";
  const size_t n = marks.size();
  if (n)
    mapmarks_install();
  if (n && !mapmarks_hooked())
    return "mapmarks: refused, the map page's slots are not ours";
  {
    std::lock_guard<std::mutex> lock(mapmarks_m);
    mapmarks_asked = std::move(marks);
    ++mapmarks_asks;
  }
  mapmarks_want = n != 0;
  return "mapmarks: " + std::to_string(n);
}

// sbo off: SB's values back in the slots. The game thread puts the row and the key back at its next frame.
void mapmarks_undo() {
  for (MapmarksSlot &s : mapmarks_slots) {
    if (s.state != Filter::on)
      continue;
    s.state = Filter::off;
    uint64_t held = 0;
    if (!swap_slot(s.slot, s.ours, base + (s.theirs - game::kImageBase), held) || held != s.ours)
      say(std::string("mapmarks off: the map page's ") + s.what + " slot holds " + slot_value(held) +
          ", left as it is");
  }
}

// sbo-status.txt's mapmarks line (mapmarks.h's status_line).
std::string mapmarks_status() {
  static bool told = false;
  if (mapmarks_faulted && !std::exchange(told, true)) {
    char text[200];
    std::snprintf(text, sizeof text, "mapmarks: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                  static_cast<unsigned long long>(mapmarks_fault_code.load()),
                  fault_where(mapmarks_fault_rva).c_str(),
                  static_cast<unsigned long long>(mapmarks_fault_address.load()));
    say(text);
  }
  if (mapmarks_open != mapmarks_told_open) {
    mapmarks_told_open = mapmarks_open;
    say(mapmarks_told_open ? "mapmarks: SB's map of Xion is SBO Xion's" : "mapmarks: SB's map of Xion is SB's again");
  }
  size_t n = 0;
  {
    std::lock_guard<std::mutex> lock(mapmarks_m);
    n = mapmarks_asked.size();
  }
  const char *const refused = mapmarks_refused;
  const char *why = mapmarks_faulted ? "fault" : !game_pinned ? "build" : blocked ? "off" : refused ? refused : "on";
  return sbo::mapmarks::status_line(why, mapmarks_open, n, mapmarks_built);
}

} // namespace sbo::pose
