// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Online joins from the Steam friends list: SBO's connect value "+sbo_follow <token>", where the token is a short-lived
// follow token from the SBO server (the owner's decision D8: no SteamID is published). Steam puts the value on the
// command line when the friend's game is closed, or in GameRichPresenceJoinRequested_t (callback 337) when it runs.
// Stellar Blade build 26123051 reads only "+connect_lobby" and "+connect" from the command line (141606be0, a
// case-insensitive substring search of the whole line) and joins on callback 337 only with "SteamConnectIP="
// (141602f90). So a value of ours never holds either string. Its startup map (UGameInstance::StartGameInstance
// 1441f0f10) never reads the command line, so no word of ours is taken as a map.
// tests/native/online/presence/follow_test.cpp checks this file.
#pragma once

#include <cstddef>
#include <string>
#include <string_view>

namespace sbo::presence {

constexpr std::string_view kFollowWord = "+sbo_follow";
constexpr size_t kMinToken = 16, kMaxToken = 64;

// A follow token: 16 to 64 of A-Z, a-z, 0-9, '-' and '_' (base64url), as the SBO server hands them out.
inline bool token_ok(std::string_view t) {
  if (t.size() < kMinToken || t.size() > kMaxToken)
    return false;
  for (char c : t)
    if (!((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_'))
      return false;
  return true;
}

inline std::string connect_value(std::string_view token) {
  return std::string(kFollowWord) + " " + std::string(token);
}

namespace detail {
template <class Ch> bool has_nocase(std::basic_string_view<Ch> hay, std::string_view needle) {
  if (needle.size() > hay.size())
    return false;
  for (size_t i = 0; i + needle.size() <= hay.size(); ++i) {
    size_t k = 0;
    for (; k < needle.size(); ++k) {
      Ch c = hay[i + k];
      if (c >= 'A' && c <= 'Z')
        c = Ch(c - 'A' + 'a');
      if (c != Ch(needle[k]))
        break;
    }
    if (k == needle.size())
      return true;
  }
  return false;
}
} // namespace detail

// Whether SBO may put value in its connect key: printable ASCII, at most 255 bytes (m_rgchConnect is char[256]), and
// neither "+connect" nor "SteamConnectIP=", in any case, so the engine's own join paths never act on it.
inline bool safe_connect(std::string_view value) {
  if (value.empty() || value.size() > 255)
    return false;
  for (char c : value)
    if (c < 0x20 || c > 0x7e)
      return false;
  return !detail::has_nocase(value, "+connect") && !detail::has_nocase(value, "steamconnectip=");
}

// The follow token in a command line or a callback 337 connect string: the word after the first "+sbo_follow" that
// stands alone (a space or a quote before it, a space after it), if it is a valid token; else "". Steam appends its
// words after "SB -DistributionPlatform=Steam" (the bootstrap SB.exe passes them through), so the word is found by
// search, never by position.
template <class Ch> std::string follow_token(std::basic_string_view<Ch> line) {
  const size_t n = kFollowWord.size();
  for (size_t at = 0; at + n <= line.size(); ++at) {
    bool word = true;
    for (size_t k = 0; k < n && word; ++k)
      word = line[at + k] == Ch(kFollowWord[k]);
    if (!word || (at > 0 && line[at - 1] != Ch(' ') && line[at - 1] != Ch('"')))
      continue;
    size_t i = at + n;
    if (i >= line.size() || line[i] != Ch(' '))
      continue;
    while (i < line.size() && line[i] == Ch(' '))
      ++i;
    std::string token;
    while (i < line.size() && line[i] != Ch(' ') && line[i] != Ch('"')) {
      if (line[i] < Ch(0x21) || line[i] > Ch(0x7e))
        return "";
      token += char(line[i++]);
    }
    return token_ok(token) ? token : "";
  }
  return "";
}

} // namespace sbo::presence
