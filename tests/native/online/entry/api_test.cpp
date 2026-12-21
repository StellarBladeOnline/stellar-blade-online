// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online flow's server calls (online/entry/api.h): only its routes pass, the body as hex, one call at a time, a
// first 401 asks a fresh sign-in and posts the same call again, a second 401 or any other status ends the call into the
// answer file, a dropped call answers 0, the log line names no body. The bug report's POST takes its body from the
// report file the glue reads, only for that route, from 1 byte to 2 MiB, never as hex.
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
  // online.bugreport's report: POST only, the exact path.
  assert(api_route("POST", "/v1/bug-reports") && !api_route("GET", "/v1/bug-reports"));
  assert(!api_route("POST", "/v1/bug-reports/1") && !api_route("PUT", "/v1/bug-reports"));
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

  // The bug report: its body from the report file, read for that route only; never hex, never empty, 2 MiB at most.
  int reads = 0;
  std::string report = "{\"reason\":\"crash\"}";
  const auto file_of = [&] {
    ++reads;
    return report;
  };
  assert(api.ask("14 GET /v1/rules", file_of).empty() && reads == 0);
  api.next();
  api.answer(200, "{}");
  assert(api.ask("15 POST /v1/bug-reports 7b7d", file_of) == "a bug report's body comes in sbo-bug-report.json");
  assert(reads == 0);
  assert(api.ask("15 POST /v1/bug-reports") == "sbo-bug-report.json is not 1 to 2097152 bytes"); // No reader.
  report.clear();
  assert(api.ask("15 POST /v1/bug-reports", file_of) == "sbo-bug-report.json is not 1 to 2097152 bytes");
  report.assign(kMaxReportBody + 1, 'a');
  assert(api.ask("15 POST /v1/bug-reports", file_of) == "sbo-bug-report.json is not 1 to 2097152 bytes");
  assert(reads == 2 && !api.due());
  report.assign(kMaxReportBody, 'a');
  assert(api.ask("16 POST /v1/bug-reports", file_of).empty() && reads == 3);
  c = api.next();
  assert(c.verb == "POST" && c.path == "/v1/bug-reports" && c.body.size() == kMaxReportBody);
  assert(api.answer(401, "{}") && api.next().body.size() == kMaxReportBody); // The same body after a fresh sign-in.
  assert(!api.answer(200, "{\"report\":12}") && api.take(file) && file == "sbo-api 16 200\n{\"report\":12}");
  assert(api.log_line(200) == "entry api 16: POST /v1/bug-reports: http 200");
  std::puts("api_test ok");
}
