// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Holds the guard's copy of online/mmo/travel/declare_game.inc's write and trampoline (declare_write,
// declare_make_tramp): online.mmo owns those; a fix here does not reach theirs.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The StellarBladeSetting guard (game/setting_guard.h), a shared piece: never turned off, after sbo off too. sbo_tick
// writes its two detours once on the pinned build, at a frame where SB's logic task is not running (setting_guard.h's
// kLogicThread reads 0). They stay for the run. Before that it makes the FName of every ItemTable alias the
// batches name (rows/rows.h's item_aliases over kJobs, with the rows engine's own FName call), whether a batch went in
// or not. Each detour walks SB's maps read-only under its own latch and either calls SB through its trampoline or
// skips the call. A fault or a map it does not know turns its point off for the run: SB's call then always runs. The
// threads SB calls the two functions on were not traced: each detour notes the first thread it ran on and SB's logic
// task at that moment. The worker logs them against the game thread.

namespace sbo::pose {
namespace {
namespace guard = sbo::setting_guard;
using GuardCopy = void (*)(void *diary, void *actor, void *p3, uintptr_t preset); // R9B: the preset byte.
using GuardSave = void (*)(void *client);
// The game thread's, written before the detours go in and read only after.
uint64_t guard_names[guard::kMaxAliases] = {};
const char *guard_texts[guard::kMaxAliases] = {}; // Each alias's row name, for the log.
size_t guard_count = 0;
struct GuardPoint {
  char letter;
  guard::Point point;
  std::atomic<guard::Install> install{guard::Install::wait};
  std::atomic<uint64_t> code{0}, rva{0}, address{0};
  std::atomic<uint32_t> thread{0}, logic{0}; // The first call's thread and SB's logic task then.
  uint8_t *tramp = nullptr;
  uint32_t said_held = 0; // The worker's.
  bool said_thread = false, said_off = false;
};
GuardPoint guard_copy{'A'}, guard_save{'B'};
std::atomic<bool> guard_done{false};       // Both points written or refused.
std::atomic<uint32_t> guard_game_thread{0}; // sbo_tick's thread.
bool guard_said = false;                    // The worker's: the install line.

// Read straight from SB's memory: the detour's __try catches a fault.
bool guard_read(uint64_t address, void *out, size_t n) {
  std::memcpy(out, reinterpret_cast<const void *>(address), n);
  return true;
}
__declspec(noinline) guard::Found guard_copy_body(uint64_t actor, uint64_t diary) {
  return guard::copy_gate(guard_read, diary, actor, guard_names, guard_count);
}
__declspec(noinline) guard::Found guard_save_body(uint64_t client, uint64_t) {
  return guard::save_check(guard_read, client, guard_names, guard_count);
}
// One call's check: true when SB's call runs.
bool guard_pass(GuardPoint &g, guard::Found (*body)(uint64_t, uint64_t), uint64_t arg, uint64_t arg2 = 0) {
  if (!g.thread) {
    g.logic = at<uint32_t>(base + (guard::kLogicThread - game::kImageBase));
    g.thread = GetCurrentThreadId();
  }
  if (g.point.off)
    return true;
  guard::Found f;
  bool fault = false;
  __try {
    f = body(arg, arg2);
  } __except (fault_filter(GetExceptionInformation(), g.code, g.rva, g.address)) {
    fault = true;
  }
  return g.point.pass(f, fault);
}
// FUN_141ab6e10's stand-in (point A): SB's four register arguments go through as they came.
void guard_copy_detour(void *diary, void *actor, void *p3, uintptr_t preset) {
  if (guard_pass(guard_copy, &guard_copy_body, reinterpret_cast<uint64_t>(actor), reinterpret_cast<uint64_t>(diary)))
    reinterpret_cast<GuardCopy>(guard_copy.tramp)(diary, actor, p3, preset);
}
// FUN_141cf0210's stand-in (point B).
void guard_save_detour(void *client) {
  if (guard_pass(guard_save, &guard_save_body, reinterpret_cast<uint64_t>(client)))
    reinterpret_cast<GuardSave>(guard_save.tramp)(client);
}

bool guard_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
// The trampoline: the n original bytes, then the jump back to resume. nullptr when none was made.
uint8_t *guard_make_tramp(const uint8_t *prologue, size_t n, uint64_t resume) {
  void *page = VirtualAlloc(nullptr, n + 12, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
  if (!page)
    return nullptr;
  uint8_t *t = static_cast<uint8_t *>(page);
  std::memcpy(t, prologue, n);
  guard::patch(t + n, 12, base + (resume - game::kImageBase));
  DWORD old = 0;
  if (!VirtualProtect(page, n + 12, PAGE_EXECUTE_READ, &old)) {
    VirtualFree(page, 0, MEM_RELEASE);
    return nullptr;
  }
  FlushInstructionCache(GetCurrentProcess(), page, n + 12);
  return t;
}
// One point: its bytes compared with the pinned prologue, its trampoline, then the jump to its detour.
template <size_t N>
void guard_point(GuardPoint &g, uint64_t at_address, uint64_t resume, const uint8_t (&prologue)[N], uintptr_t detour) {
  const uintptr_t to = base + (at_address - game::kImageBase);
  uint8_t jump[N];
  guard::patch(jump, N, detour);
  if (!guard::pinned(reinterpret_cast<const uint8_t *>(to), prologue))
    g.install = guard::Install::bytes;
  else if (!(g.tramp = guard_make_tramp(prologue, N, resume)) || !guard_write(to, jump, N))
    g.install = guard::Install::write;
  else
    g.install = guard::Install::on;
}
// The set, through the rows engine's FName call (rows_game.inc's WinLionGame, FNAME_Add); its count.
__declspec(noinline) size_t guard_make_names() {
  const lion::Batch *batches[kRowWordCount];
  for (size_t k = 0; k < kRowWordCount; ++k)
    batches[k] = &kJobs[k]->batch;
  WinLionGame g;
  size_t made = 0;
  return lion::item_aliases(
      batches, kRowWordCount,
      [&](const char *text, size_t len, uint32_t number) {
        guard_texts[made++] = text;
        return g.name(text, len, number);
      },
      guard_names, guard::kMaxAliases);
}
std::atomic<uint64_t> guard_names_code{0}, guard_names_rva{0}, guard_names_address{0};
bool guard_names_made(size_t &n) {
  __try {
    n = guard_make_names();
  } __except (fault_filter(GetExceptionInformation(), guard_names_code, guard_names_rva, guard_names_address)) {
    return false;
  }
  return n <= guard::kMaxAliases;
}
} // namespace

// Each frame on the pinned build until both points are written or refused, after sbo off too.
void guard_install() {
  guard_game_thread = GetCurrentThreadId();
  if (at<uint32_t>(base + (guard::kLogicThread - game::kImageBase)))
    return; // SB's logic task runs now: the next frame.
  size_t n = 0;
  if (!guard_names_made(n)) {
    guard_copy.install = guard_save.install = guard::Install::names;
  } else {
    guard_count = n;
    guard_point(guard_copy, guard::kDiaryCopy, guard::kDiaryCopyResume, guard::kDiaryCopyPrologue,
                reinterpret_cast<uintptr_t>(&guard_copy_detour));
    guard_point(guard_save, guard::kBlockSave, guard::kBlockSaveResume, guard::kBlockSavePrologue,
                reinterpret_cast<uintptr_t>(&guard_save_detour));
  }
  guard_done = true;
}

std::vector<std::string> setting_guard_pass() {
  std::vector<std::string> lines;
  if (!guard_done)
    return lines;
  if (!guard_said) {
    guard_said = true;
    lines.push_back(guard::install_line(guard_copy.install, guard_save.install, guard_count));
  }
  for (GuardPoint *g : {&guard_copy, &guard_save}) {
    if (const uint32_t ran = g->thread; ran && !g->said_thread) {
      g->said_thread = true;
      const uint32_t game = guard_game_thread, logic = g->logic;
      lines.push_back(std::string("StellarBladeSetting guard: point ") + g->letter + " first ran on thread " +
                      std::to_string(ran) +
                      (ran == game    ? ", the game thread"
                       : ran == logic ? ", SB's logic task"
                                      : ", neither the game thread (" + std::to_string(game) +
                                            ") nor SB's logic task (" + std::to_string(logic) + ")"));
    }
    if (const uint32_t held = g->point.held; held != g->said_held) {
      g->said_held = held;
      const int32_t k = g->point.alias;
      lines.push_back(guard::held_line(g->letter, held, k >= 0 && size_t(k) < guard_count ? guard_texts[k] : nullptr,
                                       g->point.where));
    }
    if (g->point.off && !g->said_off) {
      g->said_off = true;
      char text[300];
      if (g->point.faulted)
        std::snprintf(text, sizeof text,
                      "StellarBladeSetting exposed: point %c fault 0x%08llx in %s reading 0x%llx: SB's call runs "
                      "unguarded for this run",
                      g->letter, static_cast<unsigned long long>(g->code.load()), fault_where(g->rva).c_str(),
                      static_cast<unsigned long long>(g->address.load()));
      else
        std::snprintf(text, sizeof text,
                      "StellarBladeSetting exposed: point %c read a map that is not SB's: SB's call runs unguarded "
                      "for this run",
                      g->letter);
      lines.push_back(text);
    }
  }
  return lines;
}

} // namespace sbo::pose
