// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The closet's hold on SB's Equipment and Hair Salon input (closet/equip_hold.h), checked on the build machine (no
// Windows): the verdict for each hold level and action, sbo off passing everything, the action from the event's FName
// and the pinned slots, functions and FName globals of build 26123051.
#include "closet/equip_hold.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <limits>

using namespace sbo::equip_hold;

int main() {
  const Action actions[] = {Action::game_menu, Action::left_trigger, Action::right_trigger, Action::cancel,
                            Action::confirm,   Action::face_top,     Action::other};
  const Hold holds[] = {Hold::off, Hold::all, Hold::camera, Hold::pick};
  // all: every action but the pause key is kept from SB.
  assert(decide(Hold::all, true, Action::other) == Verdict::held);
  assert(decide(Hold::all, true, Action::cancel) == Verdict::held);
  assert(decide(Hold::all, true, Action::left_trigger) == Verdict::held);
  assert(decide(Hold::all, true, Action::game_menu) == Verdict::pass);
  // camera: the two triggers and Cancel are kept, the rest (Confirm among them) reaches SB.
  assert(decide(Hold::camera, true, Action::cancel) == Verdict::held);
  assert(decide(Hold::camera, true, Action::left_trigger) == Verdict::held);
  assert(decide(Hold::camera, true, Action::right_trigger) == Verdict::held);
  assert(decide(Hold::camera, true, Action::other) == Verdict::pass);
  assert(decide(Hold::camera, true, Action::game_menu) == Verdict::pass);
  assert(decide(Hold::camera, true, Action::confirm) == Verdict::pass);
  // pick (our row or tile under the cursor): Confirm and the triggers are kept, Cancel reaches SB (its Back).
  assert(decide(Hold::pick, true, Action::confirm) == Verdict::held);
  assert(decide(Hold::pick, true, Action::left_trigger) == Verdict::held);
  assert(decide(Hold::pick, true, Action::right_trigger) == Verdict::held);
  assert(decide(Hold::pick, true, Action::cancel) == Verdict::pass);
  assert(decide(Hold::pick, true, Action::other) == Verdict::pass);
  assert(decide(Hold::pick, true, Action::game_menu) == Verdict::pass);
  static_assert(static_cast<int>(Hold::pick) == 3);
  // pick on SB's own list (the Equipment logic, sb_pages): the triggers reach SB, which pages its list with our rows in
  // it. None is counted, so no press acts twice. Confirm stays kept. The other levels are the same on both logics.
  assert(decide(Hold::pick, true, Action::left_trigger, true) == Verdict::pass);
  assert(decide(Hold::pick, true, Action::right_trigger, true) == Verdict::pass);
  assert(decide(Hold::pick, true, Action::confirm, true) == Verdict::held);
  assert(decide(Hold::pick, true, Action::cancel, true) == Verdict::pass);
  assert(page_dir(decide(Hold::pick, true, Action::left_trigger, true), Action::left_trigger, 0) == 0);
  assert(page_dir(decide(Hold::pick, true, Action::right_trigger, true), Action::right_trigger, 0) == 0);
  for (Hold h : {Hold::off, Hold::all, Hold::camera})
    for (Action a : actions)
      assert(decide(h, true, a, true) == decide(h, true, a));
  // off: everything reaches SB.
  for (Action a : actions)
    assert(decide(Hold::off, true, a) == Verdict::pass);
  // sbo_off_passes_everything
  for (Hold h : holds)
    for (Action a : actions)
      assert(decide(h, false, a) == Verdict::pass);
  // A level Lua never sends (a stray byte) passes.
  assert(decide(static_cast<Hold>(7), true, Action::other) == Verdict::pass);

  // to_action_maps_the_four_globals: the event's FName against UI_GameMenu, UI_LeftTrigger, UI_RightTrigger and the
  // Cancel name SB builds for the call; any other name, and NAME_None (0) before SB filled a global, is other.
  const Names n{0x11, 0x22, 0x33, 0x44, 0x66, 0x77};
  assert(to_action(0x77, n) == Action::face_top);
  assert(to_action(0x11, n) == Action::game_menu);
  assert(to_action(0x22, n) == Action::left_trigger);
  assert(to_action(0x33, n) == Action::right_trigger);
  assert(to_action(0x44, n) == Action::cancel);
  assert(to_action(0x66, n) == Action::confirm);
  assert(to_action(0x55, n) == Action::other);
  assert(to_action(0, Names{0, 0, 0, 0, 0, 0}) == Action::other);

  // the_top_hold_keeps_the_sort: with the closet's own sort on, SB's UI_FaceButton_Top is kept at any level and only
  // while coop is on; off, the levels decide (no level keeps it but all).
  for (Hold h : holds) {
    assert(keeps_top(true, true, Action::face_top));
    assert(!keeps_top(true, false, Action::face_top));
    assert(!keeps_top(false, true, Action::face_top));
    for (Action a : actions)
      if (a != Action::face_top)
        assert(!keeps_top(true, true, a));
    (void)h;
  }
  assert(decide(Hold::pick, true, Action::face_top) == Verdict::pass);
  assert(decide(Hold::all, true, Action::face_top) == Verdict::held);
  // Its presses: 16 a read at most, the rest at the next, drop forgets them.
  TopPresses t;
  t.add(); // The hold off: not counted.
  assert(t.read() == 0);
  t.hold(true);
  for (int i = 0; i < 20; ++i)
    t.add();
  assert(t.read() == 16 && t.read() == 4 && t.read() == 0);
  t.add();
  t.drop();
  assert(t.read() == 0);
  // Turning the hold on again drops a count kept from before (the press that opened Custom never reaches Lua).
  t.add();
  t.hold(true);
  assert(t.read() == 0);
  t.add();
  t.hold(false);
  t.add();
  assert(t.read() == 0);

  // The page presses (the closet's Custom list: SB's L2 and R2 page jumps kept by level all reach Lua): a held trigger
  // press counts, -1 L2 (UI_LeftTrigger, FUN_141db73d0: SB's page up) and +1 R2 (UI_RightTrigger, FUN_141db74f0: page
  // down). A passed action, a release (phase not 0) or another action counts nothing.
  assert(page_dir(Verdict::held, Action::left_trigger, 0) == -1);
  assert(page_dir(Verdict::held, Action::right_trigger, 0) == 1);
  assert(page_dir(Verdict::held, Action::left_trigger, 1) == 0);
  assert(page_dir(Verdict::pass, Action::right_trigger, 0) == 0);
  for (Action a : {Action::cancel, Action::confirm, Action::face_top, Action::other, Action::game_menu})
    assert(page_dir(Verdict::held, a, 0) == 0);
  assert(page_dir(decide(Hold::all, true, Action::left_trigger), Action::left_trigger, 0) == -1);
  // Read as up + 17 * down, 16 each at most, the rest kept; counted only while on; hold drops the count.
  PagePresses pg;
  pg.add(-1); // Off: not counted.
  assert(pg.read() == 0);
  pg.hold(true);
  pg.add(-1);
  pg.add(-1);
  pg.add(1);
  pg.add(0);
  assert(pg.read() == 2 + 17 * 1 && pg.read() == 0);
  // The keys 1 (L2) and 3 (R2) from the game window's messages: a first WM_KEYDOWN counts, a held key's repeats (lParam
  // bit 30) and other keys do not. Counted only at level all, where one of our lists or pages may be up.
  constexpr int64_t kRepeat = int64_t{1} << 30;
  assert(page_key(Hold::all, '1', 0) == -1 && page_key(Hold::all, '3', 0) == 1);
  assert(page_key(Hold::all, '1', kRepeat) == 0 && page_key(Hold::all, '3', kRepeat | 1) == 0);
  assert(page_key(Hold::all, '2', 0) == 0 && page_key(Hold::all, 0x26, 0) == 0);
  for (Hold h : {Hold::off, Hold::camera, Hold::pick})
    assert(page_key(h, '1', 0) == 0 && page_key(h, '3', 0) == 0);
  // Over SB's grid (state 1) no trigger event follows the key: it counts by itself. Over SB's open list (state 2) SB's
  // own event of the same press follows: one press. The pad's event has no key before it: it counts.
  constexpr uint64_t kSecond = 1000000;
  PagePresses pk;
  pk.key(-1, kSecond); // Off: not counted.
  assert(pk.read() == 0);
  pk.hold(true);
  pk.key(-1, kSecond);
  assert(pk.read() == 1);
  pk.key(1, 3 * kSecond);
  pk.event(1, 3 * kSecond + 16000); // The key's own event, a frame later.
  assert(pk.read() == 17);
  pk.event(1, 3 * kSecond + 20000); // The pad.
  assert(pk.read() == 17);
  // The event after the count was read, and two fast presses whose events come together: once each.
  pk.key(-1, 5 * kSecond);
  assert(pk.read() == 1);
  pk.key(-1, 5 * kSecond + 100000);
  pk.event(-1, 5 * kSecond + 110000);
  pk.event(-1, 5 * kSecond + 110000);
  assert(pk.read() == 1 && pk.read() == 0);
  // A key whose event never came pairs with no later press of the pad; the other direction neither.
  pk.key(-1, 8 * kSecond);
  assert(pk.read() == 1);
  pk.event(1, 8 * kSecond + 1000);
  assert(pk.read() == 17);
  pk.event(-1, 8 * kSecond + kKeyPairUs + 1);
  assert(pk.read() == 1);
  // A level change forgets the key too.
  pk.key(-1, 9 * kSecond);
  pk.hold(true);
  pk.event(-1, 9 * kSecond + 1000);
  assert(pk.read() == 1);
  for (int i = 0; i < 20; ++i)
    pg.add(1);
  assert(pg.read() == 17 * 16 && pg.read() == 17 * 4 && pg.read() == 0);
  pg.add(-1);
  pg.hold(true);
  assert(pg.read() == 0);
  pg.add(1);
  pg.hold(false);
  pg.add(1);
  assert(pg.read() == 0);

  // the_salon_slot_uses_the_same_decide: both hooks are one table of {slot, input}, each slot SB's logic's vtable
  // slot 14, and each hook asks decide (equip_hold_game.inc). The equip logic's vtable 0x145c28570 (FUN_14bd2af00
  // writes it), its slot 14 holding FUN_141db2c60; the Hair Salon logic's vtable 0x145c31e78 (FUN_141e23350 writes
  // it), its slot 14 holding FUN_141e25f10.
  static_assert(kSlots.size() == 2);
  static_assert(kEquipVtable == 0x145c28570 && kSalonVtable == 0x145c31e78);
  static_assert(kSlots[0].slot == kEquipVtable + 14 * 8 && kSlots[0].slot == 0x145c285e0);
  static_assert(kSlots[0].input == 0x141db2c60);
  static_assert(kSlots[1].slot == kSalonVtable + 14 * 8 && kSlots[1].slot == 0x145c31ee8);
  static_assert(kSlots[1].input == 0x141e25f10);
  static_assert(kGameMenu == 0x146f52f38 && kLeftTrigger == 0x146f52ee8 && kRightTrigger == 0x146f52ef0);
  static_assert(kCancelName == 0x1424fb070 && kConfirmName == 0x1424fafc0 && kEventName == 0x28);
  static_assert(kFaceTop == 0x146f52eb8 && kEventPhase == 0x30);

  // the_stick_hold_pauses_sbs_right_stick: in the closet camera mode SB's studio rotate and zoom axes are zeroed just
  // before SB's Equipment tick reads them, only while coop is on. The tick is the Equipment logic's vtable slot 9
  // (0x145c285b8, FUN_141db2960, which calls FUN_141dbe790); the axes are the input singleton's floats +0x410
  // (UI_RightStick_XAxis, FUN_142500bc0) and +0x414 (UI_RightStick_YAxis, FUN_142500c00); the singleton is
  // DAT_1470375a8 (FUN_1421343b0 makes it, 0x588 bytes).
  assert(pauses_sticks(true, true));
  assert(!pauses_sticks(true, false));
  assert(!pauses_sticks(false, true));
  static_assert(kEquipTick.slot == kEquipVtable + 9 * 8 && kEquipTick.slot == 0x145c285b8);
  static_assert(kEquipTick.input == 0x141db2960);
  static_assert(kInputSingleton == 0x1470375a8 && kRightStickX == 0x410 && kRightStickY == 0x414);
  static_assert(kInputSingletonSize == 0x588);
  alignas(8) unsigned char singleton[kInputSingletonSize];
  for (unsigned char &b : singleton)
    b = 0xab;
  const float rx = 0.75f, ry = -0.5f;
  std::memcpy(singleton + kRightStickX, &rx, sizeof rx);
  std::memcpy(singleton + kRightStickY, &ry, sizeof ry);
  zero_sticks(singleton);
  float got[2] = {1, 1};
  std::memcpy(got, singleton + kRightStickX, sizeof got);
  assert(got[0] == 0.f && got[1] == 0.f);
  assert(singleton[kRightStickX - 1] == 0xab && singleton[kRightStickY + 4] == 0xab); // Nothing else written.
  zero_sticks(nullptr);                                                             // No singleton yet: nothing.

  // back_on_the_custom_list_closes_sbs_list: SB's own Cancel of state 2 (LAB_141db7280), asked by Lua, acted on at the
  // next Equipment tick: only in state 2, never while the delay +0x240 runs or input is off (+0x340), dropped after
  // sbo off, in another state or after kCloseWaitUs.
  static_assert(kSetState == 0x141db5360 && kState == 0x1e8 && kStateDelay == 0x240 && kInputOff == 0x340);
  static_assert(kGridState == 1 && kListState == 2);
  assert(close_verdict(true, 0, kListState, 0.f, false) == Close::act);
  assert(close_verdict(true, 1000, kListState, -0.01f, false) == Close::act);
  assert(close_verdict(true, 0, kListState, 0.2f, false) == Close::wait);
  assert(close_verdict(true, 0, kListState, std::numeric_limits<float>::quiet_NaN(), false) == Close::wait);
  assert(close_verdict(true, 0, kListState, 0.f, true) == Close::wait);
  assert(close_verdict(true, 0, kGridState, 0.f, false) == Close::drop);
  assert(close_verdict(true, 0, 0, 0.f, false) == Close::drop);
  assert(close_verdict(false, 0, kListState, 0.f, false) == Close::drop);
  assert(close_verdict(true, kCloseWaitUs + 1, kListState, 0.2f, false) == Close::drop);
  assert(close_verdict(true, kCloseWaitUs, kListState, 0.f, false) == Close::act);
  std::puts("closet_equip_hold_test: ok");
  return 0;
}
