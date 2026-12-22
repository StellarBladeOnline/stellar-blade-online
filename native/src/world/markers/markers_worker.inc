// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_worker_shared.inc: its fault_where.
// SBO's targets in SB's list of quest targets, the worker's side (world/markers/markers.h): Lua's lines, the status line
// and the fault said once.

namespace sbo::pose {

// "markers set <targets>" (Request::text, markers.h's parse), "markers off" (Request::text empty) and "markers show"
// (Request::on). Returns the line for the log.
std::string ask_markers(const sbo::Request &request) {
  if (!game_pinned || blocked || markers_faulted)
    return std::string("markers: refused ") +
           (blocked ? "after sbo off" : !game_pinned ? "off the pinned build" : "after its fault");
  if (request.on) {
    ++markers_shows;
    return "markers: show";
  }
  sbo::markers::Marks marks;
  if (!request.text.empty() && !sbo::markers::parse(request.text, marks))
    return "markers: refused, not 1 to " + std::to_string(sbo::markers::kMaxMarks) + " targets";
  const size_t n = marks.size();
  {
    std::lock_guard<std::mutex> lock(markers_m);
    markers_asked = std::move(marks);
  }
  markers_want = n != 0;
  return "markers: " + std::to_string(n);
}

// sbo-status.txt's markers line (markers.h's status_line).
std::string markers_status() {
  static bool told = false;
  if (markers_faulted && !std::exchange(told, true)) {
    char text[200];
    std::snprintf(text, sizeof text, "markers: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                  static_cast<unsigned long long>(markers_fault_code.load()), fault_where(markers_fault_rva).c_str(),
                  static_cast<unsigned long long>(markers_fault_address.load()));
    say(text);
  }
  const char *why = markers_faulted ? "fault" : !game_pinned ? "build" : blocked ? "off" : "on";
  return sbo::markers::status_line(why, markers_held, markers_all, markers_set);
}

} // namespace sbo::pose
