// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online save's reload from the Online map, SB's return to the title from it, the title's slot list read again
// and the kick's card hold with its return to the title, the worker's side (online/saves/play.h): the request handed to
// the game thread, the card's button and dim, the okick= line and the log line of each answer.

namespace sbo::pose {

namespace {
uint32_t oplay_count = 0;  // The requests answered or handed over, the worker's.
uint32_t oplay_logged = 0; // The last answer said.
bool oplay_fault_logged = false;
bool oplay_release_logged = false; // The failed card's end after the fault, said once.
uint32_t oplay_kick_count = 0;  // The last kick asked, the worker's.
uint32_t oplay_kick_logged = 0; // The last kick's answer said.
uint32_t oplay_shown_logged = 0; // The last kick whose card was said shown.
std::atomic<bool> oplay_dimmed{false}; // A dim's FGuid came for the last kick: a new Lua load does not dim again.
} // namespace

// The reload's half of "saves online play <zone FName index>" (online/saves/request.h asks it once the shell is
// written), for the game thread's next frame. A request it has not taken yet is replaced. Refused off the pinned
// build, after sbo off and after the latch's fault: the answer then reads off, build or fault with no call made.
namespace {
// One request handed to the game thread. A request it has not taken yet is replaced. Refused off the pinned build and
// after the latch's fault, after sbo off too unless after_off: the answer then reads off, build or fault with no
// call made.
std::string ask_online(online_play::Op op, uint64_t zone, bool after_off, bool ended = false) {
  online_play::Ask ask;
  ask.asks = ++oplay_count;
  ask.op = op;
  ask.ended = ended;
  ask.zone = zone; // The FName as the client holds it: the index, the number in the upper half.
  if (!game_pinned || oplay_faulted || (blocked && !after_off)) {
    online_play::Answer a;
    a.asks = ask.asks, a.op = op;
    a.why = oplay_faulted ? online_play::Why::fault : !game_pinned ? online_play::Why::build : online_play::Why::off;
    oplay_done = online_play::pack(a);
    oplay_logged = a.asks;
    return online_play::describe(a);
  }
  ask.online = saves_now() == slot::Saves::online;
  {
    std::lock_guard<std::mutex> lock(oplay_m);
    oplay_ask = ask;
  }
  oplay_asked = ask.asks;
  return "online " + std::string(op == online_play::Op::reload ? "play: SB's reload"
                                 : op == online_play::Op::title ? "back: SB's return to the title"
                                                                : "home: SB's read of the slot list") +
         " asked at the game thread's next frame";
}
} // namespace

// The reload's guard before the shell is written (online/saves/request.h): empty when the game thread would reload now,
// else the guard's word. It runs again there in the frame of the call.
std::string online_play_check(uint64_t zone, bool ended) {
  online_play::Why why = oplay_faulted  ? online_play::Why::fault
                         : !game_pinned ? online_play::Why::build
                         : blocked      ? online_play::Why::off
                                        : online_play::Why::none;
  if (why == online_play::Why::none) {
    online_play::Reads r = online_play::worker_reads(base, rpm, saves_now() == slot::Saves::online);
    r.ended = ended;
    if (!theater_faulted) { // As oplay_reload: after the theater's fault nothing is known.
      std::lock_guard<std::mutex> lock(theater_m);
      r.cutscene = theater_text != "theater=none";
    }
    why = online_play::guard(r, zone);
  }
  return why == online_play::Why::none ? "" : online_play::why_word(why);
}
// The reload's half of "saves online play <zone FName index>" (online/saves/request.h asks it once the shell is
// written), for the game thread's next frame.
std::string ask_online_play(uint64_t zone, bool ended) {
  return ask_online(online_play::Op::reload, zone, false, ended);
}
// "saves online back <zone FName index>": SB's return to the title from the Online map.
std::string ask_online_back(uint64_t zone) { return ask_online(online_play::Op::title, zone, false); }
// The title's slot list read again once the save name is back (request.h's pass), after sbo off too.
std::string ask_online_list() { return ask_online(online_play::Op::list, 0, true); }
bool online_list_waits() { return !oplay_faulted && online_play::unpack(oplay_done).asks < oplay_asked; }

// A sanction card's hold and return to the title (glue/steam.cpp asks it at online/mmo/join.h's take_title), from any
// zone. The game thread holds it until SB's game menu would offer Quit to Title, then pauses the game while the card
// shows (play.h). card false (a realm join refused for a ban): the return alone, with no pause and no card, which
// online.notices shows at the title. A kick while one is held asks nothing more. Refused off the pinned build, after
// sbo off and after the latch's fault: the answer then reads off, build or fault with no call made. Off the Online
// save the game thread answers online with no call made.
std::string ask_online_kick(bool card) {
  // After the latch's fault a held kick never gets its answer: the fault is said, not the wait.
  if (!oplay_faulted && oplay_kick_count && online_play::unpack(oplay_kick_done).asks != oplay_kick_count)
    return "online kick: a return to the title already waits";
  online_play::Ask ask;
  ask.asks = oplay_kick_count = ++oplay_count;
  ask.op = online_play::Op::kick;
  if (!game_pinned || oplay_faulted || blocked) {
    online_play::Answer a;
    a.asks = ask.asks, a.op = ask.op;
    a.why = oplay_faulted ? online_play::Why::fault : !game_pinned ? online_play::Why::build : online_play::Why::off;
    oplay_kick_done = online_play::pack(a);
    oplay_kick_logged = a.asks;
    return online_play::describe(a);
  }
  ask.online = oplay_online = saves_now() == slot::Saves::online;
  ask.card = card;
  oplay_dimmed = false;
  {
    std::lock_guard<std::mutex> lock(oplay_m);
    oplay_kick = ask;
  }
  oplay_kick_asked = ask.asks;
  return card ? "online kick: the card asked; the game thread pauses the game once SB's game menu would offer Quit to "
                "Title"
              : "online kick: the return to the title asked, with no card before it; the card shows at the title";
}
// "saves online kick": the card's Return to title, for the kick its card shows. Refused while no card shows.
std::string ask_online_kick_go() {
  if (online_play::Hold(oplay_hold.load()) != online_play::Hold::shown)
    return "online kick: Return to title refused: no card shows";
  oplay_kick_pressed = oplay_kick_count;
  return "online kick: Return to title pressed";
}
// "saves online dim <A> <B> <C> <D>": the FGuid of the card's dim (SB's loading fade), which the card's end lifts.
// Refused while no card shows: that dim ends at its own lifetime.
std::string ask_online_kick_dim(const std::vector<uint32_t> &guid) {
  if (online_play::Hold(oplay_hold.load()) != online_play::Hold::shown || guid.size() != 4)
    return "online kick: dim refused: no card shows";
  std::lock_guard<std::mutex> lock(oplay_m);
  std::copy(guid.begin(), guid.end(), oplay_dim_ask);
  oplay_dimmed = true;
  return "online kick: the card's dim kept";
}
// okick=<none|wait|shown> <the last kick asked> <dim 0|1>: the card hold's stage for online.notices' card. dim 1: its
// dim's FGuid came already, so a new Lua load shows the card with no second dim. No line end.
std::string online_kick_status() {
  return std::string("okick=") + online_play::hold_word(online_play::Hold(oplay_hold.load())) + " " +
         std::to_string(oplay_kick_count) + (oplay_dimmed ? " 1" : " 0");
}

// Each worker pass: the save name for a held kick, then one line for each answer of the game thread. The fault is said
// once.
void online_play_pass() {
  oplay_online = saves_now() == slot::Saves::online; // Once it went back at the title, a held kick ends with no call.
  if (oplay_faulted) {
    if (oplay_release_failed && !std::exchange(oplay_release_logged, true))
      say("online kick: the card's end failed after the fault; SB's pause may stay until the game restarts");
    if (std::exchange(oplay_fault_logged, true))
      return;
    char text[300];
    std::snprintf(text, sizeof text, "online play: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                  static_cast<unsigned long long>(oplay_fault_code.load()), fault_where(oplay_fault_rva).c_str(),
                  static_cast<unsigned long long>(oplay_fault_address.load()));
    say(text);
    return;
  }
  if (online_play::Hold(oplay_hold.load()) == online_play::Hold::shown && oplay_shown_logged != oplay_kick_count) {
    oplay_shown_logged = oplay_kick_count;
    say("online kick: the game is paused, the card shows");
  }
  if (const online_play::Answer k = online_play::unpack(oplay_kick_done); k.asks && k.asks != oplay_kick_logged) {
    oplay_kick_logged = k.asks;
    say(online_play::describe(k));
  }
  const online_play::Answer a = online_play::unpack(oplay_done);
  if (!a.asks || a.asks == oplay_logged)
    return;
  oplay_logged = a.asks;
  say(online_play::describe(a));
}

} // namespace sbo::pose
