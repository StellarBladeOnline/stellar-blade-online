// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).

namespace sbo::pose {
namespace {
// ---- The Online save's reload from the Online map (online/saves/play.h), the game thread's call ----
// online.saves' copy of world/maps/sboxion/warp_game.inc's sboxion_leave: the worker hands over a request with its
// number; the next frame takes it with try_lock only, makes the guard's reads and, when every guard passes, SB's reload
// in that frame, out of line under this part's own latch. The first fault ends the requests for the run. After sbo off
// the tick is not called. SB's functions as SB's code calls them: the difficulty of an alias 0x141cf41e0 (FName by
// value, game/sbo.h's lobby::kDifficultyOf) and the in-game reload 0x141cf2610 (lobby::kReloadSave).
using PlayDifficultyOf = uint8_t (*)(uint64_t alias);
using PlayReload = uint8_t (*)(void *client, uint64_t, uint64_t, uint8_t difficulty, uint8_t, uint8_t);
using PlayReturn = uint64_t (*)(void *client, bool fade, float time); // online_play::kReturn, 0x141cda420.
using PlaySlotList = void (*)(void *client);                         // online_play::kSlotList, 0x141cd7310.
using PlayMayPause = uint8_t (*)(void *client, uint8_t flag);         // online_play::kMayPause, 0x141cd5e20.
std::atomic<bool> oplay_faulted{false};
std::atomic<uint64_t> oplay_fault_code{0}, oplay_fault_rva{0}, oplay_fault_address{0};
std::mutex oplay_m;          // The worker's request.
online_play::Ask oplay_ask;  // Under oplay_m.
std::atomic<uint64_t> oplay_done{0}; // The answer to the last request handled (online_play::pack).
std::atomic<uint32_t> oplay_asked{0}; // The last request's number: a list asked after sbo off still runs.
uint32_t oplay_taken = 0;    // The game thread's: the last request taken.
// The kick's return (Op::kick), apart from the request above: the game thread holds it over many frames.
online_play::Ask oplay_kick;               // Under oplay_m: the last kick asked.
std::atomic<uint32_t> oplay_kick_asked{0}; // Its number.
std::atomic<uint64_t> oplay_kick_done{0};  // The answer to the last kick that ended (online_play::pack).
uint32_t oplay_kick_taken = 0;             // The game thread's: the last kick taken.
online_play::Ask oplay_kick_held;          // The game thread's: the kick it holds, asks 0 for none.
uint64_t oplay_kick_since = 0;             // The game thread's: when it took it (GetTickCount64).
std::atomic<bool> oplay_online{false};     // The worker's at each pass: the save name reads StellarBladeOnln.
// The card hold (play.h): its stage for the okick= line, the kick the card's button pressed for, the dim's FGuid as
// Lua sent it (under oplay_m, all 0 for none). The game thread's: its copy of the FGuid taken with the requests, when
// the card showed (0 before), its FName, whether its tag is in SB's set.
std::atomic<uint8_t> oplay_hold{uint8_t(online_play::Hold::none)};
std::atomic<uint32_t> oplay_kick_pressed{0};
uint32_t oplay_dim_ask[4] = {0, 0, 0, 0};
uint32_t oplay_dim[4] = {0, 0, 0, 0};
uint64_t oplay_shown_ms = 0;
uint64_t oplay_card_name = 0; // FName kCardTag (ComparisonIndex, Number), made once.
bool oplay_card_held = false;
bool oplay_card_done = false; // The card ended (pressed or timed out) while the guard waits: the return alone.

uintptr_t oplay_global(uint64_t where) { return at<uintptr_t>(base + (where - game::kImageBase)); }
// The guard's reads and SB's reload, in this frame. Out of line, since clang-cl catches a fault only in a function the
// __try calls. SB's functions are called only once the client, the world and the names are made: their getters
// allocate while their global is null.
__declspec(noinline) online_play::Why oplay_reload(const online_play::Ask &ask) {
  const uintptr_t client = oplay_global(travel::kClientAt); // 0x1470373f8: the client, FUN_141a987d0's global.
  online_play::Reads r;
  r.online = ask.online;
  r.ready = game::plausible(client) && game::plausible(oplay_global(travel::kWorldAt)) &&
            game::plausible(oplay_global(slot::kNames));
  if (r.ready) {
    r.slot = at<int32_t>(client + slot::kEntered);       // +0x54: the slot the game entered.
    r.flow = at<int32_t>(client + travel::kFlow);        // +0xa00: 2 in game.
    r.phase = at<int32_t>(client + travel::kPhase);      // +0xb9c: SetEnterGameFlowState's, 0xe playing.
    r.warp = at<uint8_t>(client + travel::kWarp);        // +0xa20: a warp is written.
    r.reload = at<uint8_t>(client + slot::kReloading);   // +0x2f9c: SB's in-game reload under way.
    r.source_a = at<uint8_t>(client + lobby::kNoReturnA); // +0x3fc8 and +0x2f9f: the reload's other sources.
    r.source_b = at<uint8_t>(client + lobby::kNoReturnB);
    r.zone = at<uint64_t>(client + lobby::kZone);        // +0x68: the current zone's FName.
  }
  if (ask.op == online_play::Op::list) {
    if (r.ready) {
      r.load = at<int32_t>(client + online_play::kLoadMode);  // +0x86c: a load asked at the title.
      r.kept = at<int32_t>(client + online_play::kListKept);  // +0x5640: StartLobby's condition.
    }
    const online_play::Why why = online_play::list_guard(r);
    if (why != online_play::Why::none)
      return why;
    game_function<PlaySlotList>(online_play::kSlotList)(reinterpret_cast<void *>(client)); // 0x141cd7310.
    return online_play::Why::none;
  }
  const online_play::Why why = online_play::guard(r, ask.zone);
  if (why != online_play::Why::none)
    return why;
  if (ask.op == online_play::Op::title) { // 0x141cda420 (client, 1, -1.0f), as the game menu's Quit to Title.
    game_function<PlayReturn>(online_play::kReturn)(reinterpret_cast<void *>(client), true, online_play::kReturnTime);
    return online_play::Why::none;
  }
  // Client +0x8c: the difficulty alias, so the reload changes no difficulty.
  const uint8_t difficulty =
      game_function<PlayDifficultyOf>(lobby::kDifficultyOf)(at<uint64_t>(client + lobby::kDifficultyAlias));
  return game_function<PlayReload>(lobby::kReloadSave)(reinterpret_cast<void *>(client), 0, 0, difficulty, 0, 0)
             ? online_play::Why::none
             : online_play::Why::game;
}
// The kick's guard reads (online_play::kick_guard) in this frame. SB's may-pause check runs only once the client, the
// world and the tables are made (its getters allocate while their global is null) and every other guard passes
// (online_play::asks_may_pause): it looks up the player actor through 0x141aae0d0 and calls into it, which SB does only
// while it plays. client: the client read.
online_play::Why oplay_kick_reads(bool online, uintptr_t &client) {
  client = oplay_global(travel::kClientAt); // 0x1470373f8: the client, FUN_141a987d0's global.
  online_play::Reads r;
  r.online = online;
  if (game::plausible(client)) // The title ends the hold even when the reads below cannot be made.
    r.flow = at<int32_t>(client + travel::kFlow); // +0xa00: 1 at the title, 2 in game.
  r.ready = game::plausible(client) && game::plausible(oplay_global(travel::kWorldAt)) && // 0x1470373d0: the world.
            game::plausible(oplay_global(travel::kTablesAt));                             // 0x1470373b0: the tables.
  const uintptr_t ui = r.ready ? at<uintptr_t>(client + online_play::kUi) : 0; // +0x48: SB's UI manager.
  const uintptr_t queue = game::plausible(ui) ? at<uintptr_t>(ui + online_play::kUiQueue) : 0; // +0xa0: its queue.
  r.ready = r.ready && game::plausible(queue);
  if (r.ready) {
    r.phase = at<int32_t>(client + travel::kPhase);               // +0xb9c: SetEnterGameFlowState's, 0xe playing.
    r.warp = at<uint8_t>(client + travel::kWarp);                 // +0xa20: a warp is written.
    r.reload = at<uint8_t>(client + slot::kReloading);            // +0x2f9c: SB's in-game reload under way.
    r.menu = at<int32_t>(ui + online_play::kUiAsked) != 0;        // +0xc0: a waiting request (0x141fcaa50's test).
    r.screen = at<uintptr_t>(queue + online_play::kUiShown) != 0; // +0x28: the screen the queue shows.
    const uintptr_t photo = oplay_global(fight::kPhotoMode); // 0x147037440: read from its global, never made.
    r.photo = game::plausible(photo) && at<uint8_t>(photo + fight::kPhotoActive) != 0; // +0x38: on, the selfie too.
    r.cutscene = theater_was.plays || theater_faulted; // theater_game.inc's last read, or its fault.
  }
  if (online_play::asks_may_pause(r)) // 0x141cd5e20 (client, 0), as 0x141fcaa50 asks it: 1 for yes. Asked last.
    r.may_pause = game_function<PlayMayPause>(online_play::kMayPause)(reinterpret_cast<void *>(client), 0) == 1;
  return online_play::kick_guard(r);
}
// The card's pause tag added (on) or removed through SB's pause-tag function 0x1422b07b0 (freeze_game_shared.inc's
// kPauseTag), its FName made once with MakeName 0x14293dde0. false (nothing done) while SB's tag registry or the player
// controller is not made: SB's function would do nothing then.
bool oplay_card_tag(bool on) {
  if (!oplay_card_name) {
    const NameView name{online_play::kCardTag, uint32_t(std::size(online_play::kCardTag) - 1), false};
    game_function<MakeName>(kMakeName)(&oplay_card_name, &name, 1, 0); // 1: FNAME_Add.
    if (!oplay_card_name)                                              // "None": never a tag of ours.
      return false;
  }
  FreezeGame g; // Its ready(): SB's tag registry (globals block +0) and the player controller 0x142321ee0.
  if (!g.ready())
    return false;
  game_function<PauseTag>(kPauseTag)(on, &oplay_card_name, true); // 0x1422b07b0 (add, &tag, notify), as GameMenu's.
  oplay_card_held = on;
  return true;
}
// The kick's guard and, once it passes, the card's pause in this frame: none once the tag is in SB's set. Out of line
// for the __try.
__declspec(noinline) online_play::Why oplay_kick_hold(bool online) {
  uintptr_t client = 0;
  const online_play::Why why = oplay_kick_reads(online, client);
  if (why != online_play::Why::none)
    return why;
  return oplay_card_tag(true) ? online_play::Why::none : online_play::Why::client; // client: wait for the registry.
}
// The kick's guard again and, once it passes, SB's return to the title, in this frame. Out of line for the __try.
__declspec(noinline) online_play::Why oplay_kick_call(bool online) {
  uintptr_t client = 0;
  const online_play::Why why = oplay_kick_reads(online, client);
  if (why != online_play::Why::none)
    return why;
  // 0x141cda420 (client, 1, -1.0f), as the game menu's Quit to Title.
  game_function<PlayReturn>(online_play::kReturn)(reinterpret_cast<void *>(client), true, online_play::kReturnTime);
  return online_play::Why::none;
}
// The card's end: its pause tag out of SB's set, the dim's entry given lifetime 0 (play.h's end_dim) so SB's loading
// controller ends it with its end fade. Out of line for the __try.
__declspec(noinline) void oplay_card_release() {
  if (oplay_card_held)
    oplay_card_tag(false);
  uint32_t guid[4];
  std::memcpy(guid, oplay_dim, sizeof guid);
  std::memset(oplay_dim, 0, sizeof oplay_dim);
  if (!(guid[0] | guid[1] | guid[2] | guid[3]))
    return;
  const uintptr_t m = oplay_global(online_play::kUiManager); // 0x1470375a8: the UI manager, never made here.
  if (!game::plausible(m))
    return;
  const uintptr_t list = at<uintptr_t>(m + online_play::kAutoList); // +0x3b0: the auto list, +0x3b8 its count.
  if (game::plausible(list))
    online_play::end_dim(reinterpret_cast<uint8_t *>(list), at<int32_t>(m + online_play::kAutoCount), guid);
}
// The held kick at this frame. Waiting: its guard; once it passes the card's pause (stage shown). Shown: the card's
// button or kCardSafetyMs, then the guard and SB's return, the card's end in the same frame. A guard that waits then
// holds the return alone (no second card), as the kick did before the card. Held to the next frame while the guard
// waits (online_play::waits) and kKickWaitMs has not passed since it was taken. sbo off ends it with no call, the
// card's end made. The first fault makes the card's end once more, apart, its tag removed even if not seen added.
void oplay_kick_step() {
  online_play::Answer a;
  a.asks = oplay_kick_held.asks, a.op = online_play::Op::kick, a.why = online_play::Why::off;
  const uint64_t now = GetTickCount64();
  bool shown = oplay_shown_ms != 0;
  if (!blocked) {
    a.why = online_play::Why::fault; // What a fault leaves.
    const bool online = oplay_kick_held.online && oplay_online; // Online at the ask and at the last pass.
    __try {
      if (!shown && oplay_card_done) {
        a.why = oplay_kick_call(online);
      } else if (!shown) {
        a.why = oplay_kick_hold(online);
        if (a.why == online_play::Why::none)
          oplay_shown_ms = now ? now : 1, shown = true;
      } else if (online_play::hold_ends(oplay_kick_pressed == oplay_kick_held.asks, oplay_shown_ms, now)) {
        a.why = oplay_kick_call(online);
        oplay_card_release();
        shown = false, oplay_shown_ms = 0, oplay_card_done = true;
      }
    } __except (fault_filter(GetExceptionInformation(), oplay_fault_code, oplay_fault_rva, oplay_fault_address)) {
      oplay_faulted = true;
    }
    oplay_hold = uint8_t(shown ? online_play::Hold::shown : online_play::Hold::wait);
    if (!oplay_faulted &&
        (shown || (a.why != online_play::Why::none && !online_play::kick_done(a.why, oplay_kick_since, now))))
      return;
    if (oplay_faulted && oplay_card_name && !oplay_card_done) // A fault inside the add may come after it.
      oplay_card_held = true;
  }
  if (oplay_shown_ms || oplay_card_held) { // sbo off or a fault while the card shows: its end, no return.
    __try {
      oplay_card_release();
    } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
    }
  }
  oplay_shown_ms = 0, oplay_card_held = false, oplay_card_done = false;
  oplay_hold = uint8_t(online_play::Hold::none);
  oplay_kick_held.asks = 0;
  oplay_kick_done = online_play::pack(a);
}
// Each frame on the pinned build until the latch, before sbo off, after it only for a request or a kick not taken yet
// (the worker hands over only the list after sbo off) or a held kick, which sbo off ends: a request not taken yet runs
// once.
bool oplay_waiting() {
  return oplay_asked.load() != oplay_taken || oplay_kick_asked.load() != oplay_kick_taken || oplay_kick_held.asks;
}
void oplay_tick() {
  online_play::Ask ask, kick;
  if (!oplay_m.try_lock())
    return;
  ask = oplay_ask, kick = oplay_kick;
  const bool fresh = kick.asks != oplay_kick_taken;
  if (fresh) // A new kick's card has no dim yet.
    std::memset(oplay_dim_ask, 0, sizeof oplay_dim_ask);
  else if (oplay_dim_ask[0] | oplay_dim_ask[1] | oplay_dim_ask[2] | oplay_dim_ask[3])
    std::memcpy(oplay_dim, oplay_dim_ask, sizeof oplay_dim), std::memset(oplay_dim_ask, 0, sizeof oplay_dim_ask);
  oplay_m.unlock();
  if (fresh)
    std::memset(oplay_dim, 0, sizeof oplay_dim);
  if (fresh) { // A kick's return: held from this frame (the worker asks none while one is held).
    oplay_kick_taken = kick.asks, oplay_kick_held = kick, oplay_kick_since = GetTickCount64();
    oplay_shown_ms = 0, oplay_card_done = false;
    oplay_hold = uint8_t(online_play::Hold::wait);
  }
  if (oplay_kick_held.asks)
    oplay_kick_step();
  if (oplay_faulted || ask.asks == oplay_taken)
    return;
  oplay_taken = ask.asks;
  online_play::Answer a;
  a.asks = ask.asks, a.op = ask.op, a.why = online_play::Why::fault; // What a fault leaves.
  __try {
    a.why = oplay_reload(ask);
  } __except (fault_filter(GetExceptionInformation(), oplay_fault_code, oplay_fault_rva, oplay_fault_address)) {
    oplay_faulted = true;
  }
  oplay_done = online_play::pack(a);
}
} // namespace
} // namespace sbo::pose
