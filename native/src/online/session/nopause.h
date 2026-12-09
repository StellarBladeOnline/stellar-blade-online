// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's own pauses in a Coop session (the no_pause setting): SB pauses the world through one function, FUN_1422b07b0
// (Ghidra, build 26123051), void(char add, FName *tag, char notify). It adds or removes the tag in a set at
// game instance +0x1e8 (count +0x1f0, free count +0x21c). The first tag in calls the player controller's SetPause
// (vtable +0xae0) with 1, the last tag out calls it with 0. So an add that never reaches the set never pauses, and the
// remove of an absent tag changes nothing. online/session/nopause_game.inc puts a detour on the function's entry while
// a peer is linked: it swallows the add of every tag but the allowed ones and keeps each swallowed tag in a shadow set,
// so Lua still learns that an SB menu is up. Removes always reach SB. The allowed tags: SBO's photo-sync pause
// (StellarCoopFreeze), SB's PhotoMode (SB's photo mode start, FUN_142381f90, starts only when the world is paused),
// LoadingBarrierVolumeBlock (a streaming wait) and Movie (a full-screen video). This part has no Windows call;
// tests/native/online/session/nopause_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>

namespace sbo::nopause {

constexpr uint64_t kPauseTag = 0x1422b07b0; // FUN_1422b07b0: SB's pause-tag add and remove.
// Its first 15 bytes, five whole instructions with no RIP-relative operand: push rsi (40 56); push rdi (57); push r12
// (41 54); push r15 (41 57); sub rsp,0x48 (48 83 ec 48); movzx r15d,r8b (45 0f b6 f8). No jump of the function lands
// inside them (its targets: 0x1422b085e and later).
constexpr size_t kPrologueSize = 15;
constexpr uint8_t kPrologue[kPrologueSize] = {0x40, 0x56, 0x57, 0x41, 0x54, 0x41, 0x57, 0x48,
                                              0x83, 0xec, 0x48, 0x45, 0x0f, 0xb6, 0xf8};
// 0x1422b07bf (mov rsi,rdx): where the trampoline goes back. rax is not live there (the next call, 0x141a98bc0 at
// 0x1422b07c6, sets it before any read).
constexpr uint64_t kResume = kPauseTag + kPrologueSize;
// The patch: "mov rax, imm64; jmp rax", 12 bytes. The trampoline: the 15 original bytes, then the same jump to kResume.
constexpr size_t kJumpSize = 12, kTrampolineSize = kPrologueSize + kJumpSize;
inline void jump(uint8_t *out, uint64_t target) {
  const uint8_t head[2] = {0x48, 0xb8}, tail[2] = {0xff, 0xe0};
  std::memcpy(out, head, 2);
  std::memcpy(out + 2, &target, 8);
  std::memcpy(out + 10, tail, 2);
}
inline void trampoline(uint8_t *out, uint64_t resume) {
  std::memcpy(out, kPrologue, kPrologueSize);
  jump(out + kPrologueSize, resume);
}

// The swallowed tags (FName ComparisonIndex and Number as one u64). Game thread only. shortcut: a 17th distinct tag
// is swallowed without a slot (held() is already true then); raise kShadowMax if a log ever shows a full set.
constexpr size_t kShadowMax = 16;
class Shadow {
public:
  void add(uint64_t tag) {
    for (size_t i = 0; i < n_; ++i)
      if (tags_[i] == tag)
        return;
    if (n_ < kShadowMax)
      tags_[n_++] = tag;
  }
  void remove(uint64_t tag) {
    for (size_t i = 0; i < n_; ++i)
      if (tags_[i] == tag) {
        tags_[i] = tags_[--n_];
        return;
      }
  }
  void clear() { n_ = 0; }
  bool held() const { return n_ != 0; } // An SB menu would have paused the world.
  size_t size() const { return n_; }

private:
  uint64_t tags_[kShadowMax] = {};
  size_t n_ = 0;
};

// Whether a tag may pause the world: None (0, SB's own null name) and each of the n allowed names. An allowed name
// that is still 0 (not made yet) matches nothing else.
inline bool allowed(uint64_t tag, const uint64_t *names, size_t n) {
  if (!tag)
    return true;
  for (size_t i = 0; i < n; ++i)
    if (names[i] == tag)
      return true;
  return false;
}
// The detour's step for one call: true when SB's function must not run (an add swallowed and kept in s). A remove
// always reaches SB and leaves the shadow.
inline bool step(Shadow &s, bool add, uint64_t tag, bool want, const uint64_t *names, size_t n) {
  if (add && want && !allowed(tag, names, n)) {
    s.add(tag);
    return true;
  }
  if (!add)
    s.remove(tag);
  return false;
}

// What the game thread's tick does with the patch this frame.
enum class Patch : uint8_t { keep, write, restore };
inline Patch patch(bool want, bool blocked, bool faulted, bool refused, bool patched) {
  const bool on = want && !blocked && !faulted && !refused;
  return on == patched ? Patch::keep : on ? Patch::write : Patch::restore;
}

} // namespace sbo::nopause
