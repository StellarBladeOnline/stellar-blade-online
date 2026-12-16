// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Whether an object's serial still names the object a realm body kept (issue #231). SB gives an object its serial on
// its first weak pointer only: FWeakObjectPtr's assign (0x142ba93c0, build 26123051) turns a 0 at the FUObjectItem's
// +0x10 into the next value of the counter at 0x146ddd2f0. So a serial taken as 0 changes once later. The realm
// AnimBP's first montage does it to its anim instance: Montage_Play (0x143fa22a0) makes a FAnimMontageInstance whose
// constructor (0x143fbab20) points a weak pointer at the instance (+0x108). A kept 0 takes the new serial once; any
// other change means another object. Pure: tests/native/online/mmo/bodies/serial_test.cpp checks it.
#pragma once

#include <cstdint>

namespace sbo::mmo::bodies {

inline bool same_serial(int32_t &kept, int32_t now) {
  if (now == kept)
    return true;
  if (kept != 0)
    return false;
  kept = now; // The object's first weak pointer gave it its serial since it was kept.
  return true;
}

} // namespace sbo::mmo::bodies
