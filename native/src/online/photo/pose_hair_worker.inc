// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_worker_shared.inc: its fault_where.
// The log lines of a pack ponytail in a photo mode pose (pose_hair_game.inc), the worker's.

namespace sbo::pose {
namespace {
uint32_t pose_hair_taken_seen = 0, pose_hair_given_seen = 0;
bool pose_hair_refused_logged = false, pose_hair_fault_logged = false;
} // namespace

void pose_hair_pass() {
  if (const uint32_t n = pose_hair_taken; n != pose_hair_taken_seen) {
    pose_hair_taken_seen = n;
    const auto count = [](int32_t points) { return points < 0 ? std::string("no") : std::to_string(points); };
    say("photo pose hair: a cloth piece of the ponytail worn has " + count(pose_hair_mesh) + " points, SB's pose has " +
        count(pose_hair_stored) + " points for it: drawn without cloth while the pose is on");
  }
  if (const uint32_t n = pose_hair_given; n != pose_hair_given_seen) {
    pose_hair_given_seen = n;
    say("photo pose hair: the ponytail's cloth is on again");
  }
  if (pose_hair_refused && !pose_hair_refused_logged) {
    pose_hair_refused_logged = true;
    say("photo pose hair off: SB's pose pick or mesh slot is not build 26123051's");
  }
  if (!pose_hair_faulted || pose_hair_fault_logged)
    return;
  pose_hair_fault_logged = true;
  char text[200];
  std::snprintf(text, sizeof text, "photo pose hair off for this run: fault 0x%08llx in %s reading 0x%llx",
                static_cast<unsigned long long>(pose_hair_fault_code.load()), fault_where(pose_hair_fault_rva).c_str(),
                static_cast<unsigned long long>(pose_hair_fault_address.load()));
  say(text);
}

} // namespace sbo::pose
