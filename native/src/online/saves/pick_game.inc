// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online save's Continue: a detour on SB's newest-slot pick that answers the shell's index while the save name
// reads StellarBladeOnln (online/saves/shell.h). With it, the title guard that sends the title's Load Game and New Game
// to the shell too (online/saves/pick.h says when each is wanted and why).
//
// FUN_141cf3750(client) (Ghidra, build 26123051, read twice: decompile and disassembly): from the client's slot list
// (entries at client +0xa08, 0xa8 bytes each, their count at +0xa10) the entry whose larger of +0x50 and +0x58 is the
// greatest, the first on a tie. It returns that entry's slot (+0x48); -1 for an empty list. The title's Continue
// (FUN_141eed4d0's DAT_146f4f668 branch) calls it, looks the slot up in the same list (thunk_FUN_14c2e4bd0 can stop
// there with a popup), then sets client +0x868 to it and +0x86c to 2; the load (FUN_141cd8230) then builds the file
// name from that slot. Its other callers: FUN_141ab0d80, FUN_141c21d10, FUN_141cce2d0, FUN_141ccf2e0 (it names the
// newest slot's file), FUN_141cd98a0, FUN_141ce4150, FUN_141cf7cf0, FUN_141eeb840, FUN_141ef0c10. With the name
// switched to Onln the title's list still holds the Save or Coop files it read at StartClient, so the newest of them
// would name a StellarBladeOnln0N.sav that does not exist; the detour answers 0 (StellarBladeOnln00.sav) instead, or
// -1 as SB does when the list is empty (a list rebuilt at the title under the Onln name holds the shell alone).
//
// The detour: the function's first 12 bytes (whole instructions; its jumps land at 0x141cf3768, 0x141cf3792 and
// 0x141cf37f2, none inside them) become "mov rax, imm64; jmp rax" to pick_detour, which answers the shell's index while
// pick_want holds and else does what FUN_141cf3750 does (online_shell::newest, the same reads), so no trampoline runs
// SB's bytes. It is written on the game thread between frames while the worker wants it (the name on Onln, before coop
// off), through map changes, cutscenes and photo mode, where it only answers SB's calls; the original bytes go back
// as soon as the worker stops wanting it. Its first fault answers -1 for that call and latches it off.
//
// The title guard: while the worker wants it (the name on Onln, the title shown, no save loaded), each frame it reads
// the load the title asked for in the client (the singleton at game/slot.h's kClient 0x1470373f8, getter
// 0x141a987d0): +0x86c the mode (FUN_141eed4d0 sets 2 for OnActionContinue and OnActionLoadGame, 1 for OnActionNewGame
// and OnActionNewGamePlus, 3 for OnActionLoadTestMap), +0x868 the slot, +0x870 the New Game+ byte. FUN_141cd8cb0 reads
// the three (0x141cd97da to 0x141cd9804) when the title's step queue (+0xba8) is empty, after the menu's fade. Then it
// calls FUN_141cd8230(client, slot, mode != 2, ng_plus, b): b, the fifth argument, is the byte at client +0x35f2 (read
// at 0x141cd97e5, passed on the stack), which FUN_141cd8230 stores at client +0xf0 only in its branch that reads no
// save file (a new game). The guard leaves +0x35f2 alone. online_pick::guard() makes a load of another slot or a new
// game a load of slot 0. shortcut: a frame's delay; a menu whose step queue empties in the frame of its accept would
// load before the guard sees it (none seen in the code read). Its fault latches the pick off with the detour.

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
std::atomic<bool> pick_want{false}, pick_patched{false}, pick_faulted{false}, pick_refused{false}, pick_guard{false};
std::atomic<uint32_t> pick_answered{0}, pick_redirected{0};
// The client's load request as FUN_141cd8cb0 reads it: mode (int32), slot (int32), the New Game+ byte.
constexpr uint64_t kLoadNgPlus = 0x870;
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
__declspec(noinline) int32_t pick_answer(uintptr_t client) {
  if (pick_want && !pick_faulted) {
    if (!at<int32_t>(client + kSlotCount))
      return -1; // SB's answer for an empty list.
    ++pick_answered;
    return kShellSlot;
  }
  return pick_newest(client);
}
// FUN_141cf3750's replacement, called by SB with the client in rcx (the x64 convention).
int32_t pick_detour(uintptr_t client) {
  __try {
    return pick_answer(client);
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
// The title guard's frame: the client's load request read and, when online_pick::guard() changes it, written back.
__declspec(noinline) void pick_guard_body() {
  const uintptr_t client = at<uintptr_t>(base + (slot::kClient - game::kImageBase));
  if (!client)
    return;
  int32_t mode = at<int32_t>(client + slot::kLoadMode), slot_asked = at<int32_t>(client + slot::kLoadSlot);
  uint8_t ng_plus = at<uint8_t>(client + kLoadNgPlus);
  if (!online_pick::guard(mode, slot_asked, ng_plus))
    return;
  *reinterpret_cast<int32_t *>(client + slot::kLoadSlot) = slot_asked;
  *reinterpret_cast<uint8_t *>(client + kLoadNgPlus) = ng_plus;
  *reinterpret_cast<int32_t *>(client + slot::kLoadMode) = mode;
  ++pick_redirected;
}
// Each frame: the detour written while the worker wants it, the original bytes back once it does not, after coop off
// too. Bytes that are not the pinned build's refuse it for the run. Then the title guard while it is wanted.
void pick_tick() {
  if (pick_guard && !pick_faulted && !blocked) {
    __try {
      pick_guard_body();
    } __except (fault_filter(GetExceptionInformation(), pick_fault_code, pick_fault_rva, pick_fault_address)) {
      pick_faulted = true;
    }
  }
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
