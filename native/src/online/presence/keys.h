// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Steam rich presence keys from a presence state (presence.h). SBO sets three keys of its own: steam_player_group,
// steam_player_group_size and connect. It leaves steam_display and status to Stellar Blade, which writes them at each
// newly started Adventure activity after it calls ClearRichPresence (SB-Win64-Shipping.exe build 26123051:
// SystemFunc_SetPresence 1422a14c0, the engine's Steam presence setter 1415f2f40 calls ISteamFriends vtable +0x160
// then +0x158). SBO never calls ClearRichPresence: it removes one of its keys by setting it to "". Writer sets only the
// keys whose value changed. Once the read-back finds them gone, it sets all of them again.
// tests/native/online/presence/keys_test.cpp checks this file.
#pragma once

#include "online/presence/follow.h"
#include "online/presence/presence.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <string>
#include <utility>
#include <vector>

namespace sbo::presence {

constexpr const char *kGroupKey = "steam_player_group";
constexpr const char *kGroupSizeKey = "steam_player_group_size";
constexpr const char *kConnectKey = "connect";
// Rich presence limits (Steamworks 1.59 isteamfriends.h): keys 64 bytes, values 256 bytes.
constexpr size_t kMaxValue = 255;

// The group value: "sbo-" and 16 hex digits of FNV-1a 64 over the lobby id's decimal text. Not a secret: it only keeps
// the raw lobby id out of a key any client of the app can read. Invitation and Private lobbies get no group at all
// (Lua writes group=0 for them).
inline std::string group_value(uint64_t lobby) {
  const std::string text = "sbo-group:" + std::to_string(lobby);
  uint64_t h = 1469598103934665603ull;
  for (unsigned char c : text)
    h = (h ^ c) * 1099511628211ull;
  char out[21];
  std::snprintf(out, sizeof out, "sbo-%016llx", static_cast<unsigned long long>(h));
  return out;
}

using Keys = std::array<std::pair<const char *, std::string>, 3>;

// The three keys for a state: each one's value, "" to remove it. Steam off: all removed.
inline Keys steam_keys(const State &s) {
  Keys k{{{kGroupKey, ""}, {kGroupSizeKey, ""}, {kConnectKey, ""}}};
  if (!s.steam)
    return k;
  if (s.group && s.size > 0) {
    k[0].second = group_value(s.group);
    k[1].second = std::to_string(s.size);
  }
  if (s.join && token_ok(s.follow)) {
    const std::string c = connect_value(s.follow);
    if (safe_connect(c))
      k[2].second = c;
  }
  return k;
}

// The keys SBO wrote last, so it writes only what changed.
class Writer {
public:
  // The keys of want whose value differs from the last write, in order. Call wrote() once Steam took them.
  std::vector<std::pair<const char *, std::string>> changes(const Keys &want) const {
    std::vector<std::pair<const char *, std::string>> out;
    for (size_t i = 0; i < want.size(); ++i)
      if (!known_ || want[i].second != last_[i].second)
        out.push_back(want[i]);
    return out;
  }
  void wrote(const Keys &now) { last_ = now, known_ = true; }
  // The game cleared every key (the read-back found the group gone while SBO had one): write them all again.
  void forget() { known_ = false; }
  // The group value SBO last wrote, "" for none: what the read-back compares.
  const std::string &group() const { return last_[0].second; }
  bool known() const { return known_; }

private:
  Keys last_{};
  bool known_ = false;
};

// The read-back of steam_player_group, on its own 2 s timer (a worker pass is 50 ms, or 5 ms while poses stream).
constexpr uint64_t kReadBackMs = 2000;
class ReadBack {
public:
  bool due(uint64_t now_ms) const { return now_ms >= next_; }
  // read: what GetFriendRichPresence(own SteamID, steam_player_group) gave. true when the keys must be written again.
  bool check(uint64_t now_ms, const std::string &read, const Writer &w) {
    next_ = now_ms + kReadBackMs;
    return w.known() && !w.group().empty() && read != w.group();
  }

private:
  uint64_t next_ = 0;
};

} // namespace sbo::presence
