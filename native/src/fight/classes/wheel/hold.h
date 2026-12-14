// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight.classes' copy of online/session/nopause.h's way to write a detour (jump, trampoline, rel32, pad_ready, patch).
// The grenade button held (Ghidra, build 26123051): SB's HUD opens its grenade wheel through FUN_141e34d00,
// void(hud, int kind). The HUD's tick FUN_141e31990 calls it with kind 2 once the button was held long enough. The slot
// widget's way FUN_141e6f830 calls it too. wheel_game.inc puts a detour on its entry while a class is chosen. The
// detour takes the call of kind 2 when SB would open its wheel (opens). It clears the HUD's hold fields as SB's own
// opening does, so the release throws nothing. Then sbo_tool tells Lua, which opens the class wheel. Any doubt passes
// the call on to SB. This part has no Windows call. tests/native/fight/classes/wheel/hold_test.cpp checks it.
#pragma once

#include <climits>
#include <cstddef>
#include <cstdint>
#include <cstring>

namespace sbo::class_wheel {

constexpr uint64_t kOpen = 0x141e34d00; // FUN_141e34d00, 16-byte aligned.
// Its first 32 bytes, read before the first write as the build check: mov [rsp+8],rbx; mov [rsp+0x10],rbp;
// mov [rsp+0x18],rsi; mov [rsp+0x20],r14; push r15; sub rsp,0x30; mov r15d,edx; mov rbp,rcx. None reads rax. The first
// read of rax comes after the call of 0x141a98b50 at 0x141e34d23, which sets it. No jump of the function lands here.
constexpr size_t kHeadSize = 32;
constexpr uint8_t kHead[kHeadSize] = {0x48, 0x89, 0x5c, 0x24, 0x08, 0x48, 0x89, 0x6c, 0x24, 0x10, 0x48,
                                      0x89, 0x74, 0x24, 0x18, 0x4c, 0x89, 0x74, 0x24, 0x20, 0x41, 0x57,
                                      0x48, 0x83, 0xec, 0x30, 0x44, 0x8b, 0xfa, 0x48, 0x8b, 0xe9};
// The 8 bytes before it, 0x141e34cf8 to 0x141e34cff: int3 padding (cc), 13 bytes of it.
constexpr uint64_t kOpenPad = kOpen - 8;
constexpr size_t kOpenPadSize = 8;
// The patch: the pad gets "jmp rel32" to the relay while no thread runs it. One locked 2-byte compare-and-swap then
// turns the entry's first two bytes (48 89) into "jmp short kOpenPad" (eb f6, from 0x141e34d02 back 10 bytes). The
// restore swaps them back. The pad's jump stays.
constexpr uint16_t kOpenEntry = 0x8948, kOpenHop = 0xf6eb; // 48 89 and eb f6 as little-endian 16-bit values.
constexpr size_t kPadJump = 5;
// The first instruction has 5 bytes. The trampoline runs all 5, then jumps to the next one at kOpen + 5.
constexpr size_t kMoved = 5, kFarJump = 12, kOpenTramp = kMoved + kFarJump;
constexpr uint64_t kOpenResume = kOpen + kMoved;
constexpr size_t kOpenTrampAt = 16, kOpenBlock = kOpenTrampAt + kOpenTramp; // The relay at 0.
// mov rax, imm64; jmp rax.
inline void jump(uint8_t *out, uint64_t target) {
  const uint8_t head[2] = {0x48, 0xb8}, tail[2] = {0xff, 0xe0};
  std::memcpy(out, head, 2);
  std::memcpy(out + 2, &target, 8);
  std::memcpy(out + 10, tail, 2);
}
inline void trampoline(uint8_t *out, uint64_t resume) {
  std::memcpy(out, kHead, kMoved);
  jump(out + kMoved, resume);
}
// The pad's "jmp rel32" at from to to, false when to is out of rel32 reach.
inline bool rel32(uint8_t *out, uint64_t from, uint64_t to) {
  const int64_t delta = static_cast<int64_t>(to - (from + kPadJump));
  if (delta < INT32_MIN || delta > INT32_MAX)
    return false;
  const int32_t d = static_cast<int32_t>(delta);
  out[0] = 0xe9;
  std::memcpy(out + 1, &d, 4);
  return true;
}
// The pad before a write: 8 int3 bytes, or our jump (mine) from an earlier write in this run with int3 after it.
inline bool pad_ready(const uint8_t *at, const uint8_t *mine) {
  bool free = true, ours = std::memcmp(at, mine, kPadJump) == 0;
  for (size_t i = 0; i < kOpenPadSize; ++i) {
    free = free && at[i] == 0xcc;
    ours = ours && (i < kPadJump || at[i] == 0xcc);
  }
  return free || ours;
}
// A block for the relay within rel32 reach of at: the nearest free one below it, else the nearest one above it. A game
// that ran a while can have none left on one side. look(address, region) reads the pages about an address, false when
// it cannot. take(address) allocates there, null when it cannot. grain: what a block's address is a multiple of.
constexpr uint64_t kReach = 0x7fff0000;
struct Region {
  uint64_t first = 0, end = 0; // The first byte of its whole allocation, the end of its pages.
  bool free = false;
};
template <class Look, class Take> uint8_t *near_block(uint64_t at, uint64_t grain, Look look, Take take) {
  const uint64_t home = at & ~(grain - 1), lowest = at > kReach + grain ? at - kReach : grain;
  Region r;
  for (uint64_t p = home - grain; p >= lowest && look(p, r);) {
    if (r.free) {
      if (uint8_t *got = take(p))
        return got;
      p -= grain;
    } else if (r.first < lowest + grain) {
      break;
    } else {
      p = (r.first & ~(grain - 1)) - grain;
    }
  }
  for (uint64_t p = home + grain; p + grain <= at + kReach && look(p, r);) {
    if (r.free)
      if (uint8_t *got = take(p))
        return got;
    p = r.free || r.end <= p ? p + grain : (r.end + grain - 1) & ~(grain - 1);
  }
  return nullptr;
}
// What the game thread does with the patch this frame: in while Lua asks it, out after sbo off, a fault or a refusal.
enum class Patch : uint8_t { keep, write, restore };
inline Patch patch(bool want, bool blocked, bool faulted, bool refused, bool patched) {
  const bool on = want && !blocked && !faulted && !refused;
  return on == patched ? Patch::keep : on ? Patch::write : Patch::restore;
}

// What FUN_141e34d00 reads before it opens the wheel of kind 2, in its order.
constexpr uint64_t kWorld = 0x1470373d0; // SB's world object (its getter 0x141a98b50).
constexpr size_t kActors = 0xc8;          // world: SB's actor manager; its array of all actors, their count and the
constexpr size_t kActorsData = 0x28, kActorsCount = 0x30, kActorsIndex = 0x3c; // index of the player's own.
constexpr size_t kActorPart = 0x10;       // actor: the part whose vtable slot +0x80 gives the state object;
constexpr size_t kStateSlot = 0x80, kStateValue = 0x24; // its dword must be 1 when there is one.
constexpr size_t kWorldBusy = 0x350;      // world: a dword above 0 refuses.
constexpr size_t kHudMode = 0x35c;        // hud: mode 2 or 4 refuses.
constexpr uint64_t kActorBusy = 0x141a678e0; // bool(actor): true refuses.
constexpr size_t kModel = 0xe8;           // world: the item model.
constexpr size_t kActorGun = 0x27b0;      // actor: 1 asks SB's gun mode:
constexpr uint64_t kGunMode = 0x142321b70; // object(): its byte +0xaf0 set refuses.
constexpr size_t kGunOn = 0xaf0;
constexpr uint64_t kActorState = 0x141a64e90; // int(actor, state): state 0x44 held refuses.
constexpr int kNoGrenade = 0x44;
constexpr int kGrenades = 2; // The kind of SB's grenade wheel.
// The HUD's hold: a dword of four pressed flags (+0x1c9 is the grenade button's: its release throws), then the hold's
// flag and its seconds. SB clears the first when it opens its wheel. Its tick clears the two others.
constexpr size_t kPressed = 0x1c8, kHoldOn = 0x4d0, kHoldTime = 0x4d4;

// Those reads for one call. seen is false when a pointer on the way was null or not one: the call goes to SB. SB's own
// check that the player owns a grenade (FUN_14bb9c910) is not here: the tools need none.
struct Open {
  bool seen = false, state = false, busy = false, gun = false;
  int32_t state_value = 1, world_busy = 0, mode = 0, no_grenade = 0;
};
inline bool opens(const Open &o) {
  return o.seen && !(o.state && o.state_value != 1) && o.world_busy <= 0 && o.mode != 2 && o.mode != 4 && !o.busy &&
         !o.gun && o.no_grenade <= 0;
}

// The hold from the detour's ask to the button's release, the game thread's alone. sbo_tool polls it each frame.
enum class Device : uint8_t { none, pad, key };
// pad, key: the player's button is down on it. opener: which device a hold is taken for, the pad first. held: whether
// the button of d, the device that opened the hold, is still down. The other device never ends a hold.
inline Device opener(bool pad, bool key) { return pad ? Device::pad : key ? Device::key : Device::none; }
inline bool held(Device d, bool pad, bool key) { return d == Device::pad ? pad : d == Device::key && key; }
// Lua's buttons into the two the game thread reads, all of them each time. True when nothing changed.
template <class Pad, class Key, class Keys>
bool store(Pad &pad, Key (&keys)[2], uint16_t new_pad, const Keys &new_keys) {
  bool same = pad.exchange(new_pad) == new_pad;
  for (size_t i = 0; i < 2; ++i)
    if (keys[i].exchange(new_keys[i]) != new_keys[i])
      same = false;
  return same;
}
// sbo_tool's answers. Each of the asks, released and lost is given once.
enum Answer : int { kNothing = 0, kAskedPad = 1, kAskedKey = 2, kHeld = 3, kReleased = 4, kLost = 5, kAnswers = 5 };
// Armed only while Lua polled in the last 500 ms: a Lua that died or reloads gives SB's wheel back.
constexpr uint64_t kPolledMs = 500;
class Hold {
public:
  bool armed(uint64_t now) const { return polled_ && now - last_ <= kPolledMs; }
  // A hold already taken: a second call in it is swallowed.
  bool busy() const { return state_ != State::idle; }
  Device device() const { return device_; }
  void ask(Device d) { state_ = State::asked, device_ = d; }
  // front: one of SB's windows is in front. down: the button of device() is down.
  int poll(uint64_t now, bool front, bool down) {
    const bool gap = !armed(now);
    polled_ = true, last_ = now;
    if (state_ == State::idle)
      return kNothing;
    if (gap || !front)
      return state_ = State::idle, kLost;
    if (state_ == State::asked)
      return state_ = State::held, device_ == Device::pad ? kAskedPad : kAskedKey;
    if (down)
      return kHeld;
    return state_ = State::idle, kReleased;
  }

private:
  enum class State : uint8_t { idle, asked, held } state_ = State::idle;
  Device device_ = Device::none;
  bool polled_ = false;
  uint64_t last_ = 0;
};
// One call of FUN_141e34d00 on the game thread. ready: Lua asks it and sbo is on. by: which device has the button down.
// open(): the reads above, made only when they decide. Takes the call (true) or passes it on.
template <class Read> bool take(Hold &hold, int kind, bool ready, uint64_t now, Device by, Read &&open) {
  if (kind != kGrenades || !ready || !hold.armed(now))
    return false;
  if (hold.busy())
    return true;
  if (by == Device::none || !opens(open()))
    return false;
  hold.ask(by);
  return true;
}
} // namespace sbo::class_wheel
