// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After freeze_game_shared.inc: its freeze_name,
// MakeName, NameView and kMakeName.
// SB's own pauses in a Coop session (online/session/nopause.h): the detour on FUN_1422b07b0's entry, its trampoline,
// the game thread's patch tick and the fault latch. nopause_worker.inc sets nopause_want and logs.
//
// The patch (online/session/nopause.h): the 8 int3 bytes before the function get a jmp rel32 to the relay, then one
// locked 2-byte compare-and-swap turns its push rsi into a jmp short to them. The relay and the trampoline sit in one
// block VirtualAlloc'd once near the game's image (rel32 reach) and never freed. The patch is written and taken out
// only here, on the game thread between frames. A call from another thread at that moment runs the old or the new two
// bytes of the entry, never a mix. Bytes that are not the pinned build's refuse it for the run.
//
// The fault latch covers the detour's own step only (the tag read, the allow check, the shadow), never the
// trampoline's call: a fault there latches nopause_faulted and lets that call through once, as SB alone would run it.
// A fault inside SB's function is SB's. It goes on as it would without the detour. The tick takes the patch out after
// a fault.
// The shadow and the patch are the game thread's (sbo_tick's thread, kept in nopause_thread before the first write). A
// call of SB's function from another thread goes straight to the trampoline: the shadow is not touched and the call is
// counted for the worker's log.

namespace sbo::pose {
namespace {
using NopauseCall = void (*)(char add, const uint64_t *tag, char notify); // FUN_1422b07b0's own signature.
// The worker's wish (setting on, a peer linked, a save loaded); the game thread's state; the latch. The held flag
// (nopause_held) is in glue/tick/nopause_game_shared.inc: other modules' parts read it.
std::atomic<bool> nopause_want{false}, nopause_patched{false}, nopause_faulted{false}, nopause_refused{false};
std::atomic<uint32_t> nopause_swallowed{0}; // Adds swallowed this run, for the worker's log.
std::atomic<uint32_t> nopause_foreign{0};   // Calls from a thread other than the game thread, passed through.
std::atomic<DWORD> nopause_thread{0};       // The game thread's id, kept before the first write.
std::atomic<bool> nopause_overwritten{false}; // At a restore the entry was not our hop: the bytes were left alone.
std::atomic<uint64_t> nopause_fault_code{0}, nopause_fault_rva{0}, nopause_fault_address{0};
// The game thread's.
sbo::nopause::Shadow nopause_shadow;
uint8_t *nopause_relay = nullptr, *nopause_tramp = nullptr; // The relay at the block's start, the trampoline in it.
bool nopause_tried = false;       // The first frame took the block, or found none.
uint8_t *nopause_memory = nullptr; // That block, the relay's once the patch is first written.
// The allowed names: [0] freeze_name, read live at each call; then nopause.h's kMadeTexts, made once with FName's
// MakeWithNumber (kMakeName 0x14293dde0, find_type 1: add; SB makes each the same way, number 0 as FUN_142953420 gives
// for a name without a number suffix).
uint64_t nopause_names[sbo::nopause::kAllowed] = {};
uint64_t nopause_menu_name = 0; // "GameMenu", made with the allowed names; never allowed.
// What each of nopause.h's kHookSlots held before our hook, written by the worker before its swap.
std::atomic<uint64_t> nopause_next[sbo::nopause::kHookCount] = {};
bool nopause_named = false;

// The detour's own logic, under the latch.
__declspec(noinline) bool nopause_step(char add, const uint64_t *tag) {
  namespace np = sbo::nopause; // Qualified: sbo::pose has names of its own (pick_game.inc's kSlotCount).
  nopause_names[0] = freeze_name;
  // PhotoMode's remove (photo mode's end) empties the shadow.
  const bool swallow = np::step(nopause_shadow, add != 0, tag ? *tag : 0, nopause_want && !blocked, nopause_names,
                                np::kAllowed, nopause_names[np::kPhotoMode]);
  nopause_held = nopause_shadow.held();
  return swallow;
}
// FUN_1422b07b0's replacement, called by SB with add in cl, the tag in rdx and notify in r8b (the x64 convention).
void nopause_detour(char add, const uint64_t *tag, char notify) {
  if (GetCurrentThreadId() != nopause_thread) {
    ++nopause_foreign;
    reinterpret_cast<NopauseCall>(nopause_tramp)(add, tag, notify);
    return;
  }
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
// The pause menu's close (kHookSlots[0]): SB's close, then GameMenu out of the shadow on the game thread. Before the
// first patch the shadow is empty and nopause_thread 0.
using NopauseClose = void (*)(void *logic); // FUN_141d90ee0: logic in rcx.
void nopause_menu_close(void *logic) {
  reinterpret_cast<NopauseClose>(nopause_next[0].load())(logic);
  if (GetCurrentThreadId() == nopause_thread) {
    sbo::nopause::menu_closed(nopause_shadow, nopause_menu_name);
    nopause_held = nopause_shadow.held();
  }
}
// The input pass (kHookSlots[1] and [2]): paused while a swallowed tag is held (online/session/nopause.h). A pass it
// held paused gets the InputHandler's move axes at 0 after it, on the game thread under the fault latch.
using NopauseInput = void (*)(void *pc, float dt, bool paused); // FUN_1423c9f70: rcx, xmm1, r8b.
__declspec(noinline) void nopause_release_move(void *pc) {
  namespace np = sbo::nopause; // Qualified: sbo::pose has names of its own (pick_game.inc's kSlotCount).
  const uintptr_t handler = at<uintptr_t>(reinterpret_cast<uintptr_t>(pc) + np::kInputHandler); // pc+0x668
  if (!game::plausible(handler))
    return;
  for (const size_t axis : np::kMoveAxes) // +0x1a4, +0x1a8 (smoothed), +0x1c4, +0x1c8 (raw)
    *reinterpret_cast<volatile float *>(handler + axis) = 0.0f;
}
template <size_t I> void nopause_input(void *pc, float dt, bool paused) {
  const bool held = nopause_held;
  reinterpret_cast<NopauseInput>(nopause_next[I].load())(pc, dt, sbo::nopause::input_paused(paused, held));
  if (!sbo::nopause::release_move(paused, held) || nopause_faulted || GetCurrentThreadId() != nopause_thread)
    return;
  __try {
    nopause_release_move(pc);
  } __except (fault_filter(GetExceptionInformation(), nopause_fault_code, nopause_fault_rva, nopause_fault_address)) {
    nopause_faulted = true;
  }
}
// Bytes into the pad, which no thread runs.
bool nopause_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
// The entry's two bytes from from to to in one locked compare-and-swap (the function is 16-byte aligned). False when
// the page would not become writable; held: what the entry held, to when swapped.
bool nopause_swap_entry(uintptr_t at, uint16_t from, uint16_t to, uint16_t &held) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(at), 2, PAGE_EXECUTE_READWRITE, &old))
    return false;
  held = static_cast<uint16_t>(InterlockedCompareExchange16(reinterpret_cast<volatile SHORT *>(at),
                                                            static_cast<SHORT>(to), static_cast<SHORT>(from)));
  VirtualProtect(reinterpret_cast<void *>(at), 2, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(at), 2);
  return true;
}
// A block of size bytes within rel32 reach of at (nopause.h's near_block), or null.
uint8_t *nopause_near(uintptr_t at, size_t size) {
  SYSTEM_INFO info{};
  GetSystemInfo(&info);
  return sbo::nopause::near_block(
      at, info.dwAllocationGranularity,
      [](uint64_t p, sbo::nopause::Region &r) {
        MEMORY_BASIC_INFORMATION m{};
        if (!VirtualQuery(reinterpret_cast<void *>(p), &m, sizeof m))
          return false;
        r.free = m.State == MEM_FREE;
        r.first = reinterpret_cast<uintptr_t>(r.free ? m.BaseAddress : m.AllocationBase);
        r.end = reinterpret_cast<uintptr_t>(m.BaseAddress) + m.RegionSize;
        return true;
      },
      [size](uint64_t p) {
        return static_cast<uint8_t *>(
            VirtualAlloc(reinterpret_cast<void *>(p), size, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE));
      });
}
// Before the first write: the names, then the block with the relay and the trampoline. False refuses the patch for
// the run.
__declspec(noinline) bool nopause_ready() {
  namespace np = sbo::nopause; // Qualified: sbo::pose has names of its own (pick_game.inc's kSlotCount).
  if (!nopause_named) {
    for (size_t i = 0; i < np::kMade; ++i) {
      const NameView view{np::kMadeTexts[i], uint32_t(wcslen(np::kMadeTexts[i])), false};
      game_function<MakeName>(kMakeName)(&nopause_names[i + 1], &view, 1, 0); // 1: FNAME_Add.
    }
    const NameView menu{np::kGameMenuText, uint32_t(wcslen(np::kGameMenuText)), false};
    game_function<MakeName>(kMakeName)(&nopause_menu_name, &menu, 1, 0);
    nopause_named = true;
  }
  if (!nopause_relay) {
    uint8_t *at = nopause_memory ? nopause_memory : nopause_near(base + (np::kPad - game::kImageBase), np::kBlockSize);
    uint8_t probe[np::kRel32Size];
    if (!at || !np::rel32(probe, base + (np::kPad - game::kImageBase), reinterpret_cast<uintptr_t>(at)))
      return false;
    np::jump(at, reinterpret_cast<uintptr_t>(&nopause_detour));
    np::trampoline(at + np::kTrampolineAt, base + (np::kResume - game::kImageBase));
    DWORD old = 0;
    VirtualProtect(at, np::kBlockSize, PAGE_EXECUTE_READ, &old);
    FlushInstructionCache(GetCurrentProcess(), at, np::kBlockSize);
    nopause_relay = at;
    nopause_tramp = at + np::kTrampolineAt;
  }
  return true;
}
// Each frame while the patch is in or wanted: the detour written while the worker wants it, the original bytes back
// once it does not (sbo off, the link gone, the setting off) and no swallowed tag is held, or at once after a fault.
// The shadow goes with the patch. A map change empties the shadow.
void nopause_tick() {
  namespace np = sbo::nopause; // Qualified: sbo::pose has names of its own (pick_game.inc's kSlotCount).
  if (!std::exchange(nopause_tried, true))
    nopause_memory = nopause_near(base + (np::kPad - game::kImageBase), np::kBlockSize);
  if (nopause_patched) {
    nopause_shadow.map(map_hash_now.load(std::memory_order_relaxed));
    nopause_held = nopause_shadow.held();
  }
  const np::Patch act = np::patch(nopause_want, blocked, nopause_faulted, nopause_refused, nopause_patched,
                                  nopause_shadow.held());
  if (act == np::Patch::keep)
    return;
  const uintptr_t to = base + (np::kPauseTag - game::kImageBase), pad = base + (np::kPad - game::kImageBase);
  uint16_t held = 0;
  if (act == np::Patch::restore) {
    if (!nopause_swap_entry(to, np::kHop, np::kEntry, held))
      return;
    if (held != np::kHop) { // Another mod's bytes over our hop since: they stay, the patch is refused for the run.
      nopause_overwritten = true;
      nopause_refused = true;
    }
    nopause_patched = false;
    nopause_shadow.clear();
    nopause_held = false;
    return;
  }
  uint8_t hop[np::kRel32Size] = {};
  bool ready = false;
  __try {
    ready = std::memcmp(reinterpret_cast<const void *>(to), np::kPrologue, np::kPrologueSize) == 0 &&
            nopause_ready() && np::rel32(hop, pad, reinterpret_cast<uintptr_t>(nopause_relay)) &&
            np::pad_ready(reinterpret_cast<const uint8_t *>(pad), hop);
  } __except (fault_filter(GetExceptionInformation(), nopause_fault_code, nopause_fault_rva, nopause_fault_address)) {
    nopause_faulted = true;
    return;
  }
  nopause_thread = GetCurrentThreadId(); // sbo_tick runs on the game thread.
  if (ready && nopause_write(pad, hop, np::kRel32Size) && nopause_swap_entry(to, np::kEntry, np::kHop, held) &&
      held == np::kEntry)
    nopause_patched = true;
  else
    nopause_refused = true;
}
} // namespace
} // namespace sbo::pose
