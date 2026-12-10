// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Survival Protocol's show events (SP_WavePhase, SP_MobAlive, SP_MobDead, SP_TachyDown, SP_TachyUp), the native half,
// free of Windows: the events' words, the queue between SB's threads and the game thread, the FNames' read on the game
// thread and the line each event is to Lua. online/modes/sp/show_game.inc puts in the two senders and drains the queue
// for sbo_sp_show. tests/native/online/modes/sp/show_test.cpp checks this file.
//
// Why native: SP's condition assets and effect rows end in ASBCharacter::NotifyShowEvent, a Blueprint event SB sends
// through ProcessEvent. SB sends it from its logic task too, off the game thread. A UE4SS hook on it then entered SBO's
// Lua state on that thread while the game thread ran Lua: the crash of 2026-12-09 20:17:20 (wave 9, solo run,
// TaskGraphThreadHP 14, luaH_getint under lua_rawgeti in UE4SS's ProcessEvent pre-callbacks). Lua no longer hooks it.
//
// SB's senders of the event (Ghidra, build 26123051, read twice: decompile and disassembly). The FName
// "NotifyShowEvent" exists three times, each made at boot by its own initialiser: 0x146f6cd68 (FUN_14082ea90),
// 0x146f83ac8 (FUN_14093e0f0) and 0x146f84580 (FUN_140943210). Its readers:
// - FUN_14268e610(actor, tag, custom): ASBCharacter's sender. FindFunction 0x142b7a500 (actor, the FName 0x146f6cd68),
//   then the actor's ProcessEvent (vtable +0x218) with the parms {tag, custom}, two FNames at +0 and +8. Its callers
//   FUN_14244c460, FUN_14244c560, FUN_1422caea0 and FUN_141c34760 (its call at 0x141c35c36).
// - FUN_14245b240(unused, actor, &tag, &custom): the show data's sender (FUN_14245b120 and FUN_14c84a980 call it after
//   their show action's checks). Null actor: 0. An ASBCharacter (FUN_14201e590, the IsA test on FUN_141ff4cc0's class):
//   FindFunction of the FName 0x146f6cd68 and ProcessEvent as above, 1. Else an SBZoneEnvActor (class getter
//   FUN_141ff4da0): FUN_1427f5040 (actor, tag, custom), that class's sender with the FName 0x146f83ac8, 1. Else an
//   SBZoneEventActor (class getter FUN_141a30f00): the FName 0x146f84580 and ProcessEvent, 1. Else 0. Its IsA test:
//   the class's depth (+0x38) at most the actor's class's (+0x10, then +0x38) and the actor's class's base chain
//   (+0x30) at that depth reading the class +0x30.
// - FUN_142084960 at 0x142084e8f: the tag "Slope" and the custom "Start" alone (its statics 0x14710a160 and
//   0x14710a170, made from the texts 0x145c6d380 and 0x1459897c0). Never an SP event: left alone.
// ProcessEvent 0x142b7a660 copies the parms into the frame (ParmsSize, UFunction +0xb6) and calls the function's Func
// (+0xd8) only when the function is native or its script is not empty (+0x68): a class with no Blueprint body for the
// event never reaches a Func. So the senders, not the UFunctions, are where SBO sees every event, whatever the class.
//
// The hooks: each sender's first 12 bytes become "mov rax, imm64; jmp rax" to SBO's replacement, as
// online/saves/pick_game.inc does for FUN_141cf3750, only while SP's host asks for them (Ask below). The replacement
// queues the event (Sent below), then makes the sender's own calls in its order, so no trampoline runs SB's bytes. No
// jump inside either sender lands in its first 12 bytes (FUN_14245b240's land at 0x14245b274, 0x14245b2b2, 0x14245b2f5
// and 0x14245b324; FUN_14268e610 has none).
#pragma once

#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <mutex>
#include <string>
#include <string_view>

namespace sbo::spshow {

// ---- SB's code and globals (image addresses, build 26123051) ----
constexpr uint64_t kSend = 0x14245b240;          // FUN_14245b240: the show data's sender.
constexpr uint64_t kCharacterSend = 0x14268e610; // FUN_14268e610: ASBCharacter's sender.
// Their first bytes, compared before the write: 16 read, the first 12 replaced.
// FUN_14245b240: mov [rsp+8],rbx; mov [rsp+0x10],rsi; push rdi; sub rsp,0x30; then 0x49 (mov rbx,r9's first byte).
constexpr uint8_t kSendPrologue[16] = {0x48, 0x89, 0x5c, 0x24, 0x08, 0x48, 0x89, 0x74,
                                       0x24, 0x10, 0x57, 0x48, 0x83, 0xec, 0x30, 0x49};
// FUN_14268e610: mov [rsp+8],rbx; push rdi; sub rsp,0x30; mov rbx,[rcx]; mov rdi,rcx.
constexpr uint8_t kCharacterPrologue[16] = {0x48, 0x89, 0x5c, 0x24, 0x08, 0x57, 0x48, 0x83,
                                            0xec, 0x30, 0x48, 0x8b, 0x19, 0x48, 0x8b, 0xf9};
constexpr size_t kPatchBytes = 12; // mov rax, imm64 (10); jmp rax (2).
constexpr uint64_t kFindFunction = 0x142b7a500; // UObject::FindFunction (object, FName by value): the UFunction.
constexpr size_t kProcessEventSlot = 0x218;     // UObject::ProcessEvent's vtable slot (0x142b7a660).
constexpr uint64_t kCharacterName = 0x146f6cd68; // The FName "NotifyShowEvent" ASBCharacter's sender looks up.
constexpr uint64_t kZoneEventName = 0x146f84580; // The one FUN_14245b240 looks up for an SBZoneEventActor.
constexpr uint64_t kIsCharacter = 0x14201e590;   // IsA ASBCharacter (actor): its low byte.
constexpr uint64_t kZoneEnvClass = 0x141ff4da0;  // SBZoneEnvActor's class getter.
constexpr uint64_t kZoneEnvSend = 0x1427f5040;   // SBZoneEnvActor's sender (actor, tag, custom).
constexpr uint64_t kZoneEventClass = 0x141a30f00; // SBZoneEventActor's class getter.
// UObject's class (+0x10); UStruct's base chain (+0x30) and its depth (+0x38), as the IsA tests read them.
constexpr size_t kObjectClass = 0x10, kBaseChain = 0x30, kBaseDepth = 0x38;

// ---- The events ----
enum class Kind : uint8_t { none, wave_phase, mob_alive, mob_dead, tachy_down, tachy_up };
inline Kind kind_of(std::string_view tag) {
  if (tag == "SP_WavePhase")
    return Kind::wave_phase;
  if (tag == "SP_MobAlive")
    return Kind::mob_alive;
  if (tag == "SP_MobDead")
    return Kind::mob_dead;
  if (tag == "SP_TachyDown")
    return Kind::tachy_down;
  if (tag == "SP_TachyUp")
    return Kind::tachy_up;
  return Kind::none;
}
inline const char *word(Kind k) {
  switch (k) {
  case Kind::wave_phase:
    return "SP_WavePhase";
  case Kind::mob_alive:
    return "SP_MobAlive";
  case Kind::mob_dead:
    return "SP_MobDead";
  case Kind::tachy_down:
    return "SP_TachyDown";
  case Kind::tachy_up:
    return "SP_TachyUp";
  default:
    return "none";
  }
}

constexpr size_t kCustomChars = 47; // The custom FName's text kept; a longer one reads "None".
// One SP event as Lua gets it: the actor, the tag's kind and the custom name's text (as UE4SS's ToString gave it).
struct Event {
  uint64_t actor = 0;
  Kind kind = Kind::none;
  char custom[kCustomChars + 1] = "None";
};
// The custom text kept in e: "None" when it is empty, too long or holds a character outside ASCII 33 to 126 (a space
// or a newline would break the line).
inline void set_custom(Event &e, std::string_view text) {
  bool ok = !text.empty() && text.size() <= kCustomChars;
  for (const char c : text)
    ok = ok && c > 32 && c < 127;
  if (!ok)
    text = "None";
  std::memcpy(e.custom, text.data(), text.size());
  e.custom[text.size()] = 0;
}

// One event as a sender saw it, every tag queued: the actor and its two FNames (comparison index, then number), their
// text not read. A sender runs on whatever thread SB calls it from: SBO reads no FName text there.
struct Sent {
  uint64_t actor = 0, tag = 0, custom = 0;
};

// The queue between SB's threads (push, inside a sender) and the game thread (take). A push to a full queue is
// dropped and counted: the sender never waits for Lua. It holds every event the senders saw until the game thread
// reads it, SP's or not.
constexpr size_t kSlots = 1024;
class Queue {
public:
  bool push(const Sent &e) {
    std::lock_guard<std::mutex> lock(m_);
    if (count_ == kSlots) {
      ++dropped_;
      return false;
    }
    q_[(head_ + count_++) % kSlots] = e;
    ++pushed_;
    return true;
  }
  bool take(Sent &e) {
    std::lock_guard<std::mutex> lock(m_);
    if (!count_)
      return false;
    e = q_[head_];
    head_ = (head_ + 1) % kSlots, --count_;
    return true;
  }
  void clear() {
    std::lock_guard<std::mutex> lock(m_);
    head_ = count_ = 0;
  }
  uint64_t pushed() {
    std::lock_guard<std::mutex> lock(m_);
    return pushed_;
  }
  uint64_t dropped() {
    std::lock_guard<std::mutex> lock(m_);
    return dropped_;
  }

private:
  std::mutex m_;
  Sent q_[kSlots];
  size_t head_ = 0, count_ = 0;
  uint64_t pushed_ = 0, dropped_ = 0;
};

// The next SP event out of q, on the game thread: text(name, out, cap, n) reads an FName's text (false when it
// cannot). An event with another tag or an unreadable one is taken and left. An unreadable custom name reads "None".
// False once q is empty.
template <class Text> bool take_event(Queue &q, Text &&text, Event &e) {
  Sent s;
  char t[64];
  size_t n = 0;
  while (q.take(s)) {
    if (!text(s.tag, t, sizeof t, n))
      continue;
    const Kind k = kind_of(std::string_view(t, n));
    if (k == Kind::none)
      continue;
    e = Event();
    e.actor = s.actor, e.kind = k;
    set_custom(e, text(s.custom, t, sizeof t, n) ? std::string_view(t, n) : std::string_view());
    return true;
  }
  return false;
}

// One event as Lua reads it: "<tag> <actor address, decimal> <custom>\n".
inline std::string line(const Event &e) {
  return std::string(word(e.kind)) + " " + std::to_string(e.actor) + " " + e.custom + "\n";
}

// sbo_sp_show's answer, one byte a call, as the DLL links no Lua: Lua passes kPipeArgs arguments and the result count
// is the next byte of the current line (ASCII 1 to 127, the line ends with 10), or 0 once no event waits.
constexpr int kPipeArgs = 127;
class Pipe {
public:
  template <class Take> int next(Take &&take) {
    if (at_ >= text_.size()) {
      Event e;
      if (!take(e))
        return 0;
      text_ = line(e), at_ = 0;
    }
    return static_cast<unsigned char>(text_[at_++]);
  }

private:
  std::string text_;
  size_t at_ = 0;
};

// SP's ask: sbo_sp_show, which SP's host calls at each of its frames (online/modes/sp/legacy/host.lua's frame(); none
// after sbo off, with the SP module off or without SP's scripts). The senders stay in while the last ask came at most
// kAskFrames of sbo_tick's frames ago. main/frame.lua calls sbo_tick, then SP's frame, once each a frame; a map load
// stops both. asked() and frame() run on the game thread, asking() on any.
constexpr uint32_t kAskFrames = 30;
class Ask {
public:
  void asked() { since_ = 0; }
  // One of sbo_tick's frames: true while SP's host asks.
  bool frame() {
    uint32_t s = since_;
    if (s <= kAskFrames)
      since_ = ++s;
    return s <= kAskFrames;
  }
  bool asking() const { return since_ <= kAskFrames; }

private:
  std::atomic<uint32_t> since_{kAskFrames + 1};
};

// sbo-status.txt's spshow line: the hooks' state, the events queued and dropped. idle: SP's host does not ask.
enum class State : uint8_t { waiting, in, refused, off, fault, idle };
inline const char *state_word(State s) {
  switch (s) {
  case State::in:
    return "in";
  case State::refused:
    return "refused";
  case State::off:
    return "off";
  case State::fault:
    return "fault";
  case State::idle:
    return "idle";
  default:
    return "waiting";
  }
}
inline std::string status_line(State s, uint64_t queued, uint64_t dropped) {
  return std::string("spshow=") + state_word(s) + " queued=" + std::to_string(queued) +
         " dropped=" + std::to_string(dropped);
}

} // namespace sbo::spshow
