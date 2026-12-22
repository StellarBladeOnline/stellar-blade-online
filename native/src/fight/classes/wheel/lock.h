// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The enemy EVE is locked on to, for the tools that take it first (classes_rows.h's Lock rows; Ghidra, build 26123051).
// SB's filter core FUN_141c73660 with TargetType 9 keeps only the actor at the caster's +0x630, which is 0 with no
// lock. Its 3D circle (shape case 6, FUN_142357a70: x, y and z) measures from the caster's position to the target's
// centre and two more points of it, each with the target's radius added to the row's FarDistance. lock_metres uses the
// two centres. A lock out of range gives that row no target at all. Lua therefore asks sbo_tool_lock for the distance
// first and uses the row of the nearest enemy when the locked one is too far (fight/classes/tools/use.lua).
// tests/native/fight/classes/wheel/lock_test.cpp checks this file.
#pragma once

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>

namespace sbo::class_wheel {

constexpr size_t kLocked = 0x630;        // actor: the actor it is locked on to, or null.
constexpr size_t kActorLife = 0x2600;    // actor: its life state, 1 and 6 alive.
constexpr uint64_t kCentre = 0x141a52700; // float *(actor, float out[3], bool 0): its character's centre, in cm.
// actor: the two radii the filter adds, one or the other by its argument. The smaller one never says too near.
constexpr size_t kRadius = 0x328, kRadiusOther = 0x32c;

inline bool alive(int32_t life) { return life == 1 || life == 6; }

// The cm from her centre to an enemy's side, below 0 inside its radius. A NaN stays one.
inline float side_cm(const float her[3], const float target[3], float radius, float other) {
  const float x = target[0] - her[0], y = target[1] - her[1], z = target[2] - her[2];
  return std::sqrt(x * x + y * y + z * z) - std::max(0.0f, std::min(radius, other));
}

// sbo_tool_lock's answer: the metres to a locked enemy's side, rounded up, 1 to kLockMetres; 0 for none or farther.
constexpr int kLockMetres = 60;
inline int lock_metres(const float her[3], const float target[3], float radius, float other) {
  const float cm = side_cm(her, target, radius, other);
  if (!(cm <= kLockMetres * 100.0f)) // A NaN too.
    return 0;
  return std::max(1, static_cast<int>(std::ceil(cm / 100.0f)));
}
} // namespace sbo::class_wheel
