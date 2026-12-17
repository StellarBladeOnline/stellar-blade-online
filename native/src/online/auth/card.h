// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online.auth's copy of online/mmo/card.h (December 2026), for the sign-in's 403 banned: online.mmo owns its own; a
// fix here does not reach it.
// The sanction card (SBO-Server's docs/api.md and the sanction card design): what a player sees when staff ban her
// from Online. Its six fields, the rules every reader applies, its JSON form in the 403 banned answer of POST
// /v1/login and the acard= status line Lua reads. The card never holds the staff member's name, SteamID or role. Pure:
// tests/native/online/auth/card_test.cpp checks it.
#pragma once

#include "link/protocol.h" // chat_clean
#include "online/auth/json.h"

#include <cstdint>
#include <map>
#include <string>

namespace sbo::auth {

// kind: 0 kick (staff closed her session, no sanction), 1 ban (a play sanction on her own SteamID), 2 ban_owner (a
// play sanction on the license owner she plays through). until: UTC ms of the end, 0 for a kick, -1 for no end.
// case_id: the case number, 0 for none. rule: the rule of the terms as staff typed it, empty for none. reason: 0 to 200
// bytes; empty when the server's cleaning left nothing, so Lua shows its own words for it.
enum CardKind : uint8_t { kCardKick = 0, kCardBan = 1, kCardBanOwner = 2 };
constexpr int64_t kCardMaxUntil = 9999999999000;      // The latest end the wire and JSON carry, in UTC ms.
constexpr uint64_t kCardMaxCase = 9007199254740991;   // 2^53 - 1: the largest integer JSON carries exactly.
constexpr size_t kCardMaxRule = 16, kCardMaxReason = 200;
struct Card {
  uint8_t kind = kCardKick;
  bool appeal = false;
  int64_t until = 0;
  uint64_t case_id = 0;
  std::string rule, reason;
};
inline const char *card_word(uint8_t kind) {
  return kind == kCardKick ? "kick" : kind == kCardBan ? "ban" : kind == kCardBanOwner ? "ban_owner" : "?";
}

// The rule's characters: 0-9 A-Z a-z . ( ) -, at most kCardMaxRule.
inline bool card_rule_ok(const std::string &rule) {
  if (rule.size() > kCardMaxRule)
    return false;
  for (char c : rule)
    if (!((c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || c == '.' || c == '(' ||
          c == ')' || c == '-'))
      return false;
  return true;
}
// Every range and every rule between the fields (the design's section 2). The reason is one that chat_clean() keeps
// as it is: well-formed UTF-8, no control or invisible character, no space at either end, 0 to 200 bytes.
inline bool card_ok(const Card &c) {
  if (c.kind > kCardBanOwner || c.until < -1 || c.until > kCardMaxUntil || c.case_id > kCardMaxCase ||
      !card_rule_ok(c.rule) || c.reason.size() > kCardMaxReason || chat_clean(c.reason, kCardMaxReason) != c.reason)
    return false;
  if (c.kind == kCardKick)
    return c.until == 0 && !c.appeal;
  if (c.until != -1 && c.until < 1)
    return false;
  if (c.appeal && (c.kind != kCardBan || c.until < 1))
    return false;
  return c.kind != kCardBanOwner || (c.rule.empty() && c.case_id == 0 && !c.appeal);
}

// The card object of a 403 banned answer: {"kind","reason","rule","case","until","appeal"} with the JSON types of the
// design's table. false on a missing field, a wrong type, a value out of range or a broken rule. until -1 is the one
// signed value: json.h's integer() reads digits only.
inline bool card_json(const Value &v, Card &out) {
  std::map<std::string, Value> f;
  if (v.kind != 'o' || !fields(v.text, f))
    return false;
  const auto text = [&f](const char *key, std::string &s) {
    const auto it = f.find(key);
    return it != f.end() && it->second.kind == 's' && (s = it->second.text, true);
  };
  const auto number = [&f](const char *key, int64_t &n) {
    const auto it = f.find(key);
    if (it == f.end())
      return false;
    if (it->second.kind == 'n' && it->second.text == "-1")
      return n = -1, true;
    return integer(it->second, n);
  };
  Card c;
  std::string kind;
  int64_t until = 0, case_id = 0;
  const auto appeal = f.find("appeal");
  if (!text("kind", kind) || !text("reason", c.reason) || !text("rule", c.rule) || !number("until", until) ||
      !number("case", case_id) || case_id < 0 || appeal == f.end() || appeal->second.kind != 'l' ||
      (appeal->second.text != "true" && appeal->second.text != "false"))
    return false;
  c.kind = kind == "kick" ? kCardKick : kind == "ban" ? kCardBan : kind == "ban_owner" ? kCardBanOwner : 0xff;
  c.until = until, c.case_id = uint64_t(case_id), c.appeal = appeal->second.text == "true";
  if (!card_ok(c))
    return false;
  out = std::move(c);
  return true;
}

// <word>=<n> <kind> <appeal 0|1> <until> <case> <rule as hex or -> <reason as hex or ->, or <word>=0 before the first
// card. n counts the cards since the DLL loaded: Lua shows each new one once. No line end.
inline std::string card_line(const char *word, uint32_t n, const Card &c) {
  const auto hex = [](const std::string &s) {
    static const char kDigits[] = "0123456789abcdef";
    std::string out;
    for (unsigned char b : s)
      out += kDigits[b >> 4], out += kDigits[b & 15];
    return out.empty() ? std::string("-") : out;
  };
  if (!n)
    return std::string(word) + "=0";
  return std::string(word) + "=" + std::to_string(n) + " " + card_word(c.kind) + " " + (c.appeal ? "1" : "0") + " " +
         std::to_string(c.until) + " " + std::to_string(c.case_id) + " " + hex(c.rule) + " " + hex(c.reason);
}

} // namespace sbo::auth
