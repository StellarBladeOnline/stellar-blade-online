// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After setting_guard_game.inc and
// fight_worker_shared.inc: guard_write, guard_make_tramp, game/setting_guard.h's patch and pinned, swap_slot.
// A pack ponytail in a photo mode pose (online/photo/pose_hair.h), all on the game thread. pose_hair_tick runs a step
// each frame before SB's own frame. SB can pick a pose after it in the same frame, so a detour on the pick runs a step
// right after the pick: no frame is drawn with stored points that are not the mesh's. A mesh change makes the drawing
// data at once, so a hook in the component class's SetSkeletalMesh slot runs the step before it. Both are written at
// the first tick on the pinned build, both or neither. They go back at sbo off and after the fault. The tick's step
// runs only while both are in: after a refusal no tick comes that could give the bit back. The step runs under its own
// SEH latch. Of SB's functions only the player's getter and the redraw run inside it.

namespace sbo::pose {
namespace {
using PosePick = void (*)(void *character, uint64_t pose);               // FUN_1420f5920.
using SetMesh = void (*)(void *component, void *mesh, uintptr_t reinit); // FUN_14411a4f0; R8B: reinit the pose.
photo::PoseHair pose_hair;                                               // The game thread's.
uint32_t pose_hair_thread = 0;                                           // sbo_tick's, the only one that steps.
uint8_t *pose_hair_tramp = nullptr;                                      // Made once, kept for the run.
bool pose_hair_patched = false;
std::atomic<bool> pose_hair_faulted{false}, pose_hair_refused{false};
std::atomic<uint64_t> pose_hair_fault_code{0}, pose_hair_fault_rva{0}, pose_hair_fault_address{0};
std::atomic<uint32_t> pose_hair_taken{0}, pose_hair_given{0}; // For the worker's log.
std::atomic<int32_t> pose_hair_stored{0}, pose_hair_mesh{0};

struct PoseHairGame { // pose_hair.h's Game: SB's memory read as it is, under the latch.
  template <class T> T get(uint64_t address) { return at<T>(address); }
  void put(uint64_t address, uint8_t value) { *reinterpret_cast<uint8_t *>(address) = value; }
  uint64_t player() { return game_function<uint64_t (*)()>(photo::kPlayer)(); }
  bool live(uint64_t object, int32_t *index, int32_t *serial) { return anim_live(object, index, serial); }
  void redraw(uint64_t component) { game_function<void (*)(uint64_t)>(photo::kRedraw)(component); }
};
// Out of line, since clang-cl catches a fault only in a function the __try calls.
__declspec(noinline) void pose_hair_body(bool on, uint64_t dressed, uint64_t mesh) {
  PoseHairGame g;
  if (dressed && !pose_hair.due(g, dressed))
    return;
  pose_hair.step(g, on, dressed, mesh);
  pose_hair_stored = pose_hair.points.stored, pose_hair_mesh = pose_hair.points.mesh;
  pose_hair_taken = pose_hair.taken, pose_hair_given = pose_hair.given;
}
// The first fault ends the cure for the run, after one try to give the bit back. The next tick takes both hooks out.
void pose_hair_step(uint64_t dressed = 0, uint64_t mesh = 0) {
  if (pose_hair_faulted || GetCurrentThreadId() != pose_hair_thread)
    return;
  __try {
    pose_hair_body(!blocked, dressed, mesh);
  } __except (fault_filter(GetExceptionInformation(), pose_hair_fault_code, pose_hair_fault_rva,
                           pose_hair_fault_address)) {
    pose_hair_faulted = true;
  }
  if (!pose_hair_faulted || !pose_hair.held())
    return;
  __try {
    pose_hair_body(false, 0, 0);
  } __except (passed_on(GetExceptionCode()) ? EXCEPTION_CONTINUE_SEARCH : EXCEPTION_EXECUTE_HANDLER) {
  }
}
void pose_hair_pick(void *character, uint64_t pose) { // FUN_1420f5920's stand-in.
  reinterpret_cast<PosePick>(pose_hair_tramp)(character, pose);
  pose_hair_step();
}
void pose_hair_set_mesh(void *component, void *mesh, uintptr_t reinit) { // In 0x145c7d8b0, the class's slot +0x910.
  pose_hair_step(reinterpret_cast<uint64_t>(component), reinterpret_cast<uint64_t>(mesh));
  game_function<SetMesh>(photo::kSetMesh)(component, mesh, reinit);
}
// Both in, or neither. Bytes or a slot that are not the pinned build's refuse them for the run.
void pose_hair_install() {
  const uintptr_t pick = base + (photo::kPosePick - game::kImageBase);
  const uint64_t hook = reinterpret_cast<uintptr_t>(&pose_hair_set_mesh);
  const uint64_t sb = base + (photo::kSetMesh - game::kImageBase);
  uint8_t jump[sizeof photo::kPosePickPrologue];
  guard::patch(jump, sizeof jump, reinterpret_cast<uintptr_t>(&pose_hair_pick));
  pose_hair_refused = true;
  if (!guard::pinned(reinterpret_cast<const uint8_t *>(pick), photo::kPosePickPrologue) ||
      (!pose_hair_tramp && !(pose_hair_tramp = guard_make_tramp(photo::kPosePickPrologue, sizeof jump,
                                                                photo::kPosePickResume))))
    return;
  uint64_t held = 0;
  if (!swap_slot(photo::kSetMeshSlot, sb, hook, held) || held != sb)
    return;
  if (!guard_write(pick, jump, sizeof jump)) {
    swap_slot(photo::kSetMeshSlot, hook, sb, held);
    return;
  }
  pose_hair_refused = false;
  pose_hair_patched = true;
}
void pose_hair_remove() {
  if (!guard_write(base + (photo::kPosePick - game::kImageBase), photo::kPosePickPrologue,
                   sizeof photo::kPosePickPrologue))
    return; // The next frame.
  // Another mod that swapped in after us keeps the slot: our hook then only hands its calls on.
  uint64_t held = 0;
  swap_slot(photo::kSetMeshSlot, reinterpret_cast<uintptr_t>(&pose_hair_set_mesh),
            base + (photo::kSetMesh - game::kImageBase), held);
  pose_hair_patched = false;
}
void pose_hair_tick() {
  pose_hair_thread = GetCurrentThreadId();
  const bool want = !blocked && !pose_hair_faulted && !pose_hair_refused;
  if (want && !pose_hair_patched)
    pose_hair_install();
  if (pose_hair_patched)
    pose_hair_step();
  if (!want && pose_hair_patched)
    pose_hair_remove();
}
} // namespace
} // namespace sbo::pose
