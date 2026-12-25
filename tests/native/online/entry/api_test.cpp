// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online flow's server calls (online/entry/api.h): only its routes pass, the body as hex, one call at a time, a
// first 401 asks a fresh sign-in and posts the same call again, a second 401 or any other status ends the call into the
// answer file, a dropped call answers 0, the log line names no body.
#include "online/entry/api.h"

#include <cassert>
#include <cstdio>
#include <string>

using namespace sbo::entry;

int main() {
  // The routes.
  assert(api_route("GET", "/v1/me/account") && api_route("PUT", "/v1/me/account"));
  assert(!api_route("POST", "/v1/me/account") && !api_route("DELETE", "/v1/me/account"));
  assert(api_route("GET", "/v1/me/characters") && api_route("POST", "/v1/me/characters"));
  assert(api_route("DELETE", "/v1/me/characters/c-12_a") && !api_route("GET", "/v1/me/characters/c1"));
  assert(api_route("POST", "/v1/me/characters/c1/restore") && api_route("POST", "/v1/me/characters/c1/select"));
  assert(!api_route("POST", "/v1/me/characters/c1/rename") && !api_route("POST", "/v1/me/characters//select"));
  assert(!api_route("DELETE", "/v1/me/characters/") && !api_route("DELETE", "/v1/me/characters/a b"));
  assert(!api_route("DELETE", "/v1/me/characters/" + std::string(65, 'a')));
  assert(api_route("GET", "/v1/me/online?character=c1") && !api_route("GET", "/v1/me/online?character="));
  assert(!api_route("GET", "/v1/me/online?character=c1&x=1") && !api_route("GET", "/v1/me/online"));
  // Her outfit in Online (online/entry/equip.lua): PUT only, no other verb, no other path.
  assert(api_route("PUT", "/v1/me/equipped") && !api_route("GET", "/v1/me/equipped") &&
         !api_route("POST", "/v1/me/equipped") && !api_route("PUT", "/v1/me/equipped/x"));
  // The closet look (online/entry/closet_look.lua): PUT only, the exact path.
  assert(api_route("PUT", "/v1/me/look") && !api_route("GET", "/v1/me/look") &&
         !api_route("POST", "/v1/me/look") && !api_route("PUT", "/v1/me/look/x"));
  assert(!api_route("POST", "/v1/me/online/changes")); // Gains are the server's (stage 1): never from the game.
  // The play rules (online/entry/rules.lua): GET only, the exact path.
  assert(api_route("GET", "/v1/rules") && !api_route("PUT", "/v1/rules") && !api_route("POST", "/v1/rules"));
  assert(!api_route("GET", "/v1/rules/1") && !api_route("GET", "/v1/rules?x=1"));
  // online.notices' reads: GET only, the exact paths.
  assert(api_route("GET", "/v1/announcements") && api_route("GET", "/v1/notices"));
  assert(!api_route("POST", "/v1/notices") && !api_route("PUT", "/v1/announcements"));
  assert(!api_route("GET", "/v1/notices?all=1") && !api_route("GET", "/v1/announcements/1"));
  // Her appeal (online.notices): POST only, the exact path.
  assert(api_route("POST", "/v1/appeals") && !api_route("GET", "/v1/appeals"));
  assert(!api_route("POST", "/v1/appeals/1") && !api_route("PUT", "/v1/appeals"));
  assert(!api_route("POST", "/v1/reports")); // Reports stay outside the game's client.
  assert(!api_route("GET", "/v1/me/name") && !api_route("GET", "/v1/staff/me") && !api_route("POST", "/v1/login"));
  // Survival Protocol's routes (online/modes/sp/economy/online.lua): each verb and shape, nothing else under /v1/me/sp.
  assert(api_route("GET", "/v1/me/sp") && !api_route("POST", "/v1/me/sp") && !api_route("GET", "/v1/me/sp/"));
  assert(api_route("POST", "/v1/me/sp/runs") && !api_route("GET", "/v1/me/sp/runs"));
  assert(api_route("POST", "/v1/me/sp/buy") && !api_route("GET", "/v1/me/sp/buy"));
  assert(api_route("POST", "/v1/me/sp/runs/sp-12/join") && api_route("POST", "/v1/me/sp/runs/sp-12/result"));
  assert(!api_route("GET", "/v1/me/sp/runs/sp-12/result") && !api_route("POST", "/v1/me/sp/runs/sp-12/end"));
  assert(!api_route("POST", "/v1/me/sp/runs/sp-12") && !api_route("POST", "/v1/me/sp/runs//join"));
  assert(!api_route("POST", "/v1/me/sp/runs/a b/join") && !api_route("POST", "/v1/me/sp/runs/sp-1/join/x"));
  assert(!api_route("POST", "/v1/me/sp/grant") && !api_route("DELETE", "/v1/me/sp"));
  // The class record's routes (fight/classes/online/record.lua): GET with a 16 hex id, the five POSTs, nothing else.
  assert(api_route("GET", "/v1/me/class?character=0123456789abcdef"));
  assert(!api_route("GET", "/v1/me/class?character=0123456789abcde") && !api_route("GET", "/v1/me/class?character="));
  assert(!api_route("GET", "/v1/me/class?character=0123456789ABCDEF") && !api_route("POST", "/v1/me/class"));
  assert(!api_route("GET", "/v1/me/class?character=0123456789abcdef&x=1") && !api_route("GET", "/v1/me/class"));
  assert(api_route("POST", "/v1/me/class/pick") && api_route("POST", "/v1/me/class/met"));
  assert(api_route("POST", "/v1/me/class/use") && api_route("POST", "/v1/me/class/steps"));
  assert(api_route("POST", "/v1/me/class/respec") && !api_route("GET", "/v1/me/class/pick"));
  assert(!api_route("POST", "/v1/me/class/grant") && !api_route("POST", "/v1/me/class/pick/x"));
  // The mission routes (story/escalation/online.lua): GET with a 16 hex id, the seven POSTs, nothing else.
  assert(api_route("GET", "/v1/me/missions?character=0123456789abcdef"));
  assert(!api_route("GET", "/v1/me/missions?character=c1") && !api_route("POST", "/v1/me/missions"));
  assert(api_route("POST", "/v1/me/missions/start") && api_route("POST", "/v1/me/missions/done"));
  assert(api_route("POST", "/v1/me/missions/framing") && !api_route("GET", "/v1/me/missions/start"));
  assert(!api_route("POST", "/v1/me/missions/mark") && !api_route("DELETE", "/v1/me/missions/start"));
  // The Online raids (world/raids/online/trip.lua).
  assert(api_route("POST", "/v1/me/raids/start") && api_route("POST", "/v1/me/raids/done"));
  assert(api_route("POST", "/v1/me/raids/giveup") && !api_route("GET", "/v1/me/raids/start"));
  assert(!api_route("POST", "/v1/me/raids") && !api_route("POST", "/v1/me/raids/start/x"));
  for (const char *what : {"step", "giveup", "invite", "join"})
    assert(api_route("POST", std::string("/v1/me/missions/") + what) &&
           !api_route("GET", std::string("/v1/me/missions/") + what));
  assert(!api_route("POST", "/v1/me/missions/joined") && !api_route("POST", "/v1/me/missions/step/1"));

  Api api;
  std::string file;
  // Refusals: no route, a bad number, bad hex, a GET with a body, a PUT without one.
  assert(api.ask("1 GET /v1/me/name") == "not a route of the Online flow");
  assert(api.ask("x GET /v1/me/account") == "the call number is not 1 to 9 digits");
  assert(api.ask("1234567890 GET /v1/me/account") == "the call number is not 1 to 9 digits");
  assert(api.ask("1 PUT /v1/me/account 7g") == "the body is not hex");
  assert(api.ask("1 PUT /v1/me/account 7") == "the body is not 1 to 960 bytes of hex");
  assert(api.ask("1 GET /v1/me/account 7b7d") == "a PUT or POST carries a body, a GET or DELETE none");
  assert(api.ask("1 PUT /v1/me/account") == "a PUT or POST carries a body, a GET or DELETE none");
  assert(!api.due() && !api.take(file));

  // A PUT: the body decoded, one call at a time.
  assert(api.ask("7 PUT /v1/me/account 7b2261223a20317d").empty()); // {"a": 1}
  assert(api.due() && api.ask("8 GET /v1/me/account") == "a call runs");
  Api::Call c = api.next();
  assert(c.verb == "PUT" && c.path == "/v1/me/account" && c.body == "{\"a\": 1}" && !api.due());
  // A first 401: a fresh sign-in, the same call again; the second 401 ends it.
  assert(api.answer(401, "{}") && api.due() && !api.take(file));
  c = api.next();
  assert(c.body == "{\"a\": 1}");
  assert(!api.answer(401, "{\"error\":\"bad_token\"}") && !api.due());
  assert(api.take(file) && file == "sbo-api 7 401\n{\"error\":\"bad_token\"}" && !api.take(file));
  assert(api.log_line(401) == "entry api 7: PUT /v1/me/account: http 401");

  // A 409 ends the call at once; an answer with no call posted is ignored.
  assert(!api.answer(200, "{}"));
  assert(api.ask("9 POST /v1/me/characters/c1/select").empty());
  api.next();
  assert(!api.answer(409, "{\"error\":\"character_deleted\"}"));
  assert(api.take(file) && file == "sbo-api 9 409\n{\"error\":\"character_deleted\"}");

  // A dropped call (the sign-in failed) answers 0; a posted one is not dropped.
  assert(api.ask("10 GET /v1/me/characters").empty());
  api.drop();
  assert(!api.due() && api.take(file) && file == "sbo-api 10 0\n");
  assert(api.log_line(0) == "entry api 10: GET /v1/me/characters: no answer");
  assert(api.ask("11 DELETE /v1/me/characters/c2").empty());
  api.next();
  api.drop();
  assert(!api.take(file));
  assert(!api.answer(200, "{\"character\":{}}") && api.take(file) && file == "sbo-api 11 200\n{\"character\":{}}");

  // The largest body passes, one byte more does not.
  assert(api.ask("12 POST /v1/me/characters " + std::string(2 * kMaxApiBody, 'a')).empty());
  api.next();
  api.answer(0, "");
  assert(api.ask("13 POST /v1/me/characters " + std::string(2 * kMaxApiBody + 2, 'a')) ==
         "the body is not 1 to 960 bytes of hex");
  std::puts("api_test ok");
}
