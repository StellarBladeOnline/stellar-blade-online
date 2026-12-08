// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Holds online.mmo's copy of online/group/travel_game.inc's kWarpStart (0x141cdfe70): online.group owns it; a fix here
// does not reach theirs.
// Part of glue/tick.cpp, one translation unit with it (see there).
// Her declared moves, the game thread's part (realm wire 5's travel, online/mmo/travel/declare.h): a detour on SB's
// warp start that hands each accepted warp to the worker, and the respawn edge read each frame. glue/realm.h drains
// the outbox into the session. It only records: a map change, a cutscene or photo mode needs nothing more.
//
// FUN_141cdfe70(client, record) (Ghidra, build 26123051, read twice: decompile, disassembly and bytes): SB's warp
// start. It returns 1 in AL once it wrote the warp block at client +0xa20 (+0xa4c the place from record +0x54, +0xa74
// the camp from record +0x1c), else 0. Its 10 calls from 9 functions: FUN_141cdfbd0 (the camp travel: SB's
// ReturnToCamp job, the camp menu, the quest warp node; its record names the camp and holds the request's zero vector
// at +0x54), FUN_141ac3d80 twice (WarpSBActor: its record holds the place at +0x54 and no camp), FUN_141f77640,
// FUN_141ba7f60 (FSBActorLogicObject::CreateClientActor), FUN_141c32920, FUN_141ca4e60, FUN_141cdbd50, FUN_141e8b030,
// FUN_141c32ff0; SBO's own spot warp (online/group/travel_game.inc) calls it too, so the detour declares that one as
// well. Its three DATA references (0x155cbd048, 0x1468a4a8c, 0x1468a4a9c) hold its RVA in unwind data, no pointer to
// call. G6.3: every caller reaches SB's world and client singletons and the world's actor map (FindActor), the game
// thread's state; no caller was found on another thread. Not every chain was read up to the engine tick: the outbox
// takes a push from any thread (atomics only).
//
// The detour: the function's first 12 bytes, push rsi (40 56), push rdi (57), push r14 (41 56), sub rsp,0x30
// (48 83 ec 30), mov rsi,rdx (48 8b f2), are whole instructions ending at 0x141cdfe7c, none RIP-relative, and nothing
// jumps into 0x141cdfe71 to 0x141cdfe7b. They become "mov rax, imm64; jmp rax" to declare_detour. The trampoline runs
// those 12 bytes, then "mov rax, imm64; jmp rax" back to 0x141cdfe7c (mov rdi,rcx): RAX is not read from there to the
// call at 0x141cdfe7f, which sets it. The detour reads the record (declare.h's from_record) under the fault guard, calls
// the trampoline and returns its RAX; a warp SB accepted (AL 1) goes into the outbox. Its first fault latches the
// feature off and still calls the trampoline. The bytes are written on the game thread between frames while the worker
// wants them (the realm on, before sbo off), compared with the pinned prologue first; the original bytes go back as
// soon as it does not want them, after sbo off too. The trampoline is made once and kept for the run.
//
// The respawn edge: each frame while wanted, the world's camp process type (world +0x1c4, game/travel.h's kRespawn; the
// world is the global at game/travel.h's kWorldAt 0x1470373d0, FUN_141a98b50's). FUN_141ca7040 starts the world's camp
// process from the client's request at client +0xb60 (FUN_141ce0990): it writes 1 at +0x1c4, then copies the request's
// type there (FUN_14bb47d20, request +0x24). The death screen's requests (FUN_141f76f50, FUN_141f82be0) carry type 2
// (OnlyResetZone) for our EVE. The process (FUN_141ca8270) builds the respawn command (FUN_14b9d5720, then
// FUN_141b4d480: FSBActorRespawn, vtable 0x145c0c318, whose Simulate FUN_141b10b30 moves EVE to her camp) at its state
// 0xd, after a 0.25 s step, and sets +0x1c4 back to 1 at its end (FUN_14bb4ae50 on world +0x1a0). The world's Init
// (FUN_141c98ef0) and Release (FUN_141ca9db0) write 1. So +0x1c4 reaches 2 before EVE moves, once per respawn.

namespace sbo::pose {
namespace {
constexpr uint64_t kDeclareWarp = 0x141cdfe70;   // FUN_141cdfe70: SB's warp start (client, record).
constexpr uint64_t kDeclareResume = 0x141cdfe7c; // Its mov rdi,rcx: the first instruction after the 12 bytes.
constexpr uint8_t kDeclarePrologue[12] = {0x40, 0x56, 0x57, 0x41, 0x56, 0x48, 0x83, 0xec, 0x30, 0x48, 0x8b, 0xf2};
using DeclareWarp = uintptr_t (*)(void *client, const void *record);
// The worker's wish; the game thread's state; the latch.
std::atomic<bool> declare_want{false}, declare_patched{false}, declare_faulted{false}, declare_refused{false};
std::atomic<uint64_t> declare_fault_code{0}, declare_fault_rva{0}, declare_fault_address{0};
sbo::mmo::travel::Outbox declare_box;
uint8_t *declare_tramp = nullptr; // Made once by the game thread before the first patch, kept for the run.
int32_t declare_respawn = 1;      // The game thread's: world +0x1c4 at its last read.

__declspec(noinline) void declare_read(const void *record, sbo::mmo::travel::Declare &d) {
  d = sbo::mmo::travel::from_record(static_cast<const uint8_t *>(record));
}
// FUN_141cdfe70's stand-in, called by SB with the client in rcx and the record in rdx (the x64 convention).
uintptr_t declare_detour(void *client, const void *record) {
  sbo::mmo::travel::Declare d;
  bool read = false;
  if (!declare_faulted) {
    __try {
      declare_read(record, d);
      read = true;
    } __except (fault_filter(GetExceptionInformation(), declare_fault_code, declare_fault_rva,
                             declare_fault_address)) {
      declare_faulted = true;
    }
  }
  const uintptr_t ret = reinterpret_cast<DeclareWarp>(declare_tramp)(client, record);
  if (read && uint8_t(ret) == 1)
    declare_box.push(d);
  return ret;
}
bool declare_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
// "mov rax, imm64; jmp rax" to target, 12 bytes.
void declare_jump(uint8_t (&out)[12], uintptr_t target) {
  const uint8_t jump[12] = {0x48, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xe0};
  std::memcpy(out, jump, sizeof jump);
  std::memcpy(out + 2, &target, 8);
}
// The trampoline: the 12 original bytes, then the jump back to the rest of FUN_141cdfe70. nullptr when none was made.
uint8_t *declare_make_tramp() {
  void *page = VirtualAlloc(nullptr, 24, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
  if (!page)
    return nullptr;
  uint8_t *t = static_cast<uint8_t *>(page), back[12];
  std::memcpy(t, kDeclarePrologue, sizeof kDeclarePrologue);
  declare_jump(back, base + (kDeclareResume - game::kImageBase));
  std::memcpy(t + 12, back, sizeof back);
  DWORD old = 0;
  if (!VirtualProtect(page, 24, PAGE_EXECUTE_READ, &old)) {
    VirtualFree(page, 0, MEM_RELEASE);
    return nullptr;
  }
  FlushInstructionCache(GetCurrentProcess(), page, 24);
  return t;
}
// The respawn edge: world +0x1c4 read; a rise to 2 declares a respawn (no target: the camp is SB's to pick).
__declspec(noinline) void declare_respawn_body() {
  const uintptr_t world = at<uintptr_t>(base + (sbo::travel::kWorldAt - game::kImageBase));
  if (!sbo::travel::plausible(world))
    return; // A load: the next world starts at 1 (its Init).
  const int32_t now = at<int32_t>(world + sbo::travel::kRespawn);
  if (sbo::mmo::travel::respawn_edge(declare_respawn, now))
    declare_box.push(sbo::mmo::travel::Declare{sbo::mmo::travel::kRespawn, false, 0, 0, 0});
  declare_respawn = now;
}
// Each frame: the respawn edge while wanted; the detour written while the worker wants it, the original bytes back
// once it does not, after sbo off too. Bytes that are not the pinned build's refuse it for the run.
void declare_tick() {
  if (declare_want && !declare_faulted && !blocked) {
    __try {
      declare_respawn_body();
    } __except (fault_filter(GetExceptionInformation(), declare_fault_code, declare_fault_rva,
                             declare_fault_address)) {
      declare_faulted = true;
    }
  }
  const bool want = declare_want && !blocked && !declare_faulted && !declare_refused;
  if (want == declare_patched)
    return;
  const uintptr_t to = base + (kDeclareWarp - game::kImageBase);
  if (!want) {
    if (declare_write(to, kDeclarePrologue, sizeof kDeclarePrologue))
      declare_patched = false;
    return;
  }
  if (std::memcmp(reinterpret_cast<const void *>(to), kDeclarePrologue, sizeof kDeclarePrologue) ||
      (!declare_tramp && !(declare_tramp = declare_make_tramp()))) {
    declare_refused = true;
    return;
  }
  uint8_t jump[12];
  declare_jump(jump, reinterpret_cast<uintptr_t>(&declare_detour));
  if (declare_write(to, jump, sizeof jump))
    declare_patched = true;
  else
    declare_refused = true;
}
bool declare_said_refused = false, declare_said_fault = false; // The worker's: each said once a run.
} // namespace

std::vector<sbo::mmo::travel::Declare> realm_travel_take(bool want, uint32_t &dropped, std::string &line) {
  declare_want = want;
  line.clear();
  if (declare_refused && !declare_said_refused) {
    declare_said_refused = true;
    line = "realm travel: the warp detour is off for this run: SB's bytes at FUN_141cdfe70 are not build 26123051's";
  } else if (declare_faulted && !declare_said_fault) {
    declare_said_fault = true;
    char text[100];
    std::snprintf(text, sizeof text, "%08llx in %s", static_cast<unsigned long long>(declare_fault_code.load()),
                  fault_where(declare_fault_rva).c_str());
    line = std::string("realm travel fault 0x") + text + ": the warp detour and the respawn edge stop for this run";
  }
  return declare_box.take(dropped);
}

} // namespace sbo::pose
