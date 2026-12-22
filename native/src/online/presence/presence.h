// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The native part of Presence (online/presence/): what the player's Steam and Discord friends see. Lua
// (online/presence/presence.lua) writes the state to sbo-presence.txt, newest wins; this header reads it. keys.h turns
// it into Steam rich presence keys, discord.h into a Discord activity, follow.h reads +sbo_follow joins.
// tests/native/online/presence/presence_test.cpp checks this file.
#pragma once

#include <cstdint>
#include <string>
#include <string_view>

namespace sbo::presence {

// The owner's Discord application ID (her decision D6: she creates the app and commits its ID here). Empty: the Discord
// part stays off.
constexpr const char *kDiscordAppId = "";

// The state Lua last wrote. Each text is UTF-8 with no line break.
struct State {
  std::string session;       // The Lua run's token (sbo-session.txt): a state from an earlier run is dropped.
  bool steam = false;        // steam_presence=on.
  bool discord = false;      // discord_presence=on.
  bool join = false;         // presence_join=on.
  uint64_t group = 0;        // The lobby's random number (link/protocol.h's kGroupKey), 0 for none: the Steam group.
  int size = 0;              // The group's players, 0 with no group.
  std::string follow;        // The SBO server's follow token while Online (follow.h), empty for none.
  std::string details;       // Discord's first line.
  std::string state;         // Discord's second line, may be empty.
  int64_t start = 0;         // Discord's elapsed clock from this Unix second, 0 for none.
  int party = 0, party_max = 0; // Discord's "(party of party_max)", 0 0 for none.
  std::string image;         // Discord's large image: an asset key of the owner's app, empty for none.
  std::string image_text;    // Its hover text.
};

// A state older than this (ms since Lua last wrote or touched the file) is dropped: the Lua module went off, the mod
// stopped or the game left the world. Lua touches the file every 5 s.
constexpr uint64_t kStaleMs = 15000;

namespace detail {
inline bool whole(std::string_view w, uint64_t hi, uint64_t &out) {
  if (w.empty() || w.size() > 20 || (w.size() > 1 && w[0] == '0'))
    return false;
  uint64_t v = 0;
  for (char c : w) {
    if (c < '0' || c > '9')
      return false;
    const uint64_t d = uint64_t(c - '0');
    if (v > (UINT64_MAX - d) / 10)
      return false;
    v = v * 10 + d;
  }
  if (v > hi)
    return false;
  out = v;
  return true;
}
inline bool flag(std::string_view w, bool &out) {
  if (w != "0" && w != "1")
    return false;
  out = w == "1";
  return true;
}
inline bool text(std::string_view w, size_t max, std::string &out) {
  if (w.size() > max)
    return false;
  for (char c : w)
    if (c == '\r' || c == '\n' || c == '\0')
      return false;
  out.assign(w);
  return true;
}
} // namespace detail

// sbo-presence.txt: a head line "presence 1", then one key=value a line in any order. An unknown key is skipped (a
// newer Lua); a known key with a bad value fails the whole file. true and out filled, or false and out unchanged.
inline bool parse(std::string_view file, State &out) {
  State s;
  size_t at = 0;
  bool head = false;
  while (at < file.size()) {
    size_t end = file.find('\n', at);
    if (end == std::string_view::npos)
      end = file.size();
    std::string_view line = file.substr(at, end - at);
    at = end + 1;
    if (!line.empty() && line.back() == '\r')
      line.remove_suffix(1);
    if (!head) {
      if (line != "presence 1")
        return false;
      head = true;
      continue;
    }
    if (line.empty())
      continue;
    const size_t eq = line.find('=');
    if (eq == std::string_view::npos)
      return false;
    const std::string_view k = line.substr(0, eq), v = line.substr(eq + 1);
    uint64_t n = 0;
    bool ok = true;
    if (k == "session")
      ok = detail::text(v, 64, s.session);
    else if (k == "steam")
      ok = detail::flag(v, s.steam);
    else if (k == "discord")
      ok = detail::flag(v, s.discord);
    else if (k == "join")
      ok = detail::flag(v, s.join);
    else if (k == "group")
      ok = detail::whole(v, UINT64_MAX, s.group);
    else if (k == "size")
      ok = detail::whole(v, 1000, n) && ((s.size = int(n)), true);
    else if (k == "follow")
      ok = detail::text(v, 64, s.follow);
    else if (k == "details")
      ok = detail::text(v, 512, s.details);
    else if (k == "state")
      ok = detail::text(v, 512, s.state);
    else if (k == "start")
      ok = detail::whole(v, 4102444800, n) && ((s.start = int64_t(n)), true); // Up to 2100-01-01.
    else if (k == "party") {
      const size_t slash = v.find('/');
      uint64_t a = 0, b = 0;
      ok = slash != std::string_view::npos && detail::whole(v.substr(0, slash), 1000, a) &&
           detail::whole(v.substr(slash + 1), 1000, b) && a <= b;
      if (ok)
        s.party = int(a), s.party_max = int(b);
    } else if (k == "image")
      ok = detail::text(v, 32, s.image);
    else if (k == "image_text")
      ok = detail::text(v, 512, s.image_text);
    if (!ok)
      return false;
  }
  if (!head)
    return false;
  out = std::move(s);
  return true;
}

// Whether a state still holds: written or touched less than kStaleMs ago, by the Lua run whose token is current.
inline bool fresh(const State &s, uint64_t age_ms, std::string_view current_session) {
  return age_ms < kStaleMs && !s.session.empty() && s.session == current_session;
}

} // namespace sbo::presence
