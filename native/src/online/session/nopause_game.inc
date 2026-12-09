// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After freeze_game_shared.inc: its freeze_name,
// MakeName, NameView and kMakeName.
// SB's own pauses in a Coop session (online/session/nopause.h): the detour on FUN_1422b07b0's entry, its trampoline,
// the game thread's patch tick and the fault latch. nopause_worker.inc sets nopause_want and logs.
//
// The patch: the function's first 12 bytes become "mov rax, nopause_detour; jmp rax". The trampoline, VirtualAlloc'd
// once and never freed, holds the 15 original bytes and a jump to 0x1422b07bf, so SB's function runs whole when the
// detour lets a call through. The patch is written and taken out only here, on the game thread between frames, where
// no call of SB's function is in flight. Bytes that are not the pinned build's refuse it for the run.
//
// The fault latch covers the detour's own step only (the tag read, the allow check, the shadow), never the
// trampoline's call: a fault there latches nopause_faulted and lets that call through once, as SB alone would run it.
// A fault inside SB's function is SB's, and goes on as it would without the detour. The tick takes the patch out after
// a fault.

namespace sbo::pose {
namespace {
using NopauseCall = void (*)(char add, const uint64_t *tag, char notify); // FUN_1422b07b0's own signature.
// The worker's wish (setting on, a peer linked, a save loaded); the game thread's state; the latch; the held flag
// for the status line.
std::atomic<bool> nopause_want{false}, nopause_patched{false}, nopause_faulted{false}, nopause_refused{false},
    nopause_held{false};
std::atomic<uint32_t> nopause_swallowed{0}; // Adds swallowed this run, for the worker's log.
std::atomic<uint64_t> nopause_fault_code{0}, nopause_fault_rva{0}, nopause_fault_address{0};
// The game thread's.
sbo::nopause::Shadow nopause_shadow;
uint8_t *nopause_tramp = nullptr;
// The allowed names: [0] freeze_name, read live at each call; PhotoMode, LoadingBarrierVolumeBlock and Movie, made
// once with FName's MakeWithNumber (kMakeName 0x14293dde0, find_type 1: add; SB makes each the same way, number 0 as
// FUN_142953420 gives for a name without a number suffix: FUN_142381f90, FUN_141cfd300, FUN_14c976090).
uint64_t nopause_names[4] = {};
bool nopause_named = false;

// The detour's own logic, under the latch.
__declspec(noinline) bool nopause_step(char add, const uint64_t *tag) {
  nopause_names[0] = freeze_name;
  const bool swallow = sbo::nopause::step(nopause_shadow, add != 0, tag ? *tag : 0, nopause_want && !blocked,
                                          nopause_names, 4);
  nopause_held = nopause_shadow.held();
  return swallow;
}
// FUN_1422b07b0's replacement, called by SB with add in cl, the tag in rdx and notify in r8b (the x64 convention).
void nopause_detour(char add, const uint64_t *tag, char notify) {
  bool swallow = false;
  if (!nopause_faulted) {
    __try {
      swallow = nopause_step(add, tag);
    } __except (fault_filter(GetExceptionInformation(), nopause_fault_code, nopause_fault_rva,
                             nopause_fault_address)) {
      nopause_faulted = true;
      swallow = false;
    }
  }
  if (swallow) {
    ++nopause_swallowed;
    return;
  }
  reinterpret_cast<NopauseCall>(nopause_tramp)(add, tag, notify); // Outside the latch: SB's function runs once.
}
bool nopause_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
// Before the first write: the names, then the trampoline. False refuses the patch for the run.
__declspec(noinline) bool nopause_ready() {
  using namespace sbo::nopause;
  if (!nopause_named) {
    const wchar_t *const texts[3] = {L"PhotoMode", L"LoadingBarrierVolumeBlock", L"Movie"};
    for (size_t i = 0; i < 3; ++i) {
      const NameView view{texts[i], uint32_t(wcslen(texts[i])), false};
      game_function<MakeName>(kMakeName)(&nopause_names[i + 1], &view, 1, 0); // 1: FNAME_Add.
    }
    nopause_named = true;
  }
  if (!nopause_tramp) {
    void *at = VirtualAlloc(nullptr, kTrampolineSize, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
    if (!at)
      return false;
    trampoline(static_cast<uint8_t *>(at), base + (kResume - game::kImageBase));
    DWORD old = 0;
    VirtualProtect(at, kTrampolineSize, PAGE_EXECUTE_READ, &old);
    FlushInstructionCache(GetCurrentProcess(), at, kTrampolineSize);
    nopause_tramp = static_cast<uint8_t *>(at);
  }
  return true;
}
// Each frame while the patch is in or wanted: the detour written while the worker wants it, the original bytes back
// once it does not (sbo off, the link gone, the setting off, a fault). The shadow goes with the patch.
void nopause_tick() {
  using namespace sbo::nopause;
  const Patch act = patch(nopause_want, blocked, nopause_faulted, nopause_refused, nopause_patched);
  if (act == Patch::keep)
    return;
  const uintptr_t to = base + (kPauseTag - game::kImageBase);
  if (act == Patch::restore) {
    if (nopause_write(to, kPrologue, kPrologueSize)) {
      nopause_patched = false;
      nopause_shadow.clear();
      nopause_held = false;
    }
    return;
  }
  bool ready = false;
  __try {
    ready = std::memcmp(reinterpret_cast<const void *>(to), kPrologue, kPrologueSize) == 0 && nopause_ready();
  } __except (fault_filter(GetExceptionInformation(), nopause_fault_code, nopause_fault_rva, nopause_fault_address)) {
    nopause_faulted = true;
    return;
  }
  uint8_t bytes[kJumpSize];
  jump(bytes, reinterpret_cast<uintptr_t>(&nopause_detour));
  if (ready && nopause_write(to, bytes, kJumpSize))
    nopause_patched = true;
  else
    nopause_refused = true;
}
} // namespace
} // namespace sbo::pose
