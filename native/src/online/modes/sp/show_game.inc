// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// Survival Protocol's show events (online/modes/sp/show.h): SB's two senders of NotifyShowEvent replaced while SP's
// host asks for them (show.h's Ask: sbo_sp_show at each of its frames), their events queued on whatever thread SB
// sends them from, and the queue drained by sbo_sp_show on the game thread for SP's Lua
// (online/modes/sp/legacy/host.lua).
//
// The replacements make SB's own calls, in its order, with the same arguments: FindFunction, then the actor's
// ProcessEvent, or SBZoneEnvActor's sender. Only the queueing is SBO's: the actor and the two FNames SB passes, copied
// with no read of the FName pool. The game thread reads the FNames' text from the pool when sbo_sp_show takes an event,
// under the part's SEH latch: its first fault stops the queueing for the game's run. The replacements go on forwarding
// until the bytes go back. The bytes are written and given back on the game thread while no SB logic task is in flight
// (lion_gate), so SB's logic thread is not inside a sender then. They go in on the pinned build while SP's host asks,
// before sbo off. They go back once it stopped asking (show.h's kAskFrames frames: the SP module off, SP's scripts not
// loaded), at sbo off and after the latch's fault. Map changes, cutscenes and photo mode change nothing here: the
// senders only run as SB calls them. An actor address in a queued event can be stale after a map change: SP's Lua
// compares it with the bodies it holds and never reads it. SP's map pre-hooks drop the events still queued at a load
// (host.lua).

namespace sbo::pose {
namespace {
std::atomic<bool> spshow_patched{false}, spshow_refused{false}, spshow_faulted{false};
std::atomic<uint64_t> spshow_fault_code{0}, spshow_fault_rva{0}, spshow_fault_address{0};
spshow::Queue spshow_queue; // SB's threads push, the game thread takes.
spshow::Pipe spshow_pipe;   // The game thread's.
spshow::Ask spshow_ask;     // sbo_sp_show asks, spshow_tick counts sbo_tick's frames since.

// The FName's text, read on the game thread from the FName pool (pilot::fname), plain reads: the pool's blocks are
// never freed.
bool spshow_text(uint64_t name, char *out, size_t cap, size_t &n) {
  const auto read = [](uint64_t at, void *to, size_t size) {
    std::memcpy(to, reinterpret_cast<const void *>(at), size);
    return true;
  };
  return pilot::fname(read, base + (pilot::kNamePool - game::kImageBase), uint32_t(name), uint32_t(name >> 32), out,
                      cap, n);
}
// An event queued as SB sent it, on SB's calling thread: no read of the FName pool. tag and custom: FNames (comparison
// index, then number). The game thread keeps SP's five (spshow_read).
void spshow_note(uintptr_t actor, uint64_t tag, uint64_t custom) {
  if (!spshow_faulted && !blocked)
    spshow_queue.push(spshow::Sent{actor, tag, custom});
}
// The senders' own calls: FindFunction of the FName at name_at, then the actor's ProcessEvent with {tag, custom}.
void spshow_process(uintptr_t actor, uint64_t name_at, uint64_t tag, uint64_t custom) {
  using FindFunction = uintptr_t (*)(uintptr_t, uint64_t);
  using ProcessEvent = void (*)(uintptr_t, uintptr_t, void *);
  const auto process = reinterpret_cast<ProcessEvent>(at<uintptr_t>(at<uintptr_t>(actor) + spshow::kProcessEventSlot));
  const uintptr_t function =
      game_function<FindFunction>(spshow::kFindFunction)(actor, at<uint64_t>(base + (name_at - game::kImageBase)));
  uint64_t parms[2] = {tag, custom};
  process(actor, function, parms);
}
// FUN_14245b240's IsA test of actor on the class cls.
bool spshow_is_a(uintptr_t actor, uintptr_t cls) {
  const uintptr_t own = at<uintptr_t>(actor + spshow::kObjectClass);
  const int32_t depth = at<int32_t>(cls + spshow::kBaseDepth);
  return depth <= at<int32_t>(own + spshow::kBaseDepth) &&
         at<uintptr_t>(at<uintptr_t>(own + spshow::kBaseChain) + uintptr_t(int64_t(depth)) * 8) ==
             cls + spshow::kBaseChain;
}
// FUN_14268e610's replacement (rcx actor, rdx tag, r8 custom).
void spshow_character_send(uintptr_t actor, uint64_t tag, uint64_t custom) {
  spshow_note(actor, tag, custom);
  spshow_process(actor, spshow::kCharacterName, tag, custom);
}
// FUN_14245b240's replacement (rcx unused, rdx actor, r8 &tag, r9 &custom): 1 sent, 0 not.
uint64_t spshow_send(uint64_t, uintptr_t actor, const uint64_t *tag, const uint64_t *custom) {
  if (!actor)
    return 0;
  using IsA = uint64_t (*)(uintptr_t);
  using ClassOf = uintptr_t (*)();
  using Send = void (*)(uintptr_t, uint64_t, uint64_t);
  if (game_function<IsA>(spshow::kIsCharacter)(actor) & 0xff) {
    spshow_note(actor, *tag, *custom);
    spshow_process(actor, spshow::kCharacterName, *tag, *custom);
    return 1;
  }
  if (spshow_is_a(actor, game_function<ClassOf>(spshow::kZoneEnvClass)())) {
    game_function<Send>(spshow::kZoneEnvSend)(actor, *tag, *custom);
    return 1;
  }
  if (!spshow_is_a(actor, game_function<ClassOf>(spshow::kZoneEventClass)()))
    return 0;
  spshow_process(actor, spshow::kZoneEventName, *tag, *custom);
  return 1;
}

bool spshow_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
void spshow_jump(uint8_t (&jump)[spshow::kPatchBytes], const void *target) {
  const uint8_t head[spshow::kPatchBytes] = {0x48, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xe0}; // mov rax, imm64; jmp rax
  std::memcpy(jump, head, sizeof head);
  const uint64_t to = reinterpret_cast<uintptr_t>(target);
  std::memcpy(jump + 2, &to, 8);
}
// Both senders in, or both back. Out of line for the __try in spshow_tick.
__declspec(noinline) void spshow_swap(bool in) {
  uint32_t mode = 0;
  if (lion_gate(mode) != lion::Why::none)
    return;
  const uintptr_t send = base + (spshow::kSend - game::kImageBase);
  const uintptr_t character = base + (spshow::kCharacterSend - game::kImageBase);
  if (in) {
    if (std::memcmp(reinterpret_cast<const void *>(send), spshow::kSendPrologue, sizeof spshow::kSendPrologue) ||
        std::memcmp(reinterpret_cast<const void *>(character), spshow::kCharacterPrologue,
                    sizeof spshow::kCharacterPrologue)) {
      spshow_refused = true;
      return;
    }
    uint8_t a[spshow::kPatchBytes], b[spshow::kPatchBytes];
    spshow_jump(a, reinterpret_cast<const void *>(&spshow_send));
    spshow_jump(b, reinterpret_cast<const void *>(&spshow_character_send));
    if (!spshow_write(send, a, sizeof a)) {
      spshow_refused = true;
      return;
    }
    if (!spshow_write(character, b, sizeof b)) {
      spshow_write(send, spshow::kSendPrologue, spshow::kPatchBytes);
      spshow_refused = true;
      return;
    }
    spshow_patched = true;
  } else if (spshow_write(send, spshow::kSendPrologue, spshow::kPatchBytes) &&
             spshow_write(character, spshow::kCharacterPrologue, spshow::kPatchBytes)) {
    spshow_patched = false;
    spshow_queue.clear();
  }
}
// Each frame on the pinned build: the senders in while SP's host asks, back once it stopped, after sbo off or after the
// latch's fault.
void spshow_tick() {
  const bool want = spshow_ask.frame() && !blocked && !spshow_faulted && !spshow_refused;
  if (want == spshow_patched)
    return;
  __try {
    spshow_swap(want);
  } __except (fault_filter(GetExceptionInformation(), spshow_fault_code, spshow_fault_rva, spshow_fault_address)) {
    spshow_faulted = true;
  }
}
// The pipe's next byte, each queued event's FNames read here (show.h's take_event). Out of line for the __try in
// spshow_read.
__declspec(noinline) int spshow_next() {
  return spshow_pipe.next([](spshow::Event &e) { return spshow::take_event(spshow_queue, spshow_text, e); });
}
// sbo_sp_show's answer (show.h's Pipe): the next byte of the waiting SP events' lines, 0 when none waits or after the
// latch's fault. Each call is SP's host's ask for the senders.
int spshow_read() {
  spshow_ask.asked();
  if (spshow_faulted)
    return 0;
  int b = 0;
  __try {
    b = spshow_next();
  } __except (fault_filter(GetExceptionInformation(), spshow_fault_code, spshow_fault_rva, spshow_fault_address)) {
    spshow_faulted = true;
  }
  return b;
}
spshow::State spshow_state() {
  return spshow_faulted         ? spshow::State::fault
         : spshow_refused       ? spshow::State::refused
         : spshow_patched       ? spshow::State::in
         : blocked              ? spshow::State::off
         : !spshow_ask.asking() ? spshow::State::idle
                                : spshow::State::waiting;
}
} // namespace
} // namespace sbo::pose
