// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The relay's live announcements (realm wire 6's announce), the game's side: a board kept across realm sessions, since
// the relay sends the live ones again after each first hello. An end comes as the same id with a lower to_ms; an
// announcement whose to_ms passed on the PC's UTC clock goes too. The board is written as the ann= line of the realm
// status block (glue/realm.h), which online.mmo reads for online.notices. Pure:
// tests/native/online/mmo/announce_test.cpp checks it.
#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>

namespace sbo::mmo {

constexpr size_t kMaxAnnounces = 8; // Live ones kept; the relay's live cap is at most this.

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
  // Over kMaxAnnounces the one that ends first goes (ties: the lowest id).
  void take(const Announce &a) {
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
      live_.erase(std::min_element(live_.begin(), live_.end(), [](const Announce &x, const Announce &y) {
        return x.to_ms != y.to_ms ? x.to_ms < y.to_ms : x.id < y.id;
      }));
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
  std::vector<Announce> live_; // By id, ascending.
};

} // namespace sbo::mmo
