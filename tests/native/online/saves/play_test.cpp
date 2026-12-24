// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online save's reload from the Online map (online/saves/play.h): one case for each guard in its order, the answer
// word both ways and the log lines. The guard's reads on the worker: each field from its place in a fake client, client
// when one cannot be read. The kick's return to the title: its guard in order, what waits and what ends its hold, the
// give-up after kKickWaitMs and its lines. The sanction card's hold: its stage words, its end at the button or after
// kCardSafetyMs, the dim's entry ended by its FGuid in SB's auto list. The held kick's step over a fake SB: the wait,
// the card's pause, its end at the button or the timeout, the return after it with its own wait, the tag tried again
// while it cannot go out, sbo off, a kick with no card, the card's end after a fault, the requests that wait.
#include "online/saves/play.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <string>

namespace op = sbo::online_play;

namespace {
// SB as the held kick's step meets it: the kick's guard answer, whether SB's tag registry and the player controller are
// made (the tag goes in or out), the tag in SB's set and the calls made.
struct Fake {
  op::Why guard = op::Why::none;
  bool ready = true, tag = false;
  int holds = 0, calls = 0, releases = 0;
  op::Why hold(bool) {
    ++holds;
    if (guard != op::Why::none)
      return guard;
    if (!ready)
      return op::Why::client;
    tag = true;
    return op::Why::none;
  }
  op::Why call(bool) { return ++calls, guard; }
  bool release() {
    ++releases;
    if (ready)
      tag = false;
    return ready;
  }
};
// One frame: whether the hold goes on, its answer in why.
bool frame(op::Held &h, Fake &g, uint64_t now, op::Why &why, bool pressed = false, bool off = false) {
  return op::step(h, g, off, true, pressed, now, why);
}

// The held kick's step, each way through it.
void held_kick() {
  op::Why why = op::Why::fault;
  // Wait while the guard waits, then the card's pause: shown, the tag in SB's set, no return before the button.
  {
    op::Held h = op::taken(true, 1000);
    assert(h.since == 1000 && !h.shown && !h.tag && !h.done);
    Fake g;
    g.guard = op::Why::menu;
    assert(frame(h, g, 2000, why) && why == op::Why::menu && !h.shown && op::stage(true, h) == op::Hold::wait);
    g.ready = false, g.guard = op::Why::none; // SB's registry or controller missing: the hold waits.
    assert(frame(h, g, 3000, why) && why == op::Why::client && !h.shown && !g.tag);
    g.ready = true;
    assert(frame(h, g, 4000, why) && h.shown == 4000 && h.tag && g.tag && op::stage(true, h) == op::Hold::shown);
    assert(frame(h, g, 4000 + op::kCardSafetyMs - 1, why) && g.calls == 0 && g.tag);
    // The button: the tag out first, then SB's return in the same frame; the hold ends with its answer.
    assert(!frame(h, g, 5000, why, true) && why == op::Why::none && !g.tag && !h.tag && g.calls == 1);
    assert(op::stage(false, h) == op::Hold::none);
  }
  // kCardSafetyMs with no press returns anyway.
  {
    op::Held h = op::taken(true, 0);
    Fake g;
    assert(frame(h, g, 10, why) && h.shown == 10);
    assert(!frame(h, g, 10 + op::kCardSafetyMs, why) && why == op::Why::none && !g.tag && g.calls == 1);
  }
  // A press while the guard waits: the card ends, the return waits alone (no second card) with its own kKickWaitMs
  // counted from the card's end, not from the kick's ask.
  {
    op::Held h = op::taken(true, 0);
    Fake g;
    g.guard = op::Why::cutscene;
    assert(frame(h, g, 290000, why)); // The guard held the card 290 s.
    g.guard = op::Why::none;
    assert(frame(h, g, 290000, why) && h.shown);
    g.guard = op::Why::menu;
    assert(frame(h, g, 350000, why, true) && why == op::Why::menu && !g.tag && h.done && !h.shown);
    assert(op::stage(true, h) == op::Hold::wait);
    assert(frame(h, g, 350000 + op::kKickWaitMs - 1, why) && g.holds == 2 && g.calls == 2);
    assert(!frame(h, g, 350000 + op::kKickWaitMs, why) && why == op::Why::menu);
    g.guard = op::Why::none;
  }
  // The tag cannot go out (SB's registry or controller missing): the hold keeps it and tries each frame, with no
  // return, until it is out of SB's set.
  {
    op::Held h = op::taken(true, 0);
    Fake g;
    assert(frame(h, g, 10, why) && h.tag);
    g.ready = false;
    assert(frame(h, g, 20, why, true) && h.tag && g.tag && g.calls == 0 && op::stage(true, h) == op::Hold::wait);
    assert(frame(h, g, 30, why, true) && h.tag && g.releases == 2 && g.calls == 0);
    g.ready = true;
    assert(!frame(h, g, 40, why, true) && why == op::Why::none && !h.tag && !g.tag && g.calls == 1);
  }
  // sbo off: the card's end with no return, the tag tried again while it cannot go out; with no card, nothing.
  {
    op::Held h = op::taken(true, 0);
    Fake g;
    assert(frame(h, g, 10, why) && h.tag);
    g.ready = false;
    assert(frame(h, g, 20, why, false, true) && why == op::Why::off && h.tag && g.calls == 0);
    g.ready = true;
    assert(!frame(h, g, 30, why, false, true) && why == op::Why::off && !g.tag && g.calls == 0);
    op::Held w = op::taken(true, 0);
    Fake n;
    n.guard = op::Why::photo;
    assert(frame(w, n, 10, why) && !frame(w, n, 20, why, false, true) && why == op::Why::off && n.releases == 0);
  }
  // A kick with no card (a realm join refused for a ban: its card shows at the title): the return alone, no pause.
  {
    op::Held h = op::taken(false, 0);
    assert(h.done);
    Fake g;
    g.guard = op::Why::screen;
    assert(frame(h, g, 10, why) && why == op::Why::screen && g.holds == 0 && g.calls == 1 && !g.tag);
    assert(op::stage(true, h) == op::Hold::wait);
    g.guard = op::Why::none;
    assert(!frame(h, g, 20, why) && why == op::Why::none && g.holds == 0 && g.calls == 2);
  }
  // The guard's answers that end the hold end it at once, the card's stage never reached.
  {
    op::Held h = op::taken(true, 0);
    Fake g;
    g.guard = op::Why::at_title;
    assert(!frame(h, g, 10, why) && why == op::Why::at_title && !g.tag);
  }
  // After a fault: the card's end is made once more where the tag may be in SB's set, never for a return alone.
  {
    op::Held h = op::taken(true, 0);
    assert(op::fault_releases(h, true) && !op::fault_releases(h, false)); // A fault inside the tag's add.
    h.tag = true;
    assert(op::fault_releases(h, false));
    h = op::taken(false, 0);
    assert(!op::fault_releases(h, true));
  }
  // A reload, Back or list request waits while a kick is held: none runs under the card's pause.
  assert(op::takes(2, 1, false) && !op::takes(2, 1, true) && !op::takes(1, 1, false));
}

// The worker's reads of the guard, over a client of our own.
void worker_guard() {
  constexpr uint64_t kBase = 0x7ff600000000, kClient = 0x20000000000;
  std::string client(0x4000, '\0');
  const auto put = [&client](uint64_t at, auto v) { std::memcpy(&client[at], &v, sizeof v); };
  put(0x54, int32_t(3)), put(0xa00, int32_t(2)), put(0xb9c, int32_t(0xe));
  put(0x68, uint64_t(0x1234 | uint64_t(11) << 32)); // Zone_WLA_10.
  uint64_t hole = 0, no_global = 0;
  const auto read = [&](uint64_t at, void *out, size_t n) {
    if (at == hole)
      return false;
    if (at >= kClient && at + n <= kClient + client.size())
      return std::memcpy(out, &client[at - kClient], n), true;
    for (uint64_t global : {0x1470373f8, 0x1470373d0, 0x147037400})
      if (at == kBase + (global - 0x140000000) && n == 8) {
        const uint64_t p = global == no_global ? 0 : kClient;
        return std::memcpy(out, &p, n), true;
      }
    assert(!"a read elsewhere");
    return false;
  };
  const uint64_t zone = 0x1234 | uint64_t(11) << 32;
  const auto why = [&](bool online = true) { return op::guard(op::worker_reads(kBase, read, online), zone); };
  assert(why() == op::Why::none && why(false) == op::Why::online);
  assert(op::guard(op::worker_reads(kBase, read, true), 0x1234) == op::Why::zone); // The index without its number.
  const struct {
    uint64_t at;
    op::Why why;
  } kBytes[] = {{0x54, op::Why::slot},     {0xa00, op::Why::flow},     {0xb9c, op::Why::phase},
                {0xa20, op::Why::warp},    {0x2f9c, op::Why::reload},  {0x3fc8, op::Why::source},
                {0x2f9f, op::Why::source}, {0x68, op::Why::zone}};
  for (const auto &b : kBytes) {
    const char was = client[b.at];
    client[b.at] = 0x55;
    assert(why() == b.why);
    client[b.at] = was;
    hole = kClient + b.at;
    assert(why() == op::Why::client);
    hole = 0;
  }
  for (uint64_t global : {0x1470373f8, 0x1470373d0, 0x147037400}) {
    no_global = global;
    assert(why() == op::Why::client);
    no_global = 0;
  }
  assert(why() == op::Why::none);
}
} // namespace

int main() {
  worker_guard();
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
      {[](op::Reads &x) { x.cutscene = true; }, op::Why::cutscene},
  };
  for (const auto &c : kCases) {
    op::Reads x = r;
    c.set(x);
    assert(op::guard(x, 0x1234) == c.why);
  }
  for (const auto &c : kCases) { // SB's ending over: its paused film does not stop the reload, everything else does.
    op::Reads x = r;
    c.set(x), x.ended = true;
    assert(op::guard(x, 0x1234) == (c.why == op::Why::cutscene ? op::Why::none : c.why));
    x.cutscene = true;
    assert(op::guard(x, 0x1234) == (c.why == op::Why::cutscene ? op::Why::none : c.why));
  }
  assert(op::guard(r, 0) == op::Why::zone); // No zone asked: never the client's None.
  { // Zone_WLA_10 and Zone_WLA_20 share the index: the number in the upper half tells them apart.
    op::Reads x = r;
    x.zone = 0x1234 | uint64_t(11) << 32;
    assert(op::guard(x, x.zone) == op::Why::none);
    assert(op::guard(x, 0x1234) == op::Why::zone && op::guard(x, 0x1234 | uint64_t(21) << 32) == op::Why::zone);
  }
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
  // The card hold: its words, its end at the button or 120 s after it showed, never before.
  assert(std::string(op::hold_word(op::Hold::none)) == "none" && std::string(op::hold_word(op::Hold::wait)) == "wait" &&
         std::string(op::hold_word(op::Hold::shown)) == "shown");
  assert(op::kCardSafetyMs == 120000 && !op::hold_ends(false, 1000, 1000 + op::kCardSafetyMs - 1) &&
         op::hold_ends(false, 1000, 1000 + op::kCardSafetyMs) && op::hold_ends(true, 1000, 1000));
  assert(std::wstring(op::kCardTag) == L"SBOSanctionCard");
  // The dim's entry: lifetime 0 on the entry of its FGuid only (0x40 bytes each, FGuid at +0, lifetime at +0x14).
  {
    uint8_t list[3 * op::kEntry] = {};
    const uint32_t mine[4] = {1, 2, 3, 4}, other[4] = {1, 2, 3, 5};
    const float life = 130.0f;
    for (int i = 0; i < 3; ++i) {
      std::memcpy(list + i * op::kEntry, i == 1 ? mine : other, sizeof mine);
      std::memcpy(list + i * op::kEntry + op::kLife, &life, sizeof life);
    }
    assert(op::end_dim(list, 3, mine) == 1 && op::end_dim(list, 3, {9, 9, 9, 9}) == 0);
    float got[3];
    for (int i = 0; i < 3; ++i)
      std::memcpy(&got[i], list + i * op::kEntry + op::kLife, sizeof got[i]);
    assert(got[0] == life && got[1] == 0.0f && got[2] == life);
    assert(op::end_dim(list, -1, mine) == -1 && op::end_dim(list, op::kMaxEntries + 1, mine) == -1);
    assert(op::kEntry == 0x40 && op::kLife == 0x14 && op::kAutoList == 0x3b0 && op::kAutoCount == 0x3b8 &&
           op::kUiManager == 0x1470375a8);
  }
  held_kick();
  std::printf("online_play_test ok\n");
  return 0;
}
