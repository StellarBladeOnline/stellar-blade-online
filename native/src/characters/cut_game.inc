// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Holds characters' copy of online/mmo/travel/declare_game.inc's jump, trampoline and byte writes: online.mmo owns
// them; a fix here does not reach theirs.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The cut swap's game part (characters/cut.h): a detour on SetMeshInfo FUN_1420c0ba0 hands each call to cut.h's dress
// with SB's 17 parameters, which may change R8 before it calls SB's own function through the trampoline. The detour
// is written on the game thread between frames (cut_tick from sbo_tick) while Lua wants it (sbo_char_cut_on), compared
// with the pinned prologue first; the original bytes go back once Lua does not want it (sbo_char_cut_off), after sbo
// off and after a fault. The trampoline is made once and kept for the run. After freeze_game_shared.inc,
// fight_game_shared.inc and bike_game_shared.inc: fault_filter, game_function and bike_name.

namespace sbo::pose {
namespace {
using CutFindActor = void *(*)(void *manager, int32_t id);             // FUN_141aae0d0: the FSBActor of an actor ID.
using CutFindCharacter = void *(*)(void *map, const int32_t *guid);    // FUN_14201d4e0: the character of an FGuid.
using CutSlotFind = int32_t *(*)(uintptr_t map, int32_t *index, int32_t key); // FUN_141a9aa60: the equipped map's find.
using CutSetMeshInfo = uint64_t (*)(uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t,
                                    uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t,
                                    uint64_t); // FUN_1420c0ba0's 17 parameters, each in its 8-byte slot.

std::atomic<bool> cut_want{false}, cut_patched{false}, cut_faulted{false}, cut_refused{false};
std::atomic<bool> cut_coop{false}; // The worker's last read: the coop save is the game's.
std::atomic<uint32_t> cut_reads{0}; // The worker's store reads this run, for sbo_char_slots_read.
std::atomic<int8_t> cut_rows[sbo::charcut::kSlots] = {{-1}, {-1}, {-1}, {-1}, {-1}}; // The store's rows (worker).
std::atomic<uint64_t> cut_fault_code{0}, cut_fault_rva{0}, cut_fault_address{0};
uint8_t *cut_tramp = nullptr;      // Made once by the game thread before the first patch, kept for the run.
sbo::charcut::State cut_state;     // The game thread's.
// Lines from the game thread to the worker's log: one writer, one reader, 16 kept; more wait for a free one or drop.
constexpr uint32_t kCutLines = 16;
char cut_lines[kCutLines][640];
std::atomic<uint32_t> cut_lines_written{0}, cut_lines_read{0};
std::atomic<uint32_t> cut_lines_dropped{0};

__declspec(noinline) bool cut_seh(void (*fn)(void *), void *context) {
  __try {
    fn(context);
    return true;
  } __except (fault_filter(GetExceptionInformation(), cut_fault_code, cut_fault_rva, cut_fault_address)) {
    return false;
  }
}

// cut.h's Game on the game thread: SB's globals read again at each call, never kept. Every constant is written with its
// namespace: this file is inside sbo::pose, whose kWorld (game/codec.h, 1) hid charcut's and read address 1 in her test.
struct CutGame {
  uintptr_t fsb = 0; // player()'s FSBActor, for slot5().
  static uintptr_t global(uint64_t at_) { return at<uintptr_t>(base + (at_ - game::kImageBase)); }
  bool coop() { return cut_coop; }
  int entered() {
    const uintptr_t client = global(sbo::charcut::kClient);
    return game::plausible(client) ? at<int32_t>(client + sbo::charcut::kEntered) : -1;
  }
  int row(int slot) { return cut_rows[slot]; }
  bool busy() {
    const uintptr_t logic = global(sbo::charcut::kLogic);
    return !game::plausible(logic) || at<uint64_t>(logic + sbo::charcut::kLogicTask) != 0;
  }
  uint64_t player() {
    const uintptr_t world = global(sbo::charcut::kWorld), client = global(sbo::charcut::kClient), registry = global(sbo::charcut::kRegistry);
    if (!game::plausible(world) || !game::plausible(client) || !game::plausible(registry))
      return 0;
    const uintptr_t manager = at<uintptr_t>(world + sbo::charcut::kActorManager), map = at<uintptr_t>(registry + sbo::charcut::kCharacterMap);
    if (!game::plausible(manager) || !game::plausible(map))
      return 0;
    const int32_t id = at<int32_t>(client + sbo::charcut::kPlayerId);
    void *fsb = id ? game_function<CutFindActor>(sbo::charcut::kFindActor)(reinterpret_cast<void *>(manager), id) : nullptr;
    if (!game::plausible(reinterpret_cast<uintptr_t>(fsb)))
      return 0;
    this->fsb = reinterpret_cast<uintptr_t>(fsb);
    const int32_t *guid = reinterpret_cast<const int32_t *>(static_cast<uint8_t *>(fsb) + sbo::charcut::kFsbGuid);
    if (!(guid[0] | guid[1] | guid[2] | guid[3])) // SB's own test before its lookup (0x14b9567dd to 0x14b9567f9).
      return 0;
    return reinterpret_cast<uint64_t>(
        game_function<CutFindCharacter>(sbo::charcut::kFindCharacter)(reinterpret_cast<void *>(map), guid));
  }
  size_t text(uint64_t name, char *out, size_t cap) {
    const auto read = [](uint64_t from, void *to, size_t size) {
      std::memcpy(to, reinterpret_cast<const void *>(from), size);
      return true;
    };
    size_t n = 0;
    return pilot::fname(read, base + (pilot::kNamePool - game::kImageBase), uint32_t(name), uint32_t(name >> 32), out,
                        cap, n)
               ? n
               : 0;
  }
  size_t slot5(char *out, size_t cap) {
    int32_t index = -1;
    if (!game::plausible(fsb))
      return 0;
    game_function<CutSlotFind>(sbo::charcut::kSlotFind)(fsb + sbo::charcut::kEquipped, &index, sbo::charcut::kNanoSuit);
    const uintptr_t data = index < 0 ? 0 : at<uintptr_t>(fsb + sbo::charcut::kEquipped);
    return game::plausible(data) ? text(at<uint64_t>(data + uint64_t(index) * sbo::charcut::kSlotElement + sbo::charcut::kSlotAlias), out, cap) : 0;
  }
  uint64_t name(const char *text) { return bike_name(text, 1); } // FNAME_Add, SB's split of a trailing number.
  uint64_t mesh(uint64_t character) {
    const uintptr_t records = at<uintptr_t>(character + sbo::charcut::kRecords);
    if (!game::plausible(records) || at<int32_t>(character + sbo::charcut::kRecordCount) <= 0)
      return 0;
    const uintptr_t component = at<uintptr_t>(records + sbo::charcut::kComponent); // Slot 0's record is the first.
    return game::plausible(component) ? at<uint64_t>(component + sbo::charcut::kMesh) : 0;
  }
  template <class F> bool guard(F &&f) {
    return cut_seh([](void *c) { (*static_cast<std::remove_reference_t<F> *>(c))(); }, &f);
  }
  void say(const char *line) {
    const uint32_t w = cut_lines_written;
    if (w - cut_lines_read >= kCutLines) {
      ++cut_lines_dropped;
      return;
    }
    std::snprintf(cut_lines[w % kCutLines], sizeof cut_lines[0], "%s", line);
    cut_lines_written = w + 1;
  }
};

// FUN_1420c0ba0's stand-in, called by SB with its 17 parameters (the x64 convention: 4 in registers, 13 on the stack).
uint64_t cut_detour(uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4, uint64_t a5, uint64_t a6,
                    uint64_t a7, uint64_t a8, uint64_t a9, uint64_t a10, uint64_t a11, uint64_t a12, uint64_t a13,
                    uint64_t a14, uint64_t a15, uint64_t a16) {
  const sbo::charcut::Args args{{a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16}};
  cut_state.on = cut_want && !blocked && !cut_faulted;
  cut_state.explain = true;    // Why a slot 0 dress is left to SB, at each change of reason.
  // No raw call probe: its player() read before the coop check faulted at the first load dress of her test.
  cut_state.probe_limit = 0;
  cut_state.cuts = sbo::charcut::kCutSuits; // The suits with a cut in zSBO_LilyCuts_<folder>_P (characters/cuts_table.h).
  cut_state.cut_count = sbo::charcut::kCutSuitCount;
  cut_state.shared = sbo::charcut::kSharedCuts;
  cut_state.shared_count = sbo::charcut::kSharedCutCount;
  CutGame g;
  const uint64_t ret = sbo::charcut::dress(g, cut_state, args, [](const sbo::charcut::Args &b) {
    const uint64_t *v = b.v;
    return reinterpret_cast<CutSetMeshInfo>(cut_tramp)(v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9],
                                                       v[10], v[11], v[12], v[13], v[14], v[15], v[16]);
  });
  if (cut_state.faulted)
    cut_faulted = true; // cut_tick puts SB's bytes back.
  return ret;
}
bool cut_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
// "mov rax, imm64; jmp rax" to target, 12 bytes: RAX is free at SetMeshInfo's entry (first written at 0x1420c0bc5).
void cut_jump(uint8_t (&out)[12], uintptr_t target) {
  const uint8_t jump[12] = {0x48, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xe0};
  std::memcpy(out, jump, sizeof jump);
  std::memcpy(out + 2, &target, 8);
}
// The trampoline: the 12 original bytes, then the jump back to 0x1420c0bac. nullptr when none was made.
uint8_t *cut_make_tramp() {
  void *page = VirtualAlloc(nullptr, 24, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
  if (!page)
    return nullptr;
  uint8_t *t = static_cast<uint8_t *>(page), back[12];
  std::memcpy(t, sbo::charcut::kPrologue, sizeof sbo::charcut::kPrologue);
  cut_jump(back, base + (sbo::charcut::kResume - game::kImageBase));
  std::memcpy(t + 12, back, sizeof back);
  DWORD old = 0;
  if (!VirtualProtect(page, 24, PAGE_EXECUTE_READ, &old)) {
    VirtualFree(page, 0, MEM_RELEASE);
    return nullptr;
  }
  FlushInstructionCache(GetCurrentProcess(), page, 24);
  return t;
}
// Each frame while wanted or written: the detour in while Lua wants it, SB's bytes back once it does not, after sbo off
// and after a fault too. Bytes that are not the pinned build's refuse it for the run.
void cut_tick() {
  const bool want = cut_want && !blocked && !cut_faulted && !cut_refused;
  if (want == cut_patched)
    return;
  const uintptr_t to = base + (sbo::charcut::kSetMeshInfo - game::kImageBase);
  if (!want) {
    if (cut_write(to, sbo::charcut::kPrologue, sizeof sbo::charcut::kPrologue)) {
      cut_patched = false;
      if (cut_state.swaps) { // SB's re-dress after an equip of the worn item is unread (G-6): SB's next dress.
        CutGame g;
        g.say("characters cut: off; Lily's mesh stays on until SB dresses EVE again (her next load at the latest)");
      }
    }
    return;
  }
  if (!sbo::charcut::pinned(reinterpret_cast<const uint8_t *>(to)) || (!cut_tramp && !(cut_tramp = cut_make_tramp()))) {
    cut_refused = true;
    return;
  }
  uint8_t jump[12];
  cut_jump(jump, reinterpret_cast<uintptr_t>(&cut_detour));
  if (cut_write(to, jump, sizeof jump))
    cut_patched = true;
  else
    cut_refused = true;
}
} // namespace

// sbo_char_cut_on and sbo_char_cut_off: Lua's wish, written by cut_tick at the next frame.
int cut_set(bool on) {
  cut_want = on;
  return 1;
}
// sbo_char_slots_read: 1 + the worker's store reads modulo 63 (Lua passes 64 arguments).
int cut_reads_count() { return 1 + int(cut_reads % 63); }

} // namespace sbo::pose
