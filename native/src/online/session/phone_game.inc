// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// SB's camp phone screen (online/session/phone.h) for sbo_phone and sbo_phone_close, on the game thread. The reads (the
// client and its UI manager as ui_reads gives them, the TeleportCamp entry as SB's FUN_141fc93f0 finds it, the logic's
// vtable and its two bytes) run under this part's latch. SB's Cancel runs outside it, as SB's input step calls it. A
// map change or the title screen reads as closed (no client or no manager). After sbo off the exports answer off
// before any read.

namespace sbo::pose {
namespace {
std::atomic<bool> phone_faulted{false}; // The latch: off for the run after a fault of the reads.
std::atomic<uint64_t> phone_fault_code{0}, phone_fault_rva{0}, phone_fault_address{0};
using PhoneCancel = void (*)(void *logic); // FUN_141f68490.

// The open phone screen's logic (0 when none) and its state.
uintptr_t phone_read(sbo::phone::State &s) {
  namespace ph = sbo::phone;
  uintptr_t logic = 0;
  uint8_t closing = 0, held = 0;
  if (!phone_faulted) {
    __try {
      const devinfo::Reads r = ui_reads();
      if (devinfo::refuse(r, false) == devinfo::Why::none) {
        const auto entry = reinterpret_cast<uintptr_t>(
            game_function<FindUi>(devinfo::kFindUi)(reinterpret_cast<void *>(r.manager), ph::kType));
        logic = entry ? at<uintptr_t>(entry + ph::kEntryLogic) : 0;
        if (!(game::plausible(logic) && at<uintptr_t>(logic) == base + (ph::kLogic - game::kImageBase)))
          logic = 0;
        if (logic) {
          closing = at<uint8_t>(logic + ph::kClosing);
          held = at<uint8_t>(logic + ph::kHeld);
        }
      }
    } __except (fault_filter(GetExceptionInformation(), phone_fault_code, phone_fault_rva, phone_fault_address)) {
      phone_faulted = true;
    }
  }
  s = phone_faulted ? ph::State::off : ph::state(logic != 0, closing, held);
  return s == ph::State::off ? 0 : logic;
}

sbo::phone::State phone_state() {
  sbo::phone::State s;
  phone_read(s);
  return s;
}

// Lua's close: the read under the latch, then SB's Cancel on an open screen alone.
sbo::phone::Close phone_close() {
  namespace ph = sbo::phone;
  ph::State s;
  const uintptr_t logic = phone_read(s);
  if (s == ph::State::off)
    return ph::Close::off;
  if (!ph::may_close(s))
    return ph::Close::none;
  game_function<PhoneCancel>(ph::kCancel)(reinterpret_cast<void *>(logic));
  return ph::Close::asked;
}
} // namespace
} // namespace sbo::pose
