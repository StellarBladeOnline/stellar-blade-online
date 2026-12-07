// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online save's reload from the Online map, the worker's side (online/saves/play.h): the request handed to the
// game thread and the log line of its answer.

namespace sbo::pose {

namespace {
uint32_t oplay_count = 0;  // The requests answered or handed over, the worker's.
uint32_t oplay_logged = 0; // The last answer said.
bool oplay_fault_logged = false;
} // namespace

// The reload's half of "saves online play <zone FName index>" (online/saves/request.h asks it once the shell is
// written), for the game thread's next frame. A request it has not taken yet is replaced. Refused off the pinned
// build, after sbo off and after the latch's fault: the answer then reads off, build or fault with no call made.
std::string ask_online_play(uint64_t zone) {
  online_play::Ask ask;
  ask.asks = ++oplay_count;
  ask.zone = zone; // Number 0: Zone_SBO_Online ends in no _<digits>.
  if (!game_pinned || oplay_faulted || blocked) {
    online_play::Answer a;
    a.asks = ask.asks;
    a.why = blocked ? online_play::Why::off : oplay_faulted ? online_play::Why::fault : online_play::Why::build;
    oplay_done = online_play::pack(a);
    oplay_logged = a.asks;
    return online_play::describe(a);
  }
  ask.online = saves_now() == slot::Saves::online;
  {
    std::lock_guard<std::mutex> lock(oplay_m);
    oplay_ask = ask;
  }
  return "online play: SB's reload asked at the game thread's next frame";
}

// Each worker pass: one line for each answer of the game thread. The fault is said once.
void online_play_pass() {
  if (oplay_faulted) {
    if (std::exchange(oplay_fault_logged, true))
      return;
    char text[300];
    std::snprintf(text, sizeof text, "online play: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                  static_cast<unsigned long long>(oplay_fault_code.load()), fault_where(oplay_fault_rva).c_str(),
                  static_cast<unsigned long long>(oplay_fault_address.load()));
    say(text);
    return;
  }
  const online_play::Answer a = online_play::unpack(oplay_done);
  if (!a.asks || a.asks == oplay_logged)
    return;
  oplay_logged = a.asks;
  say(online_play::describe(a));
}

} // namespace sbo::pose
