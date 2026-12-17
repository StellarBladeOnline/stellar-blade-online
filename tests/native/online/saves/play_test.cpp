// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online save's reload from the Online map (online/saves/play.h): one case for each guard in its order, the answer
// word both ways and the log lines. The kick's return to the title: its guard in order, what waits and what ends its
// hold, the give-up after kKickWaitMs and its lines.
#include "online/saves/play.h"

#include <cassert>
#include <cstdio>

namespace op = sbo::online_play;

int main() {
  op::Reads r;
  r.ready = true, r.online = true, r.slot = 0, r.flow = sbo::travel::kInGame, r.phase = sbo::travel::kPlaying;
  r.zone = 0x1234;
  assert(op::guard(r, 0x1234) == op::Why::none);
  // Each guard, the ones before it passing.
  const struct {
    void (*set)(op::Reads &);
    op::Why why;
  } kCases[] = {
      {[](op::Reads &x) { x.ready = false; }, op::Why::client},
      {[](op::Reads &x) { x.zone = 0x99; }, op::Why::zone},
      {[](op::Reads &x) { x.online = false; }, op::Why::online},
      {[](op::Reads &x) { x.slot = -1; }, op::Why::slot},
      {[](op::Reads &x) { x.slot = sbo::slot::kSlots; }, op::Why::slot},
      {[](op::Reads &x) { x.flow = 1; }, op::Why::flow},
      {[](op::Reads &x) { x.phase = 1; }, op::Why::phase},
      {[](op::Reads &x) { x.warp = 1; }, op::Why::warp},
      {[](op::Reads &x) { x.reload = 1; }, op::Why::reload},
      {[](op::Reads &x) { x.source_a = 1; }, op::Why::source},
      {[](op::Reads &x) { x.source_b = 1; }, op::Why::source},
  };
  for (const auto &c : kCases) {
    op::Reads x = r;
    c.set(x);
    assert(op::guard(x, 0x1234) == c.why);
  }
  assert(op::guard(r, 0) == op::Why::zone); // No zone asked: never the client's None.
  // The answer word, both ways.
  op::Answer a;
  a.asks = 7, a.why = op::Why::source;
  const op::Answer b = op::unpack(op::pack(a));
  assert(b.asks == 7 && b.why == op::Why::source);
  assert(op::describe(b) == "online play: reload refused source");
  a.why = op::Why::none;
  assert(op::describe(a) == "online play: SB's reload of StellarBladeOnln00.sav started");
  assert(std::string(op::why_word(op::Why::game)) == "game" && std::string(op::why_word(op::Why(200))) == "?");
  assert(std::string(op::why_word(op::Why::kept)) == "kept");
  // The list's guard: at the title only, with no load, no reload and a list SB read at StartLobby.
  op::Reads t;
  t.ready = true, t.flow = op::kTitleFlow;
  assert(op::list_guard(t) == op::Why::none);
  const struct {
    void (*set)(op::Reads &);
    op::Why why;
  } kList[] = {
      {[](op::Reads &x) { x.ready = false; }, op::Why::client},
      {[](op::Reads &x) { x.flow = sbo::travel::kInGame; }, op::Why::title},
      {[](op::Reads &x) { x.load = 2; }, op::Why::load},
      {[](op::Reads &x) { x.reload = 1; }, op::Why::reload},
      {[](op::Reads &x) { x.kept = 1; }, op::Why::kept},
  };
  for (const auto &c : kList) {
    op::Reads x = t;
    c.set(x);
    assert(op::list_guard(x) == c.why);
  }
  // The op rides in the answer word and names its line.
  a.asks = 9, a.op = op::Op::title, a.why = op::Why::zone;
  const op::Answer back = op::unpack(op::pack(a));
  assert(back.asks == 9 && back.op == op::Op::title && back.why == op::Why::zone);
  assert(op::describe(back) == "online back: return refused zone");
  a.op = op::Op::list, a.why = op::Why::none;
  assert(op::describe(a).rfind("online home: SB read the title's slot list again", 0) == 0);
  a.why = op::Why::kept;
  assert(op::describe(a) == "online home: slot list not read again: kept");
  // The kick's guard: the Online save only, from any zone, while SB's game menu would offer Quit to Title.
  op::Reads k;
  k.ready = true, k.online = true, k.flow = sbo::travel::kInGame, k.phase = sbo::travel::kPlaying, k.may_pause = true;
  assert(op::kick_guard(k) == op::Why::none);
  const struct {
    void (*set)(op::Reads &);
    op::Why why;
  } kKick[] = {
      {[](op::Reads &x) { x.ready = false; }, op::Why::client},
      {[](op::Reads &x) { x.online = false; }, op::Why::online},
      {[](op::Reads &x) { x.flow = op::kTitleFlow; }, op::Why::at_title},
      {[](op::Reads &x) { x.flow = 0; }, op::Why::flow},
      {[](op::Reads &x) { x.phase = 1; }, op::Why::phase},
      {[](op::Reads &x) { x.warp = 1; }, op::Why::warp},
      {[](op::Reads &x) { x.reload = 1; }, op::Why::reload},
      {[](op::Reads &x) { x.menu = true; }, op::Why::menu},
      {[](op::Reads &x) { x.screen = true; }, op::Why::screen},
      {[](op::Reads &x) { x.photo = true; }, op::Why::photo},
      {[](op::Reads &x) { x.cutscene = true; }, op::Why::cutscene},
      {[](op::Reads &x) { x.may_pause = false; }, op::Why::pause},
  };
  for (const auto &c : kKick) {
    op::Reads x = k;
    c.set(x);
    assert(op::kick_guard(x) == c.why);
  }
  // Off the Online save or at the title the hold ends before any answer that waits: the save name that went back at
  // the title, or the title's flow, ends it even when the UI reads fail.
  {
    op::Reads x = k;
    x.online = false, x.ready = false, x.may_pause = false, x.cutscene = true, x.flow = 0;
    assert(op::kick_guard(x) == op::Why::online && op::kick_done(op::Why::online, 1000, 1000));
    x.online = true, x.flow = op::kTitleFlow;
    assert(op::kick_guard(x) == op::Why::at_title && op::kick_done(op::Why::at_title, 1000, 1000));
  }
  // SB's may-pause check runs only where every other guard passes: never in a load frame, an unload, a warp, a
  // reload, a menu, a screen, photo mode or a cutscene.
  {
    op::Reads x = k;
    x.may_pause = false;
    assert(op::asks_may_pause(x));
    for (const auto &c : kKick) {
      op::Reads y = x;
      c.set(y);
      assert(op::asks_may_pause(y) == (c.why == op::Why::pause));
    }
  }
  op::Reads any = k; // No zone test: SBO Xion, the Outlands, Matrix XIII. No slot or source test either.
  any.zone = 0x99, any.slot = -1, any.source_a = 1;
  assert(op::kick_guard(any) == op::Why::none);
  // What waits and what ends the kick's hold, then the give-up after kKickWaitMs.
  for (op::Why w : {op::Why::client, op::Why::flow, op::Why::phase, op::Why::warp, op::Why::reload, op::Why::menu,
                    op::Why::screen, op::Why::photo, op::Why::cutscene, op::Why::pause})
    assert(op::waits(w) && !op::kick_done(w, 1000, 1000 + op::kKickWaitMs - 1) &&
           op::kick_done(w, 1000, 1000 + op::kKickWaitMs));
  for (op::Why w : {op::Why::none, op::Why::online, op::Why::at_title, op::Why::off, op::Why::build, op::Why::fault})
    assert(!op::waits(w) && op::kick_done(w, 1000, 1000));
  assert(op::kKickWaitMs == 300000);
  // The kick's log lines.
  a.asks = 11, a.op = op::Op::kick, a.why = op::Why::none;
  const op::Answer kicked = op::unpack(op::pack(a));
  assert(kicked.asks == 11 && kicked.op == op::Op::kick);
  assert(op::describe(kicked) == "online kick: SB's return to the title started");
  a.why = op::Why::online;
  assert(op::describe(a) == "online kick: no return to the title: online");
  a.why = op::Why::cutscene;
  assert(op::describe(a) == "online kick: no return to the title after 300 s: cutscene");
  assert(std::string(op::why_word(op::Why::pause)) == "pause");
  std::printf("online_play_test ok\n");
  return 0;
}
