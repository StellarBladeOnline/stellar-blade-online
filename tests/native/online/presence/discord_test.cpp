// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/presence/discord.h: frames both ways, the handshake, the 128-byte clamp on character bounds, the activity and
// its clear, READY and the answer to our nonce, the 15 s pace and the retry delays.
#include "online/presence/discord.h"

#include <cassert>
#include <cstdio>
#include <string>

using namespace sbo::presence;
using namespace sbo::presence::discord;

int main() {
  const std::string f = frame(kHandshake, "{}");
  assert(f.size() == 10 && f.substr(0, 8) == std::string("\0\0\0\0\2\0\0\0", 8) && f.substr(8) == "{}");
  Reader r;
  uint32_t op = 9;
  std::string json;
  r.add(f.substr(0, 5));
  assert(r.next(op, json) == 0);
  r.add(f.substr(5) + frame(kFrame, "{\"a\":1}"));
  assert(r.next(op, json) == 1 && op == kHandshake && json == "{}");
  assert(r.next(op, json) == 1 && op == kFrame && json == "{\"a\":1}" && r.next(op, json) == 0);
  Reader big;
  big.add(std::string("\1\0\0\0\1\0\1\0", 8)); // 65537 bytes: over kMaxFrame.
  assert(big.next(op, json) == -1);

  assert(handshake("123") == "{\"v\":1,\"client_id\":\"123\"}");
  assert(quoted("a\"b\\c\n") == "\"a\\\"b\\\\c\\u000a\"");

  assert(clamp("Coop") == "Coop" && clamp("x").empty() && clamp("").empty());
  assert(clamp(std::string(200, 'a')).size() == 128);
  std::string jp;
  for (int i = 0; i < 50; ++i)
    jp += "\xe3\x81\x82"; // 150 bytes of 3-byte characters: 42 whole ones fit in 128.
  assert(clamp(jp).size() == 126);
  assert(clamp("ab\xc3\xa9", 3) == "ab"); // A cut character is dropped whole.

  State s;
  assert(activity(s).empty()); // Discord off.
  s.discord = true;
  assert(activity(s).empty()); // No details.
  s.details = "Coop", s.state = "Hosting", s.start = 1795046400, s.group = 0x0123456789abcdefull, s.party = 2,
  s.party_max = 4, s.image = "sbo", s.image_text = "Stellar Blade Online";
  const std::string a = activity(s);
  assert(a == "{\"type\":0,\"details\":\"Coop\",\"state\":\"Hosting\",\"timestamps\":{\"start\":1795046400},"
              "\"assets\":{\"large_image\":\"sbo\",\"large_text\":\"Stellar Blade Online\"},"
              "\"party\":{\"size\":[2,4]}}"); // No party id: the Steam group's value names her Steam account.
  assert(set_activity(42, a, 7) == "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":42,\"activity\":" + a +
                                       "},\"nonce\":\"7\"}");
  State guest = s; // A match: a player count with no group.
  guest.group = 0, guest.party = 5, guest.party_max = 8;
  assert(activity(guest).find(",\"party\":{\"size\":[5,8]}}") != std::string::npos);
  guest.party_max = 0; // A private session: no count.
  assert(activity(guest).find("party") == std::string::npos);
  assert(set_activity(42, "", 8) == "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":42},\"nonce\":\"8\"}");

  assert(ready(R"({"cmd":"DISPATCH","data":{"v":1,"user":{"id":"1","username":"x"}},"evt":"READY","nonce":null})"));
  assert(ready("{\"cmd\" : \"DISPATCH\", \"evt\" : \"READY\"}") && !ready(R"({"cmd":"DISPATCH","evt":"ERROR"})"));
  assert(answer_to(R"({"cmd":"SET_ACTIVITY","data":{},"evt":null,"nonce":"7"})", 7));
  assert(!answer_to(R"({"cmd":"SET_ACTIVITY","nonce":"8"})", 7) && !answer_to(R"({"cmd":"DISPATCH","nonce":"7"})", 7));
  assert(error(R"({"cmd":"SET_ACTIVITY","evt":"ERROR","nonce":"7"})"));
  // A name a player chose never stands for the top-level member: "evt" as a username, a nested "cmd".
  assert(ready(R"({"cmd":"DISPATCH","data":{"user":{"username":"evt","global_name":"cmd"}},"evt":"READY"})"));
  assert(!ready(R"({"cmd":"DISPATCH","data":{"evt":"READY"},"evt":"ERROR"})"));
  assert(!ready(R"({"cmd":"DISPATCH","data":{"user":{"username":"a\"evt\":\"READY"}}})"));
  assert(!answer_to(R"({"cmd":"SET_ACTIVITY","data":{"nonce":"7"},"nonce":"8"})", 7));

  Pace p;
  assert(p.may_send(0));
  p.sent(1000);
  assert(!p.may_send(1000 + kGapMs)); // Waiting for the answer.
  p.answered();
  assert(!p.may_send(1000 + kGapMs - 1) && p.may_send(1000 + kGapMs));
  p.sent(20000);
  assert(!p.may_send(20000 + kAnswerMs - 1) && p.may_send(20000 + kAnswerMs)); // No answer: sent again after 30 s.
  assert(p.may_send(20001, true)); // A clear goes at once, inside the 15 s and while the answer is awaited.
  p.answered();
  assert(p.may_send(20001, true) && !p.may_send(20001));

  Retry t;
  assert(t.due(0));
  t.failed(0);
  assert(!t.due(4999) && t.due(5000) && !t.say());
  t.failed(5000);
  assert(!t.due(34999) && t.due(35000) && !t.say());
  t.failed(35000);
  assert(!t.due(154999) && t.due(155000) && t.say() && !t.say()); // One log line after the 3rd failed try.
  t.failed(155000);
  assert(t.due(275000));
  t.linked();
  assert(t.due(0) && !t.say());
  std::puts("presence_discord_test ok");
}
