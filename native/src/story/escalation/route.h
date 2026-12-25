// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// story.escalation's copy of fight/tiers/remix/remix.h's way to turn one call to an int3 pad (pad_ready, jump, Patch).
// The end of SB's route search when it has none (Ghidra, build 26123051). route_game.inc holds the hook.
//
// SB's quest marker looks for the way between zones in FUN_141c64ce0, a depth-first search over the open rows of
// WorldTransitionTable: gates (type 1, a zone to a zone) and tetrapod camps (type 2, a camp zone to every open camp).
// Its loop (head 0x141c651a0) pops one entry of 0x20 bytes from its stack to a local: the place (two FNames, world and
// area), the pointer to the path walked so far and the path's step count at +0x18. The start has 0 steps, each entry
// pushed has one more than the entry it came from. The loop then looks the place up in its map of paths (CALL
// 0x141c7c540 at 0x141c65232, the entry in R8) and pushes the ends of the open rows that start at the place.
// A camp zone that pushes nothing new is never marked as seen. With no open gate out of Xion the search goes from Xion
// to the Wasteland camp, by the gate back to Xion and round again for ever. The mission saves bring that state: the
// gate WT_E_Xion_to_WLA waits for Quest_Epic_03. The game then hangs in the load to Xion after mission 8.
//
// The hook turns that one call to itself. It changes the place of an entry past kSteps steps, or of any entry after
// kRounds rounds, to kNowhere. No row starts there, so the entry pushes nothing. The entries left on the stack go on as
// SB's own, so a route that still waits there is found. Then the stack is empty and the search ends. The loop stores
// the cut entry's path under kNowhere (FUN_141c7f570) and frees it as usual. After the loop SB looks up only the place
// it searched for (0x141c6584e on). All other calls of 0x141c7c540 are left alone. This part has no Windows call.
// tests/native/story/escalation/route_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>

namespace sbo::escalation::route {

constexpr uint64_t kFind = 0x141c7c540; // FUN_141c7c540: int *(map, int *out, const the two FNames *key)
constexpr uint64_t kCall = 0x141c65232; // FUN_141c64ce0's first CALL kFind in the loop, 5 bytes
// The 15 bytes before the call: lea r8,[rbp]; lea rdx,[rbp-0x38]; lea rcx,[rbp+0x320]. R8 is the popped entry.
constexpr uint8_t kBeforeCall[15] = {0x4c, 0x8d, 0x45, 0x00, 0x48, 0x8d, 0x55, 0xc8,
                                     0x48, 0x8d, 0x8d, 0x20, 0x03, 0x00, 0x00};
// The aligned 8 bytes that hold the whole rel32, so one compare-and-swap turns the call.
constexpr uint64_t kBlock = kCall & ~uint64_t(7); // 0x141c65230
constexpr size_t kRelAt = size_t(kCall + 1 - kBlock);
constexpr uint8_t kOldBlock[8] = {0x00, 0x00, 0xe8, 0x09, 0x73, 0x01, 0x00, 0x48};
// The pad: 14 int3 bytes, 0x141c63be2 to 0x141c63bef, after the jmp that ends the function before FUN_141c63bf0.
// Nothing refers to them. The far jump to the hook takes 12.
constexpr uint64_t kAfterPad = 0x141c63bf0; // FUN_141c63bf0, the function the pad ends at
constexpr uint64_t kPad = kAfterPad - 14;   // 0x141c63be2
constexpr size_t kFarJump = 12;
constexpr uint8_t kBeforePad[5] = {0xe9, 0xfa, 0xfd, 0xff, 0xff};
constexpr int32_t kPadRel = int32_t(int64_t(kPad) - int64_t(kCall + 5));

// The 8 bytes of kBlock with the call to kFind (patched false) or to the pad (true).
inline uint64_t block_of(bool patched) {
  uint8_t b[8];
  std::memcpy(b, kOldBlock, 8);
  if (patched)
    std::memcpy(b + kRelAt, &kPadRel, 4);
  uint64_t word;
  std::memcpy(&word, b, 8);
  return word;
}
// The pad before a write: int3 bytes alone, or our jump (mine) from an earlier write in this run.
inline bool pad_ready(const uint8_t *at, const uint8_t *mine) {
  bool free = true;
  for (size_t i = 0; i < kFarJump; ++i)
    free = free && at[i] == 0xcc;
  return free || std::memcmp(at, mine, kFarJump) == 0;
}
// mov rax, imm64; jmp rax: the pad's jump to the hook.
inline void jump(uint8_t *out, uint64_t target) {
  const uint8_t head[2] = {0x48, 0xb8}, tail[2] = {0xff, 0xe0};
  std::memcpy(out, head, 2);
  std::memcpy(out + 2, &target, 8);
  std::memcpy(out + 10, tail, 2);
}
// What the game thread does with the patch this frame: in, or out after a fault or a refusal. It stays after sbo off:
// the mission save that needs the end stays loaded then. A search that ends by itself is never changed.
enum class Patch : uint8_t { keep, write, restore };
inline Patch patch(bool faulted, bool refused, bool patched) {
  const bool on = !faulted && !refused;
  return on == patched ? Patch::keep : on ? Patch::write : Patch::restore;
}

// The popped entry as the loop holds it.
struct Entry {
  uint64_t world, area; // FNames: the index in the low half, the number in the high half
  uint64_t path;
  int32_t steps;
};
static_assert(offsetof(Entry, area) == 8 && offsetof(Entry, path) == 0x10 && offsetof(Entry, steps) == 0x18);
// The table has 22 rows of both types and about 10 places, so no real route comes near kSteps. kRounds ends a search
// whose loop has more than one way round: under the step limit alone it would try each combination of them.
constexpr int32_t kSteps = 64;
constexpr uint32_t kRounds = 4096;
// The FName index 0 with a number no name has. It equals no row's name and no place SB searches for, None included.
constexpr uint64_t kNowhere = 0x7fffffff00000000;

enum class Cut : uint8_t { none, steps, rounds };
// One round of the loop. rounds: the count of this search, kept between the calls. The start's 0 steps begin it anew.
inline Cut step(Entry &e, uint32_t &rounds) {
  rounds = e.steps == 0 ? 1 : rounds + 1;
  const Cut cut = e.steps > kSteps ? Cut::steps : e.steps > 0 && rounds > kRounds ? Cut::rounds : Cut::none;
  if (cut != Cut::none)
    e.world = e.area = kNowhere;
  return cut;
}
inline const char *cut_line(Cut cut) {
  return cut == Cut::steps ? "quest marker: SB's route search had no end; cut at 64 steps"
                           : "quest marker: SB's route search had no end; cut after 4096 rounds";
}

} // namespace sbo::escalation::route
