// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// Spike, throwaway: coop sp bc, the worker's side (online/modes/sp/bc.h): Lua's three requests, one log line for each
// answer of the game thread (the list's stages one line each) and coop-status.txt's spbc line.

namespace coop::pose {

namespace {
uint32_t spbc_count = 0;  // The requests answered or handed over, the worker's.
uint32_t spbc_logged = 0; // The last answer said.
spbc::Ask spbc_said;      // The request of the answer awaited, for its log line.
bool spbc_fault_logged = false;
} // namespace

// coop sp bc (online/modes/sp/commands.lua): "spbc list", "spbc start <stage number> <preset 0-3>" and "spbc back",
// for the game thread's next frame. A request it has not taken yet is replaced. Refused off the pinned build, after
// coop off and after the latch's fault, with no call made.
std::string ask_spbc(const coop::Request &request) {
  spbc::Ask ask;
  ask.asks = ++spbc_count;
  ask.verb = spbc::Verb(request.spbc);
  ask.stage = request.index;
  ask.preset = uint8_t(request.number);
  const std::string head = std::string("spbc ") + spbc::verb_word(ask.verb);
  if (!game_pinned || spbc_faulted || blocked) {
    spbc::Answer a;
    a.asks = ask.asks, a.verb = ask.verb;
    a.why = blocked ? spbc::Why::off : spbc_faulted ? spbc::Why::fault : spbc::Why::build;
    spbc_done = spbc::pack(a);
    spbc_logged = a.asks;
    return head + ": refused " + spbc::why_word(a.why);
  }
  {
    std::lock_guard<std::mutex> lock(spbc_m);
    spbc_ask = ask;
  }
  spbc_said = ask;
  return head + " asked: at the game thread's next frame";
}

// Each worker pass: one line for each answer of the game thread; after a list, one line a stage. The fault is said once.
void spbc_pass() {
  if (spbc_faulted) {
    if (std::exchange(spbc_fault_logged, true))
      return;
    char text[400];
    std::snprintf(text, sizeof text, "spbc: fault 0x%08llx at %s reading 0x%llx, off until the game restarts%s",
                  static_cast<unsigned long long>(spbc_fault_code.load()), fault_where(spbc_fault_rva).c_str(),
                  static_cast<unsigned long long>(spbc_fault_address.load()),
                  spbc_writing ? "; SB's start or the way back was under way: quit without saving and restore the save "
                                 "backup"
                               : "");
    say(text);
    return;
  }
  const spbc::Answer a = spbc::unpack(spbc_done);
  if (a.asks == spbc_logged || a.asks != spbc_said.asks)
    return;
  spbc_logged = a.asks;
  const std::string head = std::string("spbc ") + spbc::verb_word(a.verb) + ": ";
  if (a.why == spbc::Why::stuck) {
    say(head + "stuck: SB refused the reload after the run flags were written; quit to the title without saving");
    return;
  }
  if (a.why != spbc::Why::none) {
    say(head + "refused " + spbc::why_word(a.why));
    return;
  }
  if (a.verb == spbc::Verb::list) {
    const uint32_t n = spbc_stage_count;
    say(head + std::to_string(n) + " listed of " + std::to_string(spbc_stage_total.load()));
    for (uint32_t i = 0; i < n; ++i) {
      const SpbcStage &s = spbc_stages[i];
      say(spbc::list_line(i, s.key_text, s.alias_text, s.s.rows, s.first_text, s.s.ok));
    }
    return;
  }
  say(head + (a.verb == spbc::Verb::start ? "SB's entry returned 1, the warp is queued; coop sp bc status shows the arrival"
                                          : "SB's reload is queued; coop sp bc status shows the return"));
}

// coop-status.txt's spbc line (online/modes/sp/bc.h's status_line).
std::string spbc_status() {
  spbc::Snap s;
  spbc::Steps t;
  {
    std::lock_guard<std::mutex> lock(spbc_view_m);
    s = spbc_snap;
    t = spbc_steps;
  }
  return spbc::status_line(spbc_done, spbc_faulted, spbc_faulted ? fault_where(spbc_fault_rva) : std::string(), s, t);
}

} // namespace coop::pose
