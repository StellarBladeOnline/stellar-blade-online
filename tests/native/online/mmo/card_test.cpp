// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/card.h: the card object of sbo-api's 403 banned read with each range and each rule between its fields,
// the signed until -1, the rcard= line; a mute's card and the rmute= line. The wire's card is in wire_test.cpp, the realm
// join's in join_test.cpp.
#include "online/mmo/card.h"

#include <cassert>
#include <cstdio>
#include <string>

using namespace sbo::mmo;

namespace {
bool read(const std::string &object, Card &c) {
  std::map<std::string, Value> f;
  return fields(R"({"card":)" + object + "}", f) && card_json(f["card"], c);
}
std::string card(const char *kind, const char *reason, const char *rule, const char *case_id, const char *until,
                 const char *appeal) {
  return std::string(R"({"kind":")") + kind + R"(","reason":")" + reason + R"(","rule":")" + rule +
         R"(","case":)" + case_id + R"(,"until":)" + until + R"(,"appeal":)" + appeal + "}";
}
} // namespace

int main() {
  Card c;
  assert(read(card("ban", "Speed hack in a PvP match", "4.2", "12", "1764724800000", "true"), c));
  assert(c.kind == kCardBan && c.appeal && c.until == 1764724800000 && c.case_id == 12 && c.rule == "4.2" &&
         c.reason == "Speed hack in a PvP match");
  assert(card_line("rcard", 3, c) ==
         "rcard=3 ban 1 1764724800000 12 342e32 5370656564206861636b20696e206120507650206d61746368");
  assert(card_line("rcard", 0, c) == "rcard=0");
  assert(read(card("ban_owner", "x", "", "0", "-1", "false"), c) && c.kind == kCardBanOwner && c.until == -1);
  assert(card_line("rcard", 1, c) == "rcard=1 ban_owner 0 -1 0 - 78");
  assert(read(card("kick", "x", "", "0", "0", "false"), c) && c.kind == kCardKick);
  assert(read(card("ban", std::string(200, 'a').c_str(), "A.b(1)-2", "9007199254740991", "9999999999000", "true"), c));
  // An empty reason: the server's cleaning left nothing. Lua shows its own words for it. The line writes it as -.
  assert(read(card("ban", "", "", "0", "-1", "false"), c) && c.reason.empty());
  assert(card_line("rcard", 2, c) == "rcard=2 ban 0 -1 0 - -");
  for (const std::string &bad : {
           card("kick", "x", "", "0", "5", "false"),                  // A kick with an end.
           card("kick", "x", "", "0", "0", "true"),                   // A kick with an appeal.
           card("ban", "x", "", "0", "0", "false"),                   // A ban with until 0.
           card("ban", "x", "", "0", "-2", "false"),                  // until below -1.
           card("ban", "x", "", "0", "9999999999001", "false"),       // until over its bound.
           card("ban", "x", "", "9007199254740992", "-1", "false"),   // case over 2^53 - 1.
           card("ban", "x", "", "-1", "-1", "false"),                 // A negative case.
           card("ban", "x", "", "0", "-1", "true"),                   // An appeal with no end.
           card("ban_owner", "x", "4.2", "0", "-1", "false"),         // ban_owner with a rule.
           card("ban_owner", "x", "", "7", "-1", "false"),            // ban_owner with a case.
           card("ban_owner", "x", "", "0", "5", "true"),              // ban_owner with an appeal.
           card("ban", "x", "4!2", "0", "-1", "false"),               // A rule byte outside the set.
           card("ban", "x", "12345678901234567", "0", "-1", "false"), // A rule over 16 bytes.
           card("ban", std::string(201, 'a').c_str(), "", "0", "-1", "false"), // A reason over 200 bytes.
           card("ban", " x", "", "0", "-1", "false"),                 // A space chat_clean() trims.
           card("ban", "a\\u200bb", "", "0", "-1", "false"),          // U+200B.
           card("warn", "x", "", "0", "-1", "false"),                 // An unknown kind.
           card("mute", "x", "", "0", "-1", "false"),                 // A mute: the relay's mute message only.
           card("ban", "x", "", "0", "-1", "\"true\""),               // appeal as a string.
           card("ban", "x", "", "0", "\"-1\"", "false"),              // until as a string.
           card("ban", "x", "", "0", "-1.0", "false"),                // until not an integer.
           std::string(R"({"kind":"ban","reason":"x","rule":"","case":0,"until":-1})"), // No appeal.
           std::string(R"("ban")"),                                   // Not an object.
       })
    assert(!read(bad, c));

  // A mute's card (wire 8): it ends at a time or never, with no appeal. Its rule and case stay.
  const Card mute{kCardMute, false, 1795651200000, 31, "2.1", "Spamming the channel"};
  assert(card_ok(mute) && card_ok(Card{kCardMute, false, -1, 0, "", ""}));
  assert(!card_ok(Card{kCardMute, false, 0, 0, "", "x"}) && !card_ok(Card{kCardMute, true, 1, 0, "", "x"}));
  assert(!card_ok(Card{4, false, -1, 0, "", "x"}) && std::string(card_word(kCardMute)) == "mute");
  // The rmute= line: none yet, a mute with its card, then its end. The count says which one is new.
  assert(mute_line(0, false, Card()) == "rmute=0");
  assert(mute_line(1, true, mute) == "rmute=1 mute 0 1795651200000 31 322e31 5370616d6d696e6720746865206368616e6e656c");
  assert(mute_line(2, false, mute) == "rmute=2 end");
  assert(mute_line(3, true, Card{kCardMute, false, -1, 0, "", ""}) == "rmute=3 mute 0 -1 0 - -");
  std::puts("mmo_card_test ok");
}
