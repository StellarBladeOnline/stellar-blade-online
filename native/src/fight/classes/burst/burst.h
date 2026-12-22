// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Burst gauge and the start of a Burst skill (Ghidra, build 26123051). SB stores a skill's CoolTime when the skill
// starts (FUN_141d2f750) and counts it down in seconds (FUN_141d2e4c0). FUN_141a511d0 gives what is left of it for a
// command row, as SB's HUD reads it each frame (FUN_141eb4830, the call at 0x141eb49d9). A start is a jump of that time
// up to nearly the whole CoolTime. burst_game.inc reads it each frame while Lua polls sbo_tool_burst. This part has no
// Windows call. tests/native/fight/classes/burst/burst_test.cpp checks it.
#pragma once

#include <array>
#include <cfloat>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>

namespace sbo::class_burst {

// float(fsb, FName command, float *cooltime): the seconds left. FLT_MAX when the command is not in EVE's stance or
// leads to no skill she owns. It does not write cooltime then. Else cooltime gets the CoolTime (SkillTable +0x124) of
// the skill the command points to now.
constexpr uint64_t kRemaining = 0x141a511d0;
constexpr float kNone = FLT_MAX;
// fsb, floats: BurstGauge, its maximum and UnlockBurstGauge. FUN_141a64f60 (case 0x11) changes the gauge only while
// the last one is above 0 as a whole number.
constexpr size_t kGauge = 0x160, kGaugeMax = 0x164, kUnlock = 0x2e8;
inline bool is_open(float unlock) { return static_cast<int32_t>(unlock) > 0; }

// SkillCommandTable's rows of the commands BurstSkill1 to BurstSkill4.
constexpr size_t kButtons = 4;
constexpr const char *kCommands[kButtons] = {
    "P_Eve_Sword_Burst_SpinAttack1_1", "P_Eve_Sword_Burst_FinishAttack1_1", "P_Eve_Sword_Burst_MeleeCombatBuff1_1",
    "P_Eve_Sword_Burst_MassiveAttack1_1"};

struct Read {
  float left = kNone, cooltime = 0.0f;
};
using Reads = std::array<Read, kButtons>;

// The game thread's alone, one poll a frame.
class Starts {
public:
  // The button (1 to 4) whose skill started, each start given once, else 0.
  int poll(uint64_t now, uintptr_t eve, const Reads &reads) {
    if (eve != eve_ || now - last_ > kPauseMs)
      slots_ = {}, waiting_ = 0;
    eve_ = eve, last_ = now;
    for (size_t i = 0; i < kButtons; ++i) {
      const Read &r = reads[i];
      Read &was = slots_[i];
      if (r.left == kNone)
        continue; // Outside the stance: the last value stays.
      // Another CoolTime: Lua pointed the button at another skill, whose older cooldown may run.
      if (was.left != kNone && was.cooltime == r.cooltime && r.left - was.left > kRise &&
          r.left >= r.cooltime - kHitch)
        waiting_ |= 1u << i;
      was = r;
    }
    for (size_t i = 0; i < kButtons; ++i)
      if (waiting_ & (1u << i))
        return waiting_ &= ~(1u << i), static_cast<int>(i + 1);
    return 0;
  }

private:
  // The seconds a frame hitch may take off a new cooldown before the next read. A longer time between two polls is a
  // pause: the read after it only sets the last values, as does the first read of another EVE.
  static constexpr float kRise = 0.5f, kHitch = 1.5f;
  static constexpr uint64_t kPauseMs = 1500;
  Reads slots_;
  unsigned waiting_ = 0;
  uintptr_t eve_ = 0;
  uint64_t last_ = 0;
};

// What the game thread read last, for sbo-status.txt.
struct Shown {
  int32_t gauge = 0, most = 0;
  bool open = false;
  std::array<float, kButtons> left{{kNone, kNone, kNone, kNone}};
};
enum class State : uint8_t { off, fault, on };
constexpr uint64_t kShownMs = 1000; // A read older than this is not shown.
// "burst=<gauge>/<max> open=<0|1> cool=<a>,<b>,<c>,<d>", "-" for a command that gives no time. "burst=-" once Lua no
// longer polls. age: the milliseconds since the read.
inline std::string line(State state, uint64_t age, const Shown &s) {
  if (state != State::on)
    return state == State::fault ? "burst=fault" : "burst=off";
  if (age > kShownMs)
    return "burst=-";
  std::string text = "burst=" + std::to_string(s.gauge) + "/" + std::to_string(s.most) + " open=" +
                     (s.open ? "1" : "0") + " cool=";
  for (size_t i = 0; i < kButtons; ++i) {
    char left[48] = "-";
    if (s.left[i] != kNone)
      std::snprintf(left, sizeof left, "%.1f", static_cast<double>(s.left[i]));
    text += (i ? "," : "") + std::string(left);
  }
  return text;
}
// " hp=<HP>/<max HP>" behind that line for the passives (fight/classes/passives/engine.lua), which work on after a
// fault. Empty with no max HP and after sbo off.
inline std::string health(State state, uint32_t hp, uint32_t most) {
  return most && state != State::off ? " hp=" + std::to_string(hp) + "/" + std::to_string(most) : std::string();
}
} // namespace sbo::class_burst
