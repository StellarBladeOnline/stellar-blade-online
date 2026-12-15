// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's camp phone screen at a booth (online/session/phone.h), checked on the build machine (no Windows): the answer
// codes Lua reads, the state of each read and the pinned addresses of build 26123051.
#include "online/session/phone.h"

#include <cassert>
#include <cstdio>

using namespace sbo::phone;

int main() {
  // The codes sbo_phone and sbo_phone_close hand Lua as their result count (online/session/wiring.lua).
  static_assert(int(State::closed) == 1 && int(State::open) == 2 && int(State::closing) == 3 &&
                int(State::busy) == 4 && int(State::off) == 5);
  static_assert(int(Close::asked) == 1 && int(Close::none) == 2 && int(Close::off) == 3);
  // No TeleportCamp logic in the UI manager: closed, whatever the bytes read.
  assert(state(false, 0, 0) == State::closed);
  assert(state(false, 1, 1) == State::closed);
  // The logic with +0x1c0 at 1 (SB's Cancel ran, or a camp was picked): closing, its 0.5 s close timer runs.
  assert(state(true, 1, 0) == State::closing);
  assert(state(true, 1, 1) == State::closing);
  // +0x220 set: SB's own input step (slot 14) does nothing, so neither does ours.
  assert(state(true, 0, 1) == State::busy);
  assert(state(true, 0, 0x10) == State::busy);
  // Both 0: open, SB's Cancel may run.
  assert(state(true, 0, 0) == State::open);
  // +0x1c0 holds only 0 or 1 in SB's code; another value is not 1, as SB's input step reads it.
  assert(state(true, 2, 0) == State::open);
  // Only an open phone gets the close.
  assert(may_close(State::open));
  assert(!may_close(State::closed) && !may_close(State::closing) && !may_close(State::busy) &&
         !may_close(State::off));
  // The pinned addresses and offsets (Ghidra, build 26123051).
  static_assert(kLogic == 0x145c449e8 && kType == 0xbb && kCancel == 0x141f68490);
  static_assert(kClosing == 0x1c0 && kHeld == 0x220 && kEntryLogic == 0x60);
  std::puts("online_session_phone_test ok");
  return 0;
}
