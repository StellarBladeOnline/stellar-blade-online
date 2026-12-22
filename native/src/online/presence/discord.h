// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Discord's local RPC over its pipe (\\.\pipe\discord-ipc-0 to -9), written from Discord's RPC documentation: no SDK
// and no third-party code ships. A frame is two little-endian uint32 (opcode, length) and a JSON payload. The client
// sends HANDSHAKE {"v":1,"client_id":...}; Discord answers a FRAME with "evt":"READY". SET_ACTIVITY then needs no
// OAuth (Discord's Social SDK guide: Rich Presence without authentication). This header builds and reads the bytes,
// clamps the texts and paces the updates. The pipe I/O is the Windows part's. READY's data.user (the player's Discord
// id, name and avatar) is never logged or kept: only the event name is read.
// tests/native/online/presence/discord_test.cpp checks this file.
#pragma once

#include "online/presence/presence.h"

#include <cstdint>
#include <cstdio>
#include <string>
#include <string_view>

namespace sbo::presence::discord {

enum Op : uint32_t { kHandshake = 0, kFrame = 1, kClose = 2, kPing = 3, kPong = 4 };
// A frame larger than this from Discord is a fault: the link closes.
constexpr uint32_t kMaxFrame = 64 * 1024;
// Discord's fields: 128 UTF-8 bytes each (discord-rpc's limits; osu measured the same). No non-empty text is shorter
// than 2 characters.
constexpr size_t kMaxText = 128;

inline std::string frame(Op op, std::string_view json) {
  std::string out(8, '\0');
  const uint32_t n = uint32_t(json.size());
  for (int i = 0; i < 4; ++i) {
    out[size_t(i)] = char((uint32_t(op) >> (8 * i)) & 0xff);
    out[size_t(4 + i)] = char((n >> (8 * i)) & 0xff);
  }
  return out + std::string(json);
}

// Bytes read from the pipe, cut into whole frames.
class Reader {
public:
  void add(std::string_view bytes) { buf_ += bytes; }
  // The next whole frame: 1 and op, json filled; 0 while it is incomplete; -1 when its length is over kMaxFrame.
  int next(uint32_t &op, std::string &json) {
    if (buf_.size() < 8)
      return 0;
    auto u32 = [&](size_t at) {
      uint32_t v = 0;
      for (int i = 3; i >= 0; --i)
        v = (v << 8) | uint8_t(buf_[at + size_t(i)]);
      return v;
    };
    const uint32_t n = u32(4);
    if (n > kMaxFrame)
      return -1;
    if (buf_.size() < 8 + size_t(n))
      return 0;
    op = u32(0);
    json.assign(buf_, 8, n);
    buf_.erase(0, 8 + size_t(n));
    return 1;
  }

private:
  std::string buf_;
};

// online.presence's copy of online/staff/staff.h's quoted() (December 2026): online.staff owns its own; a fix there
// does not reach it. A JSON string of t with its quote, backslash and control bytes escaped.
inline std::string quoted(std::string_view t) {
  std::string out = "\"";
  for (char c : t) {
    if (c == '"' || c == '\\') {
      out += '\\', out += c;
    } else if (static_cast<unsigned char>(c) < 0x20) {
      char esc[7];
      std::snprintf(esc, sizeof esc, "\\u%04x", unsigned(static_cast<unsigned char>(c)));
      out += esc;
    } else {
      out += c;
    }
  }
  return out + "\"";
}

// t cut to at most max bytes without splitting a UTF-8 character (a cut one is dropped whole); "" when what is left
// holds fewer than 2 characters.
inline std::string clamp(std::string_view t, size_t max = kMaxText) {
  size_t end = 0, chars = 0;
  while (end < t.size()) {
    const unsigned char c = static_cast<unsigned char>(t[end]);
    const size_t len = c < 0x80 ? 1 : (c >> 5) == 0x6 ? 2 : (c >> 4) == 0xe ? 3 : (c >> 3) == 0x1e ? 4 : 1;
    if (end + len > max || end + len > t.size())
      break;
    end += len, ++chars;
  }
  return chars < 2 ? std::string() : std::string(t.substr(0, end));
}

inline std::string handshake(std::string_view client_id) {
  return "{\"v\":1,\"client_id\":" + quoted(client_id) + "}";
}

// The activity for a state (presence.h), or "" when there is nothing to show (Discord off, no details). The party has a
// size and no id. The Steam group's value there would lead from her Discord account to her Steam account: a Public
// lobby holds it beside her SteamID, and Steam's lobby search finds a lobby by it.
inline std::string activity(const State &s) {
  const std::string details = clamp(s.details), line2 = clamp(s.state);
  if (!s.discord || details.empty())
    return "";
  std::string a = "{\"type\":0,\"details\":" + quoted(details);
  if (!line2.empty())
    a += ",\"state\":" + quoted(line2);
  if (s.start > 0)
    a += ",\"timestamps\":{\"start\":" + std::to_string(s.start) + "}"; // Unix seconds over the RPC pipe.
  const std::string image = clamp(s.image, 32), hover = clamp(s.image_text);
  if (!image.empty()) {
    a += ",\"assets\":{\"large_image\":" + quoted(image);
    if (!hover.empty())
      a += ",\"large_text\":" + quoted(hover);
    a += "}";
  }
  if (s.party_max > 0)
    a += ",\"party\":{\"size\":[" + std::to_string(s.party) + "," + std::to_string(s.party_max) + "]}";
  return a + "}";
}

// SET_ACTIVITY for activity_json (activity()), or the clear when it is "": args with the pid and no activity key.
inline std::string set_activity(uint32_t pid, std::string_view activity_json, uint64_t nonce) {
  std::string args = "{\"pid\":" + std::to_string(pid);
  if (!activity_json.empty())
    args += ",\"activity\":" + std::string(activity_json);
  return "{\"cmd\":\"SET_ACTIVITY\",\"args\":" + args + "},\"nonce\":\"" + std::to_string(nonce) + "\"}";
}

namespace detail {
// The string value of the top-level member name of the JSON object json ("evt", "cmd", "nonce"), "" for none, for a
// value that is not a string or for one with an escape. Nested objects and strings are skipped whole, so a name a
// player chose inside data.user ("evt" as a username) never stands for the real member.
inline std::string member(std::string_view json, std::string_view name) {
  int depth = 0;
  size_t i = 0;
  auto string_end = [&](size_t open) { // The index after the closing quote of the string opening at open, or npos.
    for (size_t k = open + 1; k < json.size(); ++k) {
      if (json[k] == '\\')
        ++k;
      else if (json[k] == '"')
        return k + 1;
    }
    return std::string_view::npos;
  };
  auto skip_space = [&](size_t k) {
    while (k < json.size() && (json[k] == ' ' || json[k] == '\t' || json[k] == '\n' || json[k] == '\r'))
      ++k;
    return k;
  };
  while (i < json.size()) {
    const char c = json[i];
    if (c == '{' || c == '[') {
      ++depth, ++i;
    } else if (c == '}' || c == ']') {
      --depth, ++i;
    } else if (c == '"') {
      const size_t end = string_end(i);
      if (end == std::string_view::npos)
        return "";
      const size_t colon = skip_space(end);
      if (depth == 1 && colon < json.size() && json[colon] == ':' && json.substr(i + 1, end - i - 2) == name) {
        const size_t v = skip_space(colon + 1);
        if (v >= json.size() || json[v] != '"')
          return "";
        const size_t vend = string_end(v);
        if (vend == std::string_view::npos)
          return "";
        const std::string_view value = json.substr(v + 1, vend - v - 2);
        return value.find('\\') == std::string_view::npos ? std::string(value) : std::string();
      }
      i = end;
    } else {
      ++i;
    }
  }
  return "";
}
} // namespace detail

inline bool ready(std::string_view json) {
  return detail::member(json, "evt") == "READY" && detail::member(json, "cmd") == "DISPATCH";
}
// Discord's answer to our SET_ACTIVITY with this nonce ("evt":"ERROR" when it refused).
inline bool answer_to(std::string_view json, uint64_t nonce) {
  return detail::member(json, "cmd") == "SET_ACTIVITY" && detail::member(json, "nonce") == std::to_string(nonce);
}
inline bool error(std::string_view json) { return detail::member(json, "evt") == "ERROR"; }

// One update per 15 s at most, the newest activity winning. None goes while the last one waits for its answer (up to
// 30 s). No current Discord page states a rate for the pipe: the gateway allows 5 per 20 s, the removed discord-rpc
// How-To 1 per 15 s; this pace meets both. A clear waits for neither: a player who turns presence off is gone from
// Discord at once.
constexpr uint64_t kGapMs = 15000, kAnswerMs = 30000;
class Pace {
public:
  bool may_send(uint64_t now_ms, bool clear = false) const {
    if (clear)
      return true;
    if (waiting_ && now_ms < sent_ + kAnswerMs)
      return false;
    return !sent_once_ || now_ms >= sent_ + kGapMs;
  }
  void sent(uint64_t now_ms) { sent_ = now_ms, sent_once_ = true, waiting_ = true; }
  void answered() { waiting_ = false; }
  void reset() { *this = Pace(); }

private:
  uint64_t sent_ = 0;
  bool sent_once_ = false, waiting_ = false;
};

// Tries to reach Discord: after a pipe that would not open, broke, or gave no READY within kReadyMs, the next try
// waits 5 s, then 30 s, then 120 s each time. Under a Proton bridge (rpc-bridge, GE-Proton's PROTON_DISCORD_BRIDGE) the
// pipe opens even with Discord closed and the bridge may exit: an open pipe proves nothing until READY. say() is true
// once, after the 3rd failed try, for the one log line.
constexpr uint64_t kReadyMs = 5000;
class Retry {
public:
  bool due(uint64_t now_ms) const { return now_ms >= next_; }
  void failed(uint64_t now_ms) {
    static constexpr uint64_t kWait[] = {5000, 30000, 120000};
    next_ = now_ms + kWait[fails_ < 2 ? fails_ : 2];
    ++fails_;
  }
  void linked() { fails_ = 0, said_ = false, next_ = 0; }
  bool say() {
    if (fails_ < 3 || said_)
      return false;
    return said_ = true;
  }

private:
  uint64_t next_ = 0;
  unsigned fails_ = 0;
  bool said_ = false;
};

} // namespace sbo::presence::discord
