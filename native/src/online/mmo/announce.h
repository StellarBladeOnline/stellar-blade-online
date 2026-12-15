// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The relay's live announcements (realm wire 6's announce), the game's side: a board kept across realm sessions, since
// the relay sends the live ones again after each first hello. An end comes as the same id with a lower to_ms; an
// announcement whose to_ms passed on the PC's UTC clock goes too. An end sent while no session is open never comes, so
// a new session's replay settles the board: kReplayMs after its welcome, an announcement held at its open that the
// relay did not send again goes. The board is written as the ann= line of the realm status block (glue/realm.h),
// which online.mmo reads for online.notices. Pure: tests/native/online/mmo/announce_test.cpp checks it.
#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

namespace sbo::mmo {

constexpr size_t kMaxAnnounces = 8; // Live ones kept; the relay's live cap is at most this.
// The replay comes in the rel burst right after the welcome (relay.md). 4 s covers a rel's sends at 0, 0.5, 1.5 and
// 3.5 s.
constexpr uint64_t kReplayMs = 4000;

struct Announce {
  uint32_t id = 0;
  uint8_t level = 0; // 0 info, 1 warn, 2 urgent.
  uint64_t from_ms = 0, to_ms = 0;
  std::string text; // UTF-8, control bytes already turned to '?'.
};

inline const char *level_word(uint8_t level) {
  static const char *const kWords[] = {"info", "warn", "urgent"};
  return level < 3 ? kWords[level] : "?";
}

class Announces {
public:
  // A new id is added. The same id with a lower to_ms is an end: erased. The same id with another to_ms replaces it.
  // Over kMaxAnnounces one the replay has not sent again goes first, then the one that ends first (ties: the lowest
  // id).
  void take(const Announce &a) {
    unsent_.erase(std::remove(unsent_.begin(), unsent_.end(), a.id), unsent_.end());
    const auto at = std::lower_bound(live_.begin(), live_.end(), a.id,
                                     [](const Announce &x, uint32_t id) { return x.id < id; });
    if (at != live_.end() && at->id == a.id) {
      if (a.to_ms < at->to_ms)
        live_.erase(at);
      else
        *at = a;
      return;
    }
    live_.insert(at, a);
    if (live_.size() > kMaxAnnounces)
      live_.erase(std::min_element(live_.begin(), live_.end(), [&](const Announce &x, const Announce &y) {
        const bool ux = unsent(x.id), uy = unsent(y.id);
        if (ux != uy)
          return ux;
        return x.to_ms != y.to_ms ? x.to_ms < y.to_ms : x.id < y.id;
      }));
  }
  // A new realm session opened: every announcement held waits for the relay to send it again.
  void opened() {
    unsent_.clear();
    for (const Announce &a : live_)
      unsent_.push_back(a.id);
    sweep_ms_ = 0;
  }
  // Its welcome at now_ms, the game's clock.
  void welcomed(uint64_t now_ms) { sweep_ms_ = now_ms + kReplayMs; }
  // kReplayMs after the welcome (now_ms, the game's clock): erases every one held at the open that the relay did not
  // send again. It ended while no session heard it.
  void sweep(uint64_t now_ms) {
    if (sweep_ms_ == 0 || now_ms < sweep_ms_)
      return;
    live_.erase(std::remove_if(live_.begin(), live_.end(), [&](const Announce &x) { return unsent(x.id); }),
                live_.end());
    unsent_.clear();
    sweep_ms_ = 0;
  }
  // Erases every announcement whose to_ms is at or before utc_ms.
  void prune(uint64_t utc_ms) {
    live_.erase(std::remove_if(live_.begin(), live_.end(), [&](const Announce &x) { return x.to_ms <= utc_ms; }),
                live_.end());
  }
  // "ann=-", or "ann=" then one record per announcement by id, one space apart:
  // <id>,<level>,<from_ms>,<to_ms>,<lowercase hex of the text>.
  std::string line() const {
    if (live_.empty())
      return "ann=-";
    static const char *const kHex = "0123456789abcdef";
    std::string s = "ann=";
    for (const Announce &a : live_) {
      if (&a != &live_.front())
        s += ' ';
      s += std::to_string(a.id) + ',' + std::to_string(a.level) + ',' + std::to_string(a.from_ms) + ',' +
           std::to_string(a.to_ms) + ',';
      for (unsigned char c : a.text)
        s += kHex[c >> 4], s += kHex[c & 15];
    }
    return s;
  }
  const std::vector<Announce> &live() const { return live_; }

private:
  bool unsent(uint32_t id) const { return std::find(unsent_.begin(), unsent_.end(), id) != unsent_.end(); }

  std::vector<Announce> live_;   // By id, ascending.
  std::vector<uint32_t> unsent_; // Held at a session's open, not sent again yet.
  uint64_t sweep_ms_ = 0;        // When sweep erases them, 0 for never.
};

} // namespace sbo::mmo
