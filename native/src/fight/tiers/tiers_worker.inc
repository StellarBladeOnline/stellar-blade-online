// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// World tiers, the worker's side (fight/tiers/tiers.h): Lua's lines handed to the job, its fault said once and the
// tiers status line.

namespace sbo::pose {

namespace {
bool tiers_fault_logged = false;
} // namespace

// "tiers on", "tiers off", "tiers set <1-12> ...", "tiers force <0-7>", "tiers seed <n>", "tiers seed <n> near",
// "tiers base <0-6>", "tiers base <1-6> only", "tiers remix on" and "tiers remix off" (link/protocol.h's
// Request::tiers 1 to 10). The remix words go into the group being sent, like base.
// tiers.lua sends a group at each change: seed (which starts it in tiers_next), base while this save has a difficulty
// tier, up to 12 sets, then on, which hands the
// whole group to the job. So a group sent again while on never leaves the job off or with part of its lines. Off stops
// the job: the raises made stay, so the same group sent again changes nothing. Refused off the pinned build, after sbo
// off and after the latch. Returns the line for the log, or an empty one for an accepted on, off, set, seed or
// base.
std::string ask_tiers(const sbo::Request &request) {
  if (!game_pinned || blocked || tiers_faulted || tiers_beat.latched())
    return std::string("tiers: refused ") + (blocked ? "after sbo off" : !game_pinned ? "off the pinned build" : "after its fault");
  std::lock_guard<std::mutex> lock(tiers_m);
  tiers_heard = true;
  switch (request.tiers) {
  case 1:
    tiers_want.group = tiers_next;
    ++tiers_want.seq;
    tiers_on = true;
    return {};
  case 2:
    tiers_on = false;
    return {};
  case 3: // The core's own rule; link/protocol.h's bounds already hold it.
    if (!tiers_next.add(int(request.number), fight::tiers::line_of(request.rate, request.effects)))
      return "tiers set: refused";
    return {};
  case 4:
    tiers_want.force = uint8_t(request.number), tiers_want.forced = true;
    ++tiers_want.seq;
    return request.number == 0 ? std::string("tiers force 0: no forced tier")
                               : "tiers force " + std::to_string(request.number) + ": the next eligible spawn";
  case 5:
  case 6:
    tiers_next.start(request.number, request.tiers == 6);
    return {};
  case 7:
  case 8:
    tiers_next.base = uint8_t(request.number), tiers_next.only = request.tiers == 8;
    return {};
  case 9:
  case 10:
    tiers_next.remix = request.tiers == 9;
    return {};
  default:
    return "tiers: refused";
  }
}

// The remixes' lines (fight/tiers/remix/remix_game.inc): the game thread's, then the fault once.
void remix_pass() {
  static bool fault_said = false;
  std::vector<std::string> lines;
  {
    std::lock_guard<std::mutex> lock(remix_said_m);
    lines.swap(remix_said);
  }
  for (const std::string &l : lines)
    say(l);
  if (!remix_faulted || std::exchange(fault_said, true))
    return;
  char text[300];
  std::snprintf(text, sizeof text, "tiers remix: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                static_cast<unsigned long long>(remix_fault_code.load()), fault_where(remix_fault_rva).c_str(),
                static_cast<unsigned long long>(remix_fault_address.load()));
  say(text);
}

// Each worker pass: the fault, said once, then the remixes' lines.
void tiers_pass() {
  remix_pass();
  static bool map_logged = false;
  if (tiers_beat.latched() && tiers_map_said[0] && !std::exchange(map_logged, true))
    say(tiers_map_said);
  if (!tiers_faulted || std::exchange(tiers_fault_logged, true))
    return;
  char text[300];
  std::snprintf(text, sizeof text, "tiers: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                static_cast<unsigned long long>(tiers_fault_code.load()), fault_where(tiers_fault_rva).c_str(),
                static_cast<unsigned long long>(tiers_fault_address.load()));
  say(text);
}

// sbo-status.txt's tiers line (fight/tiers/tiers.h's status_line). run: this DLL's start, so tiers.lua tells a new
// game run's kill numbers from the last one's.
std::string tiers_status() {
  static const uint64_t run = uint64_t(std::time(nullptr));
  using fight::tiers::Hold;
  fight::tiers::View v;
  {
    std::lock_guard<std::mutex> lock(tiers_view_m);
    v = tiers_view;
  }
  std::vector<fight::tiers::Paint> paint; // The last lists, also while latched: tiers.lua reads them only while on.
  std::vector<fight::tiers::Died> died;
  std::vector<fight::tiers::Body> bodies;
  {
    std::lock_guard<std::mutex> lock(tiers_paint_m); // One lock: a death leaves tc= as it comes into td= and tb=.
    paint = tiers_paint;
    died = tiers_died;
    bodies = tiers_bodies;
  }
  const Hold h = Hold(tiers_hold.load());
  const char *state = tiers_faulted || tiers_beat.latched() ? "faulted"
                      : !game_pinned || blocked || !tiers_on ? "off"
                      : h != Hold::none                     ? "held"
                                                            : "on";
  const char *why = tiers_faulted         ? "fault"
                    : tiers_beat.latched() ? tiers_beat.why()
                    : !game_pinned         ? "build"
                    : blocked              ? "off"
                    : !tiers_on            ? "none"
                                           : fight::tiers::hold_word(h);
  return fight::tiers::status_line(state, why, run, v, paint, died, bodies) + remix_status_words();
}

} // namespace sbo::pose
