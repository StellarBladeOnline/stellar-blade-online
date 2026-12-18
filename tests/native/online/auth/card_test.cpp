// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online.auth's copy of the sanction card (online/auth/card.h): the card object of the sign-in's 403 banned read with
// each range and each rule between its fields, the signed until -1, the acard= line; the login's answer and its kept
// card (online/auth/login.h).
#include "online/auth/card.h"
#include "online/auth/login.h"

#include <cassert>
#include <cstdio>
#include <string>

using namespace sbo::auth;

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
  assert(card_line("acard", 3, c) ==
         "acard=3 ban 1 1764724800000 12 342e32 5370656564206861636b20696e206120507650206d61746368");
  assert(card_line("acard", 0, c) == "acard=0");
  assert(read(card("ban_owner", "x", "", "0", "-1", "false"), c) && c.kind == kCardBanOwner && c.until == -1);
  assert(card_line("acard", 1, c) == "acard=1 ban_owner 0 -1 0 - 78");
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
           card("ban", "x", "", "0", "-1", "\"true\""),               // appeal as a string.
           card("ban", "x", "", "0", "\"-1\"", "false"),              // until as a string.
           card("ban", "x", "", "0", "-1.0", "false"),                // until not an integer.
           std::string(R"({"kind":"ban","reason":"x","rule":"","case":0,"until":-1})"), // No appeal.
           std::string(R"("ban")"),                                   // Not an object.
       })
    assert(!read(bad, c));
  // The sign-in's 403 banned: the old reason and the card; a refusal's card is never a kick; a bad card is dropped.
  Answer a = parse_answer(403, R"({"error":"banned","reason":"Speed hack","until":1764724800,"card":)" +
                                   card("ban", "Speed hack", "", "3", "1764724800000", "false") + "}");
  assert(a.outcome == Outcome::banned && a.reason == "Speed hack" && a.has_card && a.card.case_id == 3);
  a = parse_answer(403, R"({"error":"banned","reason":"x","card":)" + card("kick", "x", "", "0", "0", "false") + "}");
  assert(a.outcome == Outcome::banned && !a.has_card && a.card.reason.empty());
  a = parse_answer(403, R"({"error":"banned","reason":"x","card":)" + card("ban", "x", "", "0", "0", "false") + "}");
  assert(a.outcome == Outcome::banned && a.reason == "x" && !a.has_card);
  assert(!parse_answer(403, R"({"error":"banned"})").has_card);
  // A license borrower's 403: the server's English reason goes. Lua shows owner_body in her language in its place.
  a = parse_answer(403, std::string(R"({"error":"banned","reason":"The owner of the Steam license you play on is )") +
                            R"(banned from Online.","until":null,"card":)" +
                            card("ban_owner", "x", "", "0", "-1", "false") + "}");
  assert(a.outcome == Outcome::banned && a.has_card && a.card.kind == kCardBanOwner && a.reason.empty());
  // The login keeps the last card and counts them for the acard= line.
  Login l;
  assert(l.cards() == 0 && card_line("acard", l.cards(), l.card()) == "acard=0");
  a = parse_answer(403, R"({"error":"banned","card":)" + card("ban", "x", "", "0", "-1", "false") + "}");
  l.end_failed(Outcome::banned, "x", 1, 1000);
  l.carded(a.card);
  l.carded(a.card);
  assert(l.cards() == 2 && l.card().until == -1);
  assert(card_line("acard", l.cards(), l.card()) == "acard=2 ban 0 -1 0 - 78");
  std::puts("auth_card_test ok");
}
