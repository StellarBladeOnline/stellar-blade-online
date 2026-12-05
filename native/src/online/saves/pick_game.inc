// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online save's Continue: a detour on SB's newest-slot pick that answers the shell's index while an Online load is
// pending at the title (online/saves/shell.h).
//
// FUN_141cf3750(client) (Ghidra, build 26123051, read twice: decompile and disassembly): from the client's slot list
// (entries at client +0xa08, 0xa8 bytes each, their count at +0xa10) the entry whose larger of +0x50 and +0x58 is the
// greatest, the first on a tie, and returns its slot (+0x48); -1 for an empty list. The title's Continue
// (FUN_141eed4d0's DAT_146f4f668 branch) calls it, looks the slot up in the same list (thunk_FUN_14c2e4bd0 can stop
// there with a popup), then sets client +0x868 to it and +0x86c to 2; the load (FUN_141cd8230) then builds the file
// name from that slot. Its other callers: FUN_141ab0d80, FUN_141c21d10, FUN_141cce2d0, FUN_141ccf2e0 (it names the
// newest slot's file), FUN_141cd98a0, FUN_141ce4150, FUN_141cf7cf0, FUN_141eeb840, FUN_141ef0c10. With the name
// switched to Onln the title's list still holds the Save or Coop files it read at StartClient, so the newest of them
// would name a StellarBladeOnln0N.sav that does not exist; the detour answers 0 (StellarBladeOnln00.sav) instead.
//
// The detour: the function's first 12 bytes (whole instructions; its jumps land at 0x141cf3768, 0x141cf3792 and
// 0x141cf37f2, none inside them) become "mov rax, imm64; jmp rax" to pick_detour, which answers the shell's index while
// pick_want holds and else does what FUN_141cf3750 does (online_shell::newest, the same reads), so no trampoline runs
// SB's bytes. It is written on the game thread between frames, only while the worker wants it (an Online load pending,
// the title shown, no save loaded, before coop off: map changes, cutscenes and photo mode never happen there), and the
// original bytes go back as soon as it does not. Its first fault answers -1 for that call and latches it off.

namespace coop::pose {
namespace {
constexpr uint64_t kPickNewest = 0x141cf3750; // FUN_141cf3750: the newest entry of the client's slot list.
// Its first 12 bytes: push rbx (40 53); mov r11d,[rcx+0xa10] (44 8b 99 10 0a 00 00); mov rbx,rcx (48 8b d9).
constexpr uint8_t kPickPrologue[12] = {0x40, 0x53, 0x44, 0x8b, 0x99, 0x10, 0x0a, 0x00, 0x00, 0x48, 0x8b, 0xd9};
// The client's slot list as FUN_141cf3750 reads it: the entries' pointer, their count, an entry's size, its two times
// and its slot.
constexpr uint64_t kSlotList = 0xa08, kSlotCount = 0xa10, kSlotEntry = 0xa8, kSlotTimeA = 0x50, kSlotTimeB = 0x58,
                   kSlotNumber = 0x48;
constexpr int32_t kShellSlot = 0; // StellarBladeOnln00.sav.
// The worker's wish; the game thread's state; the latch; the calls answered with the shell (for the worker's log).
std::atomic<bool> pick_want{false}, pick_patched{false}, pick_faulted{false}, pick_refused{false};
std::atomic<uint32_t> pick_answered{0};
std::atomic<uint64_t> pick_fault_code{0}, pick_fault_rva{0}, pick_fault_address{0};

__declspec(noinline) int32_t pick_newest(uintptr_t client) {
  const uintptr_t list = at<uintptr_t>(client + kSlotList);
  return online_shell::newest(at<int32_t>(client + kSlotCount), [list](int32_t i, int64_t &a, int64_t &b, int32_t &s) {
    const uintptr_t e = list + uintptr_t(int64_t(i)) * kSlotEntry;
    a = at<int64_t>(e + kSlotTimeA);
    b = at<int64_t>(e + kSlotTimeB);
    s = at<int32_t>(e + kSlotNumber);
  });
}
// FUN_141cf3750's replacement, called by SB with the client in rcx (the x64 convention).
int32_t pick_detour(uintptr_t client) {
  if (pick_want && !pick_faulted) {
    ++pick_answered;
    return kShellSlot;
  }
  __try {
    return pick_newest(client);
  } __except (fault_filter(GetExceptionInformation(), pick_fault_code, pick_fault_rva, pick_fault_address)) {
    pick_faulted = true;
    return -1;
  }
}
bool pick_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
// Each frame: the detour written while the worker wants it, the original bytes back once it does not, after coop off
// too. Bytes that are not the pinned build's refuse it for the run.
void pick_tick() {
  const bool want = pick_want && !blocked && !pick_faulted && !pick_refused;
  if (want == pick_patched)
    return;
  const uintptr_t to = base + (kPickNewest - game::kImageBase);
  if (want) {
    if (std::memcmp(reinterpret_cast<const void *>(to), kPickPrologue, sizeof kPickPrologue)) {
      pick_refused = true;
      return;
    }
    uint8_t jump[12] = {0x48, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xe0}; // mov rax, imm64; jmp rax
    const uint64_t target = reinterpret_cast<uintptr_t>(&pick_detour);
    std::memcpy(jump + 2, &target, 8);
    if (pick_write(to, jump, sizeof jump))
      pick_patched = true;
    else
      pick_refused = true;
  } else if (pick_write(to, kPickPrologue, sizeof kPickPrologue)) {
    pick_patched = false;
  }
}
} // namespace
} // namespace coop::pose
