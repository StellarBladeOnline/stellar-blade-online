// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Her declared moves (realm wire 5's travel, anti-cheat stage 6M), free of Windows: what a declaration holds, the
// outbox the game thread fills and the worker drains, the respawn edge and the target of SB's warp record. The game
// thread's part is online/mmo/travel/declare_game.inc; glue/realm.h hands each declaration to the session
// (online/mmo/session.h). tests/native/online/mmo/travel/declare_test.cpp checks it.
#pragma once

#include <array>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace sbo::mmo::travel {

// travel's what (C3): SB's warp, a death's respawn, a map load, an SBO put of EVE, an SP run's move.
enum What : uint8_t { kWarp = 1, kRespawn = 2, kLoad = 3, kPut = 4, kSp = 5 };
inline const char *what_word(uint8_t what) {
  static const char *const kWords[] = {"?", "warp", "respawn", "load", "put", "sp"};
  return what >= kWarp && what <= kSp ? kWords[what] : "?";
}

struct Declare {
  uint8_t what = 0;
  bool has_target = false;
  int32_t x = 0, y = 0, z = 0; // cm, 0 with no target.
};

// The world's camp process type (game/travel.h's kRespawn, world +0x1c4) went from below 2 to 2 or more: a respawn
// request started (the death screen's requests carry type 2). Read each frame, it fires once per camp process: the
// process's end sets it back to 1.
constexpr bool respawn_edge(int32_t before, int32_t now) { return before < 2 && now >= 2; }

// SB's warp record as FUN_141cdfe70 reads it (its second argument, 0x78 bytes, build 26123051): +0x1c the camp's
// FName (index, then number at +0x20; FUN_141cdfbd0 puts the camp travel's alias there, WarpSBActor FUN_141ac3d80
// leaves it 0) and +0x54 the place, three floats (copied to client +0xa4c). A record that names a camp carries no
// place of its own (FUN_141cdfbd0 copies its request's +0x3c there, the zero vector ReturnToCamp passes): no target.
constexpr size_t kRecordCamp = 0x1c, kRecordCampNumber = 0x20, kRecordPlace = 0x54;
inline Declare from_record(const uint8_t *record) {
  Declare d;
  d.what = kWarp;
  uint32_t camp[2];
  float place[3];
  std::memcpy(&camp[0], record + kRecordCamp, 4);
  std::memcpy(&camp[1], record + kRecordCampNumber, 4);
  std::memcpy(place, record + kRecordPlace, sizeof place);
  if (camp[0] || camp[1])
    return d;
  for (float v : place)
    if (!std::isfinite(v) || std::fabs(v) > 2e9f)
      return d;
  // An all-zero place names no target either: the records of FUN_141c32920, FUN_141ca4e60, FUN_141cdbd50,
  // FUN_141e8b030 and FUN_141c32ff0 were not read field by field, and the world's origin is no landing.
  if (place[0] == 0 && place[1] == 0 && place[2] == 0)
    return d;
  d.has_target = true;
  d.x = int32_t(std::lround(place[0])), d.y = int32_t(std::lround(place[1])), d.z = int32_t(std::lround(place[2]));
  return d;
}

// The newest kSlots declarations, written by the game thread (or any thread SB warps on) and read by the worker,
// atomics only: nobody waits. A full outbox drops the oldest; take() counts what it lost. Each slot is a seqlock: odd
// while written, then 2 x (its write number + 1). A slot still being written is left for the next take().
class Outbox {
public:
  static constexpr uint32_t kSlots = 8;
  void push(const Declare &d) {
    const uint32_t n = written_.fetch_add(1, std::memory_order_acq_rel);
    Slot &s = slots_[n % kSlots];
    s.seq.store(2 * n + 1, std::memory_order_relaxed);
    std::atomic_thread_fence(std::memory_order_release);
    s.a.store(uint64_t(d.what) | uint64_t(d.has_target) << 8 | uint64_t(uint32_t(d.x)) << 32,
              std::memory_order_relaxed);
    s.b.store(uint64_t(uint32_t(d.y)) | uint64_t(uint32_t(d.z)) << 32, std::memory_order_relaxed);
    s.seq.store(2 * n + 2, std::memory_order_release);
  }
  // Every whole declaration since the last call, oldest first; dropped: the ones written over before this call read
  // them.
  std::vector<Declare> take(uint32_t &dropped) {
    std::vector<Declare> out;
    dropped = 0;
    const uint32_t end = written_.load(std::memory_order_acquire);
    if (end - read_ > kSlots)
      dropped += end - read_ - kSlots, read_ = end - kSlots;
    for (; read_ != end; ++read_) {
      const Slot &s = slots_[read_ % kSlots];
      const uint32_t want = 2 * read_ + 2, before = s.seq.load(std::memory_order_acquire);
      if (int32_t(before - want) < 0)
        break; // Not whole yet: the next take() reads it.
      const uint64_t a = s.a.load(std::memory_order_relaxed), b = s.b.load(std::memory_order_relaxed);
      std::atomic_thread_fence(std::memory_order_acquire);
      if (before != want || s.seq.load(std::memory_order_relaxed) != before) {
        ++dropped; // Written over.
        continue;
      }
      out.push_back(Declare{uint8_t(a), bool(a >> 8 & 1), int32_t(uint32_t(a >> 32)), int32_t(uint32_t(b)),
                            int32_t(uint32_t(b >> 32))});
    }
    return out;
  }

private:
  struct Slot {
    std::atomic<uint32_t> seq{0};
    std::atomic<uint64_t> a{0}, b{0};
  };
  std::array<Slot, kSlots> slots_;
  std::atomic<uint32_t> written_{0};
  uint32_t read_ = 0; // The worker's own.
};

} // namespace sbo::mmo::travel
