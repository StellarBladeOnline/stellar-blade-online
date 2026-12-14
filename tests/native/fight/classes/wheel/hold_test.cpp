// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight/classes/wheel/hold.h: the patch's bytes, SB's checks, the detour's decision and the hold from the ask to the
// release.
#include "fight/classes/wheel/hold.h"

#include <array>
#include <atomic>
#include <cassert>
#include <cstring>
#include <initializer_list>

using namespace sbo::class_wheel;

int main() {
  // The patch. The entry's two bytes are the head's, the hop lands on the pad, the trampoline keeps the whole first
  // instruction and goes on at the second one.
  assert(kHead[0] == (kOpenEntry & 0xff) && kHead[1] == kOpenEntry >> 8);
  assert((kOpenHop & 0xff) == 0xeb && kOpen + 2 + int8_t(kOpenHop >> 8) == kOpenPad && kOpen % 16 == 0);
  uint8_t tramp[kOpenTramp];
  trampoline(tramp, 0x1122334455667788);
  const uint8_t want[kOpenTramp] = {0x48, 0x89, 0x5c, 0x24, 0x08, 0x48, 0xb8, 0x88, 0x77,
                                    0x66, 0x55, 0x44, 0x33, 0x22, 0x11, 0xff, 0xe0};
  assert(std::memcmp(tramp, want, sizeof want) == 0 && kOpenResume == 0x141e34d05);
  uint8_t hop[kPadJump], at[kOpenPadSize];
  assert(rel32(hop, 0x140000000, 0x13fff0000) && hop[0] == 0xe9);
  int32_t d = 0;
  std::memcpy(&d, hop + 1, 4);
  assert(0x140000000 + 5 + d == 0x13fff0000 && !rel32(hop, 0x240000000, 0x140000000));
  std::memset(at, 0xcc, sizeof at);
  assert(pad_ready(at, hop));
  std::memcpy(at, hop, sizeof hop);
  assert(pad_ready(at, hop)); // Our own jump from an earlier write.
  at[7] = 0x90;
  assert(!pad_ready(at, hop));
  std::memset(at, 0xcc, sizeof at), at[0] = 0xe9; // Another mod's jump.
  assert(!pad_ready(at, hop));
  // In while asked, out after a tool off, sbo off, a fault or a refusal.
  assert(patch(true, false, false, false, false) == Patch::write);
  assert(patch(true, false, false, false, true) == Patch::keep);
  assert(patch(false, false, false, false, true) == Patch::restore);
  assert(patch(true, true, false, false, true) == Patch::restore);
  assert(patch(true, false, true, false, true) == Patch::restore);
  assert(patch(true, false, false, true, true) == Patch::restore);
  assert(patch(true, false, false, true, false) == Patch::keep);

  // Lua's buttons: a new pad button does not keep the keys out.
  std::atomic<uint16_t> pad{0};
  std::atomic<int> keys[2] = {};
  const std::array<uint8_t, 2> r{82, 84};
  assert(!store(pad, keys, 2, r) && pad == 2 && keys[0] == 82 && keys[1] == 84);
  assert(store(pad, keys, 2, r) && !store(pad, keys, 2, std::array<uint8_t, 2>{82, 0}) && keys[1] == 0);

  // SB's checks, one by one.
  const auto seen = [] {
    Open o;
    o.seen = true;
    return o;
  };
  assert(opens(seen()) && !opens(Open{})); // A null on the way passes the call on.
  Open o = seen();
  o.state = true;
  assert(opens(o)); // Its state object says 1.
  o.state_value = 2;
  assert(!opens(o));
  o = seen(), o.world_busy = 1;
  assert(!opens(o));
  for (const int mode : {2, 4})
    o = seen(), o.mode = mode, assert(!opens(o));
  for (const int mode : {0, 1, 3, 5})
    o = seen(), o.mode = mode, assert(opens(o));
  o = seen(), o.busy = true;
  assert(!opens(o));
  o = seen(), o.gun = true;
  assert(!opens(o));
  o = seen(), o.no_grenade = 1;
  assert(!opens(o));

  // The device: the pad opens first. Only the opener's own button ends a hold, whatever the other device does.
  assert(opener(true, true) == Device::pad && opener(false, true) == Device::key);
  assert(opener(false, false) == Device::none);
  assert(held(Device::key, false, true) && held(Device::key, true, true) && !held(Device::key, true, false));
  assert(held(Device::pad, true, false) && held(Device::pad, true, true) && !held(Device::pad, false, true));
  assert(!held(Device::none, true, true));

  // The detour. reads: how often it made SB's checks.
  int reads = 0;
  const auto fine = [&] { return ++reads, seen(); };
  const auto refused = [&] { return ++reads, Open{}; };
  Hold h;
  assert(!take(h, kGrenades, true, 1000, Device::pad, fine)); // Lua never polled.
  assert(h.poll(1000, true, false) == kNothing);
  assert(!take(h, 1, true, 1000, Device::pad, fine) && !take(h, 3, true, 1000, Device::pad, fine));
  assert(!take(h, kGrenades, false, 1000, Device::pad, fine)); // A tool off or sbo off.
  assert(!take(h, kGrenades, true, 1501, Device::pad, fine));  // No poll for over 500 ms.
  assert(!take(h, kGrenades, true, 1000, Device::none, fine) && reads == 0); // No button of ours is down.
  assert(!take(h, kGrenades, true, 1500, Device::pad, refused) && reads == 1 && !h.busy());
  assert(take(h, kGrenades, true, 1500, Device::pad, fine) && h.busy() && h.device() == Device::pad);
  // Asked: another call is swallowed with no second ask. Then held until the release, each said once.
  assert(take(h, kGrenades, true, 1500, Device::key, refused) && h.device() == Device::pad && reads == 2);
  assert(h.poll(1500, true, true) == kAskedPad && h.poll(1516, true, true) == kHeld);
  assert(take(h, kGrenades, true, 1516, Device::pad, refused) && h.poll(1532, true, true) == kHeld);
  assert(h.poll(1548, true, false) == kReleased && h.poll(1564, true, false) == kNothing && !h.busy());
  // The keyboard's. Another window in front loses the hold.
  assert(take(h, kGrenades, true, 1564, Device::key, fine) && h.poll(1580, true, true) == kAskedKey);
  assert(h.poll(1596, false, true) == kLost && h.poll(1612, true, true) == kNothing);
  // A pad button pressed in a keyboard hold does not end it. The key's release does.
  assert(take(h, kGrenades, true, 1612, Device::key, fine) && h.poll(1612, true, true) == kAskedKey);
  assert(h.poll(1612, true, held(h.device(), true, true)) == kHeld);
  assert(h.poll(1612, true, held(h.device(), true, false)) == kReleased);
  // Lua stopped polling in a hold: SB's wheel opens again, then the next poll loses the hold.
  assert(take(h, kGrenades, true, 1612, Device::key, fine) && h.poll(1628, true, true) == kAskedKey);
  assert(!take(h, kGrenades, true, 2129, Device::key, fine));
  assert(h.poll(2129, true, true) == kLost && h.poll(2145, true, true) == kNothing);
  // A block near the image: the nearest free one below, above it when the memory below is full, none out of reach.
  {
    const uint64_t pad = 0x141e34cf8, grain = 0x10000;
    uint64_t hole = 0, held = 0; // The one free 64 KB block, and a free one nobody can take.
    const auto look = [&](uint64_t p, Region &r) {
      r.free = p == hole || p == held;
      r.first = r.free ? p : p < 0x140000000 ? (p & ~0xfffffull) : p < 0x156000000 ? 0x140000000 : (p & ~0xfffffull);
      r.end = r.free ? p + grain : p < 0x140000000 || p >= 0x156000000 ? (p & ~(grain - 1)) + 0x1800 : 0x156000000;
      return true;
    };
    const auto take = [&](uint64_t p) { return p == hole ? reinterpret_cast<uint8_t *>(p) : nullptr; };
    const auto found = [&](uint64_t at) {
      hole = at;
      return reinterpret_cast<uint64_t>(near_block(pad, grain, look, take));
    };
    uint8_t jmp[16];
    for (const uint64_t at : {0x13fff0000ull, 0x126cf0000ull, 0x1818b0000ull, 0x1bfcf0000ull})
      assert(found(at) == at && rel32(jmp, pad, at));
    held = 0x13fff0000;
    assert(found(0x13ffe0000) == 0x13ffe0000 && found(0x1818b0000) == 0x1818b0000);
    assert(!found(0xc0000000) && !found(0x1c2000000) && !found(0));
  }
  return 0;
}
