// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// sbo sp start and sbo sp back, the worker's side (online/modes/sp/run.h): Lua's three requests, the log lines of
// the game thread's answers and the sprun status line. The SP clerk's choice list (online/modes/sp/xion/clerk.h): its
// on and off, their log lines and the spclerk status line. SP's text keys (online/modes/sp/text.h): their log lines.
// SP's show events (online/modes/sp/show.h): their log lines and the spshow status line.

namespace sbo::pose {

namespace {
uint32_t spclerk_logged = 0; // The clerk's last answer said.
bool spclerk_fault_logged = false;
spclerk::Status spclerk_read() {
  const uint64_t w = spclerk_word;
  spclerk::Status s;
  s.asks = uint32_t(w >> 32), s.want = (w >> 24) & 1, s.why = spclerk::Why((w >> 16) & 0xff);
  s.shape = spclerk::Shape((w >> 8) & 0xff);
  s.faulted = spclerk_faulted;
  if (s.faulted)
    s.fault = fault_where(spclerk_fault_rva);
  return s;
}
// Each worker pass: the clerk's answers and fault, said once each.
void spclerk_pass() {
  if (spclerk_faulted) {
    if (std::exchange(spclerk_fault_logged, true))
      return;
    char text[300];
    std::snprintf(text, sizeof text,
                  "spclerk fault 0x%08llx in %s reading 0x%llx: the SP clerk's choices stay as they are until the "
                  "game restarts",
                  static_cast<unsigned long long>(spclerk_fault_code.load()), fault_where(spclerk_fault_rva).c_str(),
                  static_cast<unsigned long long>(spclerk_fault_address.load()));
    say(text);
  } else if (const spclerk::Status s = spclerk_read(); s.asks != spclerk_logged) {
    spclerk_logged = s.asks;
    say(std::string("spclerk") + (s.want ? " on" : " off") +
        (s.why == spclerk::Why::none ? std::string(": his list reads ") + spclerk::shape_word(s.shape)
                                     : std::string(" refused: ") + spclerk::why_word(s.why) + ", his list reads " +
                                           spclerk::shape_word(s.shape)));
  }
}
uint32_t sptext_logged[sptext::kTableCount] = {}; // SP's text keys: each table's last pass said.
bool sptext_fault_logged = false;
// Each worker pass: SP's text keys (online/modes/sp/text_game.inc), a line for each table's pass and the fault once.
void sptext_pass() {
  if (sptext_faulted) {
    if (std::exchange(sptext_fault_logged, true))
      return;
    char text[300];
    std::snprintf(text, sizeof text,
                  "sptext: fault 0x%08llx at %s reading 0x%llx, off until the game restarts; the keys already added "
                  "stay",
                  static_cast<unsigned long long>(sptext_fault_code.load()), fault_where(sptext_fault_rva).c_str(),
                  static_cast<unsigned long long>(sptext_fault_address.load()));
    say(text);
    return;
  }
  for (size_t t = 0; t < sptext::kTableCount; ++t)
    if (const uint32_t w = sptext_words[t]; w != sptext_logged[t])
      sptext_logged[t] = w, say(sptext::line(t, w));
}
spshow::State spshow_logged = spshow::State::waiting; // SP's show events: the hooks' last state said.
uint64_t spshow_dropped_logged = 0;
// Each worker pass: SP's show events (online/modes/sp/show_game.inc), a line for each change of the hooks' state, the
// fault with its place, and the events dropped on a full queue.
void spshow_pass() {
  const spshow::State s = spshow_state();
  if (s != spshow_logged) {
    spshow_logged = s;
    char text[300];
    if (s == spshow::State::fault)
      std::snprintf(text, sizeof text,
                    "spshow: fault 0x%08llx at %s reading 0x%llx: SP's show events stop until the game restarts",
                    static_cast<unsigned long long>(spshow_fault_code.load()), fault_where(spshow_fault_rva).c_str(),
                    static_cast<unsigned long long>(spshow_fault_address.load()));
    else if (s == spshow::State::in)
      std::snprintf(text, sizeof text, "spshow: SB's NotifyShowEvent senders 0x%llx and 0x%llx hooked",
                    static_cast<unsigned long long>(spshow::kSend),
                    static_cast<unsigned long long>(spshow::kCharacterSend));
    else if (s == spshow::State::idle)
      std::snprintf(text, sizeof text, "spshow: idle, SP's host does not ask for SB's NotifyShowEvent senders");
    else if (s == spshow::State::refused)
      std::snprintf(text, sizeof text,
                    "spshow: refused, the senders' first bytes are not the pinned build's: SP's show events stay off");
    else
      std::snprintf(text, sizeof text, "spshow: %s", spshow::state_word(s));
    say(text);
  }
  if (const uint64_t d = spshow_queue.dropped(); d != spshow_dropped_logged) {
    spshow_dropped_logged = d;
    say("spshow: " + std::to_string(d) + " events dropped on a full queue (Lua did not drain it)");
  }
}
uint32_t sprun_count = 0;  // The requests answered or handed over, the worker's.
uint32_t sprun_logged = 0; // The last answer said.
uint32_t sprun_said = 0;   // The request whose answer is awaited.
bool sprun_fault_logged = false;
} // namespace

// "sprun list", "sprun start <tier 1-6> <stage word>" and "sprun back" (link/protocol.h's Request::sprun 1, 2 or 3,
// the tier in Request::number and the stage word in Request::stage), for the game thread's next frame. A request it
// has not taken yet is replaced. Refused off the pinned build, after sbo off and after the latch's fault: the answer
// then reads off, build or fault with no call made. Another number than 1 to 3 is refused with verb, no call made.
// The SP clerk's choice list (online/modes/sp/xion/clerk.lua): spclerk on or off (Request::sprun 5 or 6) at the first
// frame the rows' gate holds. Refused off the pinned build, after sbo off and after the clerk's or SP's run's fault.
// online.modes.sp's copy of online/modes/nightop/nightop_worker.inc's ask_roxanne.
std::string ask_spclerk(bool on) {
  const std::string word = std::string("spclerk") + (on ? " on" : " off");
  if (!game_pinned || spclerk_faulted || sprun_faulted || blocked)
    return word + " refused: " +
           (spclerk_faulted || sprun_faulted ? std::string("the SP clerk's choices stopped for this run (a fault)")
            : blocked                        ? std::string("sbo off")
                                             : engine_reason);
  {
    std::lock_guard<std::mutex> lock(spclerk_m);
    ++spclerk_asked;
    spclerk_want = on;
  }
  return word + " asked: at the first frame with net mode 0 and no logic task in flight (at most " +
         std::to_string(lion::kGateTicks) + " frames)";
}

std::string ask_sprun(const sbo::Request &request) {
  if (request.sprun == 5 || request.sprun == 6) // link/protocol.h's spclerk on and off.
    return ask_spclerk(request.sprun == 5);
  sprun::Ask ask;
  ask.asks = ++sprun_count;
  ask.verb = sprun::verb_of(request.sprun);
  ask.tier = request.number;
  // A longer word would be cut here and could name another stage.
  static_assert(sbo::kMaxStage <= sprun::kStageChars, "the parse's cap must fit the stage word's room");
  std::snprintf(ask.stage, sizeof ask.stage, "%s", request.stage.c_str()); // At most kStageChars, cut by the parse.
  const std::string head = std::string("sprun ") + sprun::verb_word(ask.verb);
  if (!game_pinned || sprun_faulted || blocked || ask.verb == sprun::Verb::none) {
    sprun::Answer a;
    a.asks = ask.asks, a.verb = ask.verb;
    a.why = blocked         ? sprun::Why::off
            : sprun_faulted ? sprun::Why::fault
            : !game_pinned  ? sprun::Why::build
                            : sprun::Why::verb;
    sprun_done = sprun::pack(a);
    sprun_logged = a.asks;
    return head + ": refused " + sprun::why_word(a.why);
  }
  const slot::Saves saves = saves_now();
  ask.coop = saves == slot::Saves::coop;
  ask.online = saves == slot::Saves::online;
  {
    std::lock_guard<std::mutex> lock(sprun_m);
    sprun_ask = ask;
  }
  sprun_said = ask.asks;
  return head + " asked: at the game thread's next frame";
}

// Each worker pass: one line for each answer of the game thread, a list's key texts after its line. The fault is said
// once, with a warning when it came while SB's entry or the way back's writes ran.
void sprun_pass() {
  spclerk_pass();
  sptext_pass();
  spshow_pass();
  spboss_pass();
  if (sprun_faulted) {
    if (std::exchange(sprun_fault_logged, true))
      return;
    char text[400];
    std::snprintf(text, sizeof text, "sprun: fault 0x%08llx at %s reading 0x%llx, off until the game restarts%s",
                  static_cast<unsigned long long>(sprun_fault_code.load()), fault_where(sprun_fault_rva).c_str(),
                  static_cast<unsigned long long>(sprun_fault_address.load()),
                  sprun_writing ? "; it came while the run flags were written: quit to the title without saving" : "");
    say(text);
    return;
  }
  const sprun::Answer a = sprun::unpack(sprun_done);
  if (a.asks == sprun_logged || a.asks != sprun_said)
    return;
  sprun_logged = a.asks;
  sprun::Steps t;
  {
    std::lock_guard<std::mutex> lock(sprun_view_m);
    t = sprun_steps;
  }
  say(sprun::describe(a, t, sprun_listed_total));
  if (a.verb != sprun::Verb::list || a.why != sprun::Why::none)
    return;
  for (uint32_t i = 0, n = sprun_listed_count; i < n && i < sprun::kMaxStages; ++i)
    say(sprun::list_line(i + 1, sprun_listed[i].key, sprun_listed[i].ok));
}

// sbo-status.txt's sprun line (online/modes/sp/run.h's status_line), then the spclerk line
// (online/modes/sp/xion/clerk.h's status_line), then the spshow line (online/modes/sp/show.h's status_line), then the
// spboss line (online/modes/sp/bosses/phase.h's status_line).
std::string sprun_status() {
  sprun::Snap s;
  sprun::Steps t;
  {
    std::lock_guard<std::mutex> lock(sprun_view_m);
    s = sprun_snap, t = sprun_steps;
  }
  return sprun::status_line(sprun_done, sprun_faulted, sprun_faulted ? fault_where(sprun_fault_rva) : std::string(), s,
                            t) +
         "\n" + spclerk::status_line(spclerk::kClerk, spclerk_read()) + "\n" +
         spshow::status_line(spshow_state(), spshow_queue.pushed(), spshow_queue.dropped()) + "\n" +
         spboss_status();
}

} // namespace sbo::pose
