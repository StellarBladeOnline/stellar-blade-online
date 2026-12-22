// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's own Hair Salon page opened at Kasim in SBO Xion (world/residents/salon.lua, salon_game.inc's call, the export
// sbo_salon_open). In SB his graph's node SBInteractionNode_UI opens it: its action FUN_141b893a0 looks for an open
// page of its type in the client's UI manager (FUN_141fc93f0) and, with none, opens one by type: FUN_141fc8cc0(manager,
// type, null, null, 0, an empty FString, 0). The UI manager's tick FUN_141fc9660 makes the same call for the type 0xdc
// itself when its +0xc0 reads 2, the pause menu's way to the salon. There an init parameter of 0x51 goes with it. This
// call has none, as Kasim's: the page of the world. The type is the game's ESBUILogicType HairSalon, 220. The addresses
// are sbo devinfo's (game/dev_panels.h), for Stellar Blade's Steam build 26123051. This part has no Windows call;
// tests/native/world/residents/salon_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>

namespace sbo::salon {

constexpr int32_t kSalonType = 0xdc; // The Hair Salon page: the type FUN_141fc9660 finds and opens.
constexpr int32_t kMenuType = 0x51;  // The pause menu.
constexpr size_t kPending = 0xc0;    // int32 in the UI manager: 0 with no request waiting for its next tick.

// What sbo_salon_open hands Lua, as its result count: the page opened, open already, locked (not playing, the pause
// menu open, a request waiting or SB's own refusal) or off (not the pinned build, sbo off, or after the part's fault).
enum class Open : uint8_t { opened = 1, shown = 2, locked = 3, off = 4 };
struct Plan {
  bool ask;
  Open answer;
};
// playing: the client in game and playing; salon, menu: the UI manager has an entry of that type; pending: its +0xc0.
inline Plan plan(bool playing, bool salon, bool menu, int32_t pending) {
  if (!playing)
    return {false, Open::locked};
  if (salon)
    return {false, Open::shown};
  if (menu || pending != 0)
    return {false, Open::locked};
  return {true, Open::opened};
}

} // namespace sbo::salon
