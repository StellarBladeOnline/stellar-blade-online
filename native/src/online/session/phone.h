// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's camp phone screen (the TeleportCamp UI logic, WB_TeleportList) at a booth, for the coop line on the pad: R2 at
// the booth stays SB's and opens this screen; R2 again while it shows closes it with SB's own Cancel, then Lua opens
// the SBO menu on the Online tab (online/session/phone.lua). SB's input step for the screen (vtable slot 14,
// FUN_141f67d30) handles only Confirm and Cancel, never UI_RightTrigger, so the press reaches us untouched.
// Ghidra, build 26123051:
// - The logic's vtable is 0x145c449e8: slot 0 FUN_141f66fa0 (its destructor), slot 2 FUN_141f66e30 (mov eax,0xbb; ret:
//   its UI type), slot 6 FUN_141f670a0 (its open: +0x1c0 and +0x1c4 set 0), slot 9 FUN_141f67ac0 (its tick: once the
//   float at +0x1c4 runs out it closes the UI through the manager's FUN_141fc9340), slot 14 FUN_141f67d30 (its input).
// - The open screen is found as SB's code finds its UIs: FUN_141fc93f0(manager, 0xbb) gives the manager's entry whose
//   logic (entry +0x60) answers 0xbb at its vtable +0x10, or null. The logic is checked by its vtable.
// - FUN_141f67d30 acts only while the byte +0x220 is 0 and the byte +0x1c0 is not 1; Cancel goes to FUN_141f68490.
// - FUN_141f68490(logic), SB's Cancel: it unbinds the screen's actions, removes the pause tag TeleportCamp
//   (SBO_Instance_SetPauseReason(0, TeleportCamp, 1)), plays the widget's CloseFrame, then sets +0x1c0 to 1 and the
//   close timer +0x1c4 to 0.5 s. A camp picked in the list sets +0x1c0 to 1 too (the tick, after its travel call).
// online/session/phone_game.inc reads and calls on the game thread under its own latch; this part has no Windows call.
// tests/native/online/session/phone_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>

namespace sbo::phone {

constexpr uint64_t kLogic = 0x145c449e8; // The TeleportCamp logic's vtable.
constexpr int32_t kType = 0xbb;          // Its UI type: slot 2, FUN_141f66e30, returns it.
constexpr size_t kEntryLogic = 0x60;     // A UI manager entry's logic (FUN_141fc93f0 reads its type through it).
constexpr size_t kClosing = 0x1c0;       // Byte: 1 once SB's Cancel ran or a camp was picked; the open sets 0.
constexpr size_t kHeld = 0x220;          // Byte: SB's input step FUN_141f67d30 does nothing while it is not 0.
constexpr uint64_t kCancel = 0x141f68490; // SB's Cancel of the screen: void(logic).

// What sbo_phone hands Lua, as its result count: no phone screen open, open (SB's Cancel may run), closing (its close
// timer runs), busy (+0x220 set: SB's input ignores the pad), or off (not the pinned build, sbo off, or after a fault).
enum class State : uint8_t { closed = 1, open, closing, busy, off };
inline State state(bool found, uint8_t closing, uint8_t held) {
  return !found ? State::closed : closing == 1 ? State::closing : held != 0 ? State::busy : State::open;
}
// Only an open screen gets SB's Cancel, as SB's own input step gives it.
inline bool may_close(State s) { return s == State::open; }

// What sbo_phone_close hands Lua: SB's Cancel ran, nothing done (the screen not open: the state says why), or off.
enum class Close : uint8_t { asked = 1, none, off };

} // namespace sbo::phone
