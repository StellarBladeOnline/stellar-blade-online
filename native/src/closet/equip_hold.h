// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The closet's hold on SB's Equipment and Hair Salon input: while a closet row, tile, button or page is under the
// cursor, SB's Confirm and Cancel must reach only Lua (closet/equip/page.lua sets the level through sbo_equip_hold).
// The pause menu's GameMenu logic sees only Back on SB's pages (ui/pause_tab.h). Each page logic takes its UI actions
// through its own vtable slot 14, the slot the GameMenu logic uses for its input (ui/pause_tab.h's kSlot):
// - The Equipment logic (vtable 0x145c28570, written by its constructor FUN_14bd2af00) holds FUN_141db2c60 there. It
//   acts only when event+0x30 is 0 (a press) and compares event+0x28, an action FName, with seven names: Confirm and
//   Cancel (each built for the call by FUN_1424fafc0 and FUN_1424fb070, UI_FaceButton_Bottom or UI_FaceButton_Right as
//   the confirm button setting swaps them), DAT_146f52eb8, DAT_146f52ec8, UI_LeftTrigger DAT_146f52ee8,
//   UI_RightTrigger DAT_146f52ef0 and DAT_146f52f08. It then calls the shown state's handler for that name.
// - The Hair Salon logic (vtable 0x145c31e78, written by FUN_141e23350) holds FUN_141e25f10 there. It looks the
//   event's FName up in its own action maps (+0xd0, +0x170 on a tile with its +0x40 byte set), which FUN_141e234f0
//   fills with Cancel (Back), Confirm (Apply: press and hold), UI_LeftTrigger and UI_RightTrigger (the dyes).
//   The salon has no Apply name of its own: Apply is Confirm.
// The Nano Suit list's sort is UI_FaceButton_Top (DAT_146f52eb8, filled by FUN_14076e9d0): state 2's handler
// FUN_141db72a0 steps SB's sort (FUN_141dcda10: the next of the slot's sort modes, then the refill). While the closet's
// own Custom or Stock sort is on, Lua turns the top hold on: each press of it (event+0x30 0, as the dispatcher acts
// only then) is kept from SB and counted for Lua (TopPresses), at any level.
// The stick hold (the closet camera mode, where the right stick pans the studio): SB's studio turns and zooms from its
// input singleton's right stick floats, +0x410 (written by FUN_142500bc0, bound to UI_RightStick_XAxis by
// FUN_1425002f0) and +0x414 (FUN_142500c00, UI_RightStick_YAxis), read on a pad by FUN_141dbe790. Only the Equipment
// logic's tick, its vtable slot 9 FUN_141db2960, calls FUN_141dbe790. While the stick hold is on, a hook in slot 9
// writes both floats 0 and then runs SB's tick, so SB's read sees a still stick; the next axis event writes them again.
// The singleton is DAT_1470375a8, made by FUN_1421343b0 (0x588 bytes); the hook only reads the global, a null one is
// skipped. equip_hold_game.inc swaps both slots for one hook each, both asking decide below. Neither logic compares
// UI_GameMenu (the pause key), so passing it changes nothing in them. The mouse reaches neither slot: a list click goes
// through the list's own listeners (FUN_141df1220, FUN_141df12c0) and a salon tile through Blueprint events. The
// addresses are for Stellar Blade's Steam build 26123051. This part has no Windows call;
// tests/native/closet/equip_hold_test.cpp checks it.
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>

namespace sbo::equip_hold {

// Lua's level: SB gets every action, none but the pause key (a closet page where Lua takes Back), none of the two
// triggers and Cancel (the closet camera: SB's page keys and Back), or no Confirm (our row or tile under the cursor:
// SB's Back still leaves its list or the salon) and in the Hair Salon neither trigger (its dyes).
enum class Hold : uint8_t { off = 0, all = 1, camera = 2, pick = 3 };
enum class Action : uint8_t { game_menu, left_trigger, right_trigger, cancel, confirm, face_top, other };
enum class Verdict : uint8_t { pass, held };

// on: false after sbo off, when everything reaches SB. sb_pages: the call is the Equipment logic's, where the triggers
// page SB's own list (in the Hair Salon they are the dyes). There pick leaves them to SB: our rows are items of SB's
// ListView and SB's page jump reads that view only. FUN_1424dfbf0 (UI message 0x14 at 0x1424dfe13, 0x15 at 0x1424dfe4d)
// moves the selection by the step of FUN_142531160, the rows that fit the view, clamps it to the list's first or last
// row that is no blank (FUN_142530510) and scrolls it into view (FUN_142531880). So SB's step and selection rule hold
// on our rows too. A press acts once: nothing is counted for Lua.
constexpr Verdict decide(Hold h, bool on, Action a, bool sb_pages = false) {
  if (!on || a == Action::game_menu)
    return Verdict::pass;
  if (h == Hold::all)
    return Verdict::held;
  const bool trigger = a == Action::left_trigger || a == Action::right_trigger;
  if (h == Hold::camera && (trigger || a == Action::cancel))
    return Verdict::held;
  if (h == Hold::pick && ((trigger && !sb_pages) || a == Action::confirm))
    return Verdict::held;
  return Verdict::pass;
}

// The top hold (the closet's own sort on): UI_FaceButton_Top kept from SB whatever the level, until sbo off.
constexpr bool keeps_top(bool top, bool on, Action a) { return on && top && a == Action::face_top; }

// The top hold's presses for Lua: at most kTopRead a read, the rest kept for the next one. Counted only while the hold
// is on; turning it on or off drops the count, so a press from before the hold (the one that opened Custom) never
// reaches Lua.
constexpr int kTopRead = 16;
struct TopPresses {
  int n = 0;
  bool on = false;
  void hold(bool v) {
    on = v;
    n = 0;
  }
  void add() {
    if (on && n < 1000)
      ++n;
  }
  int read() {
    const int r = n < kTopRead ? n : kTopRead;
    n -= r;
    return r;
  }
  void drop() { n = 0; }
};

// The page presses: on the closet's own lists (the Custom sort, a region page: level all) SB's L2 and R2 page jumps
// are kept from SB, as SB's own would page its hidden list. State 2 of the Equipment logic binds UI_LeftTrigger to
// FUN_141db73d0 and UI_RightTrigger to FUN_141db74f0 (FUN_141db0f80); they send SB's list the UI message 0x14
// (FUN_141fd2c40, page up) and 0x15 (FUN_141fd2d60, page down). A kept trigger press (phase 0, as the dispatcher acts
// only then) is counted for Lua, which pages its own list: -1 L2 (up), +1 R2 (down), 0 anything else.
constexpr int page_dir(Verdict v, Action a, int32_t phase) {
  if (v != Verdict::held || phase != 0)
    return 0;
  return a == Action::left_trigger ? -1 : a == Action::right_trigger ? 1 : 0;
}
// The keys 1 and 3, SB's L2 and R2 on the keyboard, from the game window's messages (closet/wheel_game.inc). A region
// page lies over SB's grid, where no trigger event reaches the logic: only state 2's enter FUN_141db6090 registers
// UI_LeftTrigger (0x141db613b) and UI_RightTrigger (0x141db6185) and its exit FUN_141db6680 takes them off. The page's
// open FUN_141db48e0 registers Confirm, Cancel and two face buttons only (0x141db4af6 to 0x141db4bdf). vk: a
// WM_KEYDOWN's virtual-key code, lparam its LPARAM (bit 30: a held key's repeat, no press). At every level: on SB's own
// list SB pages and moves its selection, which Lua reads again only after input (closet/equip/list.lua's selected), so
// the count tells it there was some. Else the level would stay the one of the row before.
// shortcut: SB's default keys, a page key the player moved is not counted. Read SB's bindings when that is asked for.
constexpr int page_key(int vk, int64_t lparam) {
  if ((lparam >> 30) & 1)
    return 0;
  return vk == '1' ? -1 : vk == '3' ? 1 : 0;
}
// us after a key in which SB's trigger event of the same direction is that key's own: the message comes first, SB's
// action after it in the same frame or a next one (inferred, no time was measured). A pad press this soon after the key
// is lost.
constexpr uint64_t kKeyPairUs = 250000;
// Read as up + 17 * down, each 0 to kTopRead (the rest kept for the next read). Counted only while on (a level set);
// hold drops the count, as TopPresses. A press counts once: over SB's open list a key comes as the key and as SB's
// trigger event. now: clock_us.
struct PagePresses {
  int up = 0, down = 0;
  bool on = false;
  struct Keys { // The keys of one direction whose event has not come.
    int n = 0;
    uint64_t at = 0;
  } up_keys, down_keys;
  void hold(bool v) {
    on = v;
    up = down = 0;
    up_keys = down_keys = {};
  }
  void key(int dir, uint64_t now) {
    if (!on || !dir)
      return;
    add(dir);
    Keys &k = dir < 0 ? up_keys : down_keys;
    k.n = now - k.at < kKeyPairUs ? k.n + 1 : 1;
    k.at = now;
  }
  void event(int dir, uint64_t now) {
    Keys &k = dir < 0 ? up_keys : down_keys;
    if (dir && k.n > 0 && now - k.at < kKeyPairUs) {
      --k.n;
      return;
    }
    add(dir);
  }
  void add(int dir) {
    if (!on)
      return;
    if (dir < 0 && up < 1000)
      ++up;
    if (dir > 0 && down < 1000)
      ++down;
  }
  int read() {
    const int u = up < kTopRead ? up : kTopRead, d = down < kTopRead ? down : kTopRead;
    up -= u;
    down -= d;
    return u + 17 * d;
  }
};

// The FNames to compare an event's with, read for the call: four globals and the Cancel and Confirm names SB builds.
struct Names {
  uint64_t game_menu, left_trigger, right_trigger, cancel, confirm, face_top;
};
// NAME_None (0) matches nothing: a global SB has not filled yet, or a Cancel or Confirm name not asked for.
constexpr Action to_action(uint64_t name, const Names &n) {
  if (!name)
    return Action::other;
  if (name == n.game_menu)
    return Action::game_menu;
  if (name == n.left_trigger)
    return Action::left_trigger;
  if (name == n.right_trigger)
    return Action::right_trigger;
  if (name == n.cancel)
    return Action::cancel;
  if (name == n.confirm)
    return Action::confirm;
  if (name == n.face_top)
    return Action::face_top;
  return Action::other;
}

constexpr uint64_t kEquipVtable = 0x145c28570; // .rdata: the Equipment logic's vtable (FUN_14bd2af00 writes it).
constexpr uint64_t kSalonVtable = 0x145c31e78; // .rdata: the Hair Salon logic's vtable (FUN_141e23350 writes it).
struct Slot {
  uint64_t slot;  // A vtable's slot 14: the logic's UI action input.
  uint64_t input; // What SB put there.
};
constexpr uint64_t kEquipInput = 0x141db2c60; // FUN_141db2c60, the Equipment logic's dispatcher, in 0x145c285e0.
constexpr uint64_t kSalonInput = 0x141e25f10; // FUN_141e25f10, the Hair Salon logic's dispatcher, in 0x145c31ee8.
constexpr std::array<Slot, 2> kSlots{{
    {kEquipVtable + 14 * 8, kEquipInput},
    {kSalonVtable + 14 * 8, kSalonInput},
}};
// The stick hold's slot: the Equipment logic's tick (0x145c285b8, slot 9: FUN_141db2960, SB's per-frame update of the
// page, which calls the studio's input read FUN_141dbe790).
constexpr uint64_t kEquipTickFn = 0x141db2960; // FUN_141db2960, the Equipment logic's tick, in 0x145c285b8.
constexpr Slot kEquipTick{kEquipVtable + 9 * 8, kEquipTickFn};
constexpr uint64_t kInputSingleton = 0x1470375a8; // DAT_1470375a8: FUN_1421343b0's input singleton, null until made.
constexpr size_t kInputSingletonSize = 0x588;      // FUN_1421343b0 allocates 0x588 bytes for it.
constexpr size_t kRightStickX = 0x410;             // float: UI_RightStick_XAxis (FUN_142500bc0 writes it).
constexpr size_t kRightStickY = 0x414;             // float: UI_RightStick_YAxis (FUN_142500c00 writes it).
// sticks: Lua's stick hold (the camera mode); on: false after sbo off.
constexpr bool pauses_sticks(bool sticks, bool on) { return on && sticks; }
// Both right stick floats of the singleton at s written 0; no singleton: nothing.
inline void zero_sticks(void *s) {
  if (!s)
    return;
  auto *const p = static_cast<unsigned char *>(s);
  *reinterpret_cast<volatile float *>(p + kRightStickX) = 0.f;
  *reinterpret_cast<volatile float *>(p + kRightStickY) = 0.f;
}
// SB's list close for Back on the closet's Custom list (Schizo 1 Dec 2026: one press reaches the grid). The Equipment
// logic keeps its state at +0x1e8 (1 the grid, 2 an open list). FUN_141db0f80 binds state 2's Cancel handler
// LAB_141db7280 (at 0x141db1281): it returns while 0 < the state-change delay +0x240 (COMISS, JC), else calls
// FUN_141db5360(logic, 1), SB's state change, which runs state 2's exit FUN_141db6680 (InvenClose) and sets the delay
// again. The logic's tick FUN_141db2960 counts the delay down (0x141db2a87). SB's input dispatcher FUN_141db2c60 runs
// no handler while the byte +0x340 is set. Lua asks (sbo_equip_list_close); the stick hold's tick hook, which SB
// calls with the live logic, acts at its next call: the same checks as SB's Cancel, then SB's own state change.
constexpr uint64_t kSetState = 0x141db5360;  // void (logic, int state): SB's Equipment state change.
constexpr size_t kState = 0x1e8;             // int: the Equipment logic's state (FUN_141db5360 writes it).
constexpr size_t kStateDelay = 0x240;        // float: s before the next state change (LAB_141db7280 reads it).
constexpr size_t kInputOff = 0x340;          // byte: FUN_141db2c60 runs no input handler while it is set.
constexpr int kGridState = 1, kListState = 2; // FUN_141dc0110 sets 2 from 1 (a list opens); Cancel sets 1.
constexpr uint64_t kCloseWaitUs = 500000;    // An ask not acted on in 0.5 s is dropped (no Equipment tick meanwhile).
enum class Close : uint8_t { wait, act, drop };
// on: false after sbo off. age_us: since Lua's ask. Acts only in state 2 with the delay run out, as SB's Cancel.
constexpr Close close_verdict(bool on, uint64_t age_us, int state, float delay, bool input_off) {
  if (!on || age_us > kCloseWaitUs || state != kListState)
    return Close::drop;
  if (input_off || !(delay <= 0.f)) // LAB_141db7280 returns while 0 < delay (a NaN too: COMISS unordered sets CF).
    return Close::wait;
  return Close::act;
}

constexpr uint64_t kGameMenu = 0x146f52f38;     // The FName global of UI_GameMenu (FUN_14076f4d0 fills it).
constexpr uint64_t kLeftTrigger = 0x146f52ee8;  // The FName global of UI_LeftTrigger (FUN_14076edf0 fills it).
constexpr uint64_t kRightTrigger = 0x146f52ef0; // The FName global of UI_RightTrigger (FUN_14076eea0 fills it).
constexpr uint64_t kFaceTop = 0x146f52eb8;      // The FName global of UI_FaceButton_Top (FUN_14076e9d0 fills it).
constexpr uint64_t kCancelName = 0x1424fb070;   // FName *(FName *out): SB's Cancel name.
//   FUN_141db2c60 asks it (0x141db2d4e). FUN_141e25f10 never does.
constexpr uint64_t kConfirmName = 0x1424fafc0;  // FName *(FName *out): SB's Confirm name (the salon's Apply).
//   FUN_141db2c60 asks it (0x141db2d25), FUN_141e25f10 too (0x141e25f49).
constexpr size_t kEventName = 0x28;             // The action event's FName.
constexpr size_t kEventPhase = 0x30;            // The action event's phase: 0 a press (FUN_141db2c60 acts only then).

} // namespace sbo::equip_hold
