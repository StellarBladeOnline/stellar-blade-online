// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The title's Online flow calls the SBO server through this: one call at a time, with the API token of the SBO sign-in,
// which never reaches Lua. Lua asks "entry api <seq> <verb> <path> [<body as hex>]"; only the routes of the Online flow
// pass (SBO-Server docs/api.md: the account ID, the character slots, the Online state, her outfit in Online that
// online/entry/equip.lua puts with PUT /v1/me/equipped, the closet look that online/entry/closet_look.lua puts with
// PUT /v1/me/look, the play rules that online/entry/rules.lua reads with GET
// /v1/rules; also Survival Protocol's five routes that
// online/modes/sp/economy/online.lua calls in Online; also online.notices' GET /v1/announcements, GET /v1/notices and
// POST /v1/appeals through online.entry's entry_api export; also the class record's and the missions' routes that
// fight/classes/online/record.lua and story/escalation/online.lua call through that export, and the raids' that
// world/raids/online/trip.lua calls). The glue posts the call
// (glue/realm.h) and writes the answer to sbo-entry-api.txt as "sbo-api <seq> <status>\n<body>" (status 0: no
// answer). A 401 asks one fresh sign-in, then the same call once more, as online/mmo/name.h does. Pure:
// tests/native/online/entry/api_test.cpp checks it.
#pragma once

#include <cstdint>
#include <string>
#include <string_view>

namespace sbo::entry {

constexpr char kApiFile[] = "sbo-entry-api.txt"; // Beside sbo-request.txt.
constexpr size_t kMaxApiBody = 960; // Its hex and the words before it fit in link/protocol.h's kMaxRequestFile.

// A character id the routes take in their path: 1 to 64 of A-Z, a-z, 0-9, _ and -.
inline bool api_id(std::string_view id) {
  if (id.empty() || id.size() > 64)
    return false;
  for (char c : id)
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '-'))
      return false;
  return true;
}

// Whether verb and path are one of Survival Protocol's routes: GET /v1/me/sp, POST /v1/me/sp/runs, POST
// /v1/me/sp/buy, POST /v1/me/sp/runs/<run>/join and POST /v1/me/sp/runs/<run>/result (<run> as a character id).
inline bool sp_route(std::string_view verb, std::string_view path) {
  constexpr std::string_view kRuns = "/v1/me/sp/runs/";
  if (path == "/v1/me/sp")
    return verb == "GET";
  if (path == "/v1/me/sp/runs" || path == "/v1/me/sp/buy")
    return verb == "POST";
  if (verb != "POST" || path.substr(0, kRuns.size()) != kRuns)
    return false;
  const std::string_view rest = path.substr(kRuns.size());
  const size_t slash = rest.find('/');
  if (slash == std::string_view::npos)
    return false;
  const std::string_view what = rest.substr(slash + 1);
  return api_id(rest.substr(0, slash)) && (what == "join" || what == "result");
}

// A character id of the class and mission routes' query: 16 of 0-9 and a-f (SBO-Server's character_slots.id).
inline bool api_id16(std::string_view id) {
  return id.size() == 16 && id.find_first_not_of("0123456789abcdef") == std::string_view::npos;
}

// Whether verb and path are one of the class record's routes (fight/classes/online/record.lua): GET
// /v1/me/class?character=<id16>, POST /v1/me/class/pick, met, use, steps and respec.
inline bool class_route(std::string_view verb, std::string_view path) {
  constexpr std::string_view kGet = "/v1/me/class?character=", kPost = "/v1/me/class/";
  if (path.substr(0, kGet.size()) == kGet)
    return verb == "GET" && api_id16(path.substr(kGet.size()));
  if (verb != "POST" || path.substr(0, kPost.size()) != kPost)
    return false;
  const std::string_view what = path.substr(kPost.size());
  return what == "pick" || what == "met" || what == "use" || what == "steps" || what == "respec";
}

// Whether verb and path are one of the mission routes (story/escalation/online.lua): GET
// /v1/me/missions?character=<id16>, POST /v1/me/missions/start, done, framing, step, giveup, invite and join.
inline bool mission_route(std::string_view verb, std::string_view path) {
  constexpr std::string_view kGet = "/v1/me/missions?character=", kPost = "/v1/me/missions/";
  if (path.substr(0, kGet.size()) == kGet)
    return verb == "GET" && api_id16(path.substr(kGet.size()));
  if (verb != "POST" || path.substr(0, kPost.size()) != kPost)
    return false;
  const std::string_view what = path.substr(kPost.size());
  return what == "start" || what == "done" || what == "framing" || what == "step" || what == "giveup" ||
         what == "invite" || what == "join";
}

// Whether verb and path are one of the raid routes (world/raids/online/trip.lua): POST /v1/me/raids/start, done and
// giveup.
inline bool raid_route(std::string_view verb, std::string_view path) {
  return verb == "POST" &&
         (path == "/v1/me/raids/start" || path == "/v1/me/raids/done" || path == "/v1/me/raids/giveup");
}

// Whether verb and path are one of the Online flow's routes.
inline bool api_route(std::string_view verb, std::string_view path) {
  constexpr std::string_view kChars = "/v1/me/characters", kOnline = "/v1/me/online?character=";
  if (sp_route(verb, path) || class_route(verb, path) || mission_route(verb, path) || raid_route(verb, path))
    return true;
  if (path == "/v1/me/account")
    return verb == "GET" || verb == "PUT";
  if (path == "/v1/rules")
    return verb == "GET";
  if (path == "/v1/announcements" || path == "/v1/notices") // online.notices: the banner and the Notices page.
    return verb == "GET";
  if (path == "/v1/appeals") // online.notices: her appeal of a sanction that keeps the sign-in.
    return verb == "POST";
  if (path == "/v1/me/equipped") // Her outfit in Online (online/entry/equip.lua).
    return verb == "PUT";
  if (path == "/v1/me/look") // The played character's closet look (online/entry/closet_look.lua).
    return verb == "PUT";
  if (path == kChars)
    return verb == "GET" || verb == "POST";
  if (path.substr(0, kOnline.size()) == kOnline)
    return verb == "GET" && api_id(path.substr(kOnline.size()));
  if (path.size() <= kChars.size() + 1 || path.substr(0, kChars.size() + 1) != "/v1/me/characters/")
    return false;
  const std::string_view rest = path.substr(kChars.size() + 1);
  const size_t slash = rest.find('/');
  if (slash == std::string_view::npos)
    return verb == "DELETE" && api_id(rest);
  const std::string_view what = rest.substr(slash + 1);
  return verb == "POST" && api_id(rest.substr(0, slash)) && (what == "restore" || what == "select");
}

class Api {
public:
  struct Call {
    std::string verb, path, body;
  };

  // Lua's words after "entry api ": "", or why they are refused (the log line says it). A call that waits is refused:
  // Lua asks one at a time.
  std::string ask(std::string_view text) {
    if (busy_)
      return "a call runs";
    size_t a = text.find(' ');
    const std::string_view seq = text.substr(0, a);
    if (seq.empty() || seq.size() > 9 || seq.find_first_not_of("0123456789") != std::string_view::npos)
      return "the call number is not 1 to 9 digits";
    const size_t b = a == std::string_view::npos ? a : text.find(' ', a + 1);
    const std::string_view verb = a == std::string_view::npos ? std::string_view() : text.substr(a + 1, b - a - 1);
    const size_t c = b == std::string_view::npos ? b : text.find(' ', b + 1);
    const std::string_view path = b == std::string_view::npos ? std::string_view() : text.substr(b + 1, c - b - 1);
    if (!api_route(verb, path))
      return "not a route of the Online flow";
    std::string body;
    if (c != std::string_view::npos) {
      const std::string_view hex = text.substr(c + 1);
      if (hex.empty() || hex.size() % 2 || hex.size() > 2 * kMaxApiBody)
        return "the body is not 1 to 960 bytes of hex";
      for (size_t i = 0; i < hex.size(); i += 2) {
        const int hi = digit(hex[i]), lo = digit(hex[i + 1]);
        if (hi < 0 || lo < 0)
          return "the body is not hex";
        body += char(hi << 4 | lo);
      }
    }
    if ((verb == "PUT" || verb == "POST") == body.empty() && path.find("/restore") == std::string_view::npos &&
        path.find("/select") == std::string_view::npos)
      return "a PUT or POST carries a body, a GET or DELETE none";
    call_ = Call{std::string(verb), std::string(path), std::move(body)};
    seq_ = std::string(seq), busy_ = true, posting_ = false, retried_ = false;
    return "";
  }
  // A call waits for the glue: wants the token.
  bool due() const { return busy_ && !posting_; }
  // The call to post now. The glue sends its answer to answer().
  const Call &next() {
    posting_ = true;
    return call_;
  }
  // The answer to the call posted (status 0: no answer); ignored when none was posted. True when it was a 401 for the
  // first time: the glue drops the token, signs in again and the call waits for the new token.
  bool answer(int status, std::string_view body) {
    if (!posting_)
      return false;
    posting_ = false;
    if (status == 401 && !retried_) {
      retried_ = true;
      return true;
    }
    finish(status, body);
    return false;
  }
  // A call that waits for a token which will not come (the sign-in failed): no answer.
  void drop() {
    if (busy_ && !posting_)
      finish(0, "");
  }
  // The answer file once, after a call ended.
  bool take(std::string &file) {
    if (file_.empty())
      return false;
    file = std::move(file_), file_.clear();
    return true;
  }
  // The log line of an answer's status, with the call's verb and path (no body: it may hold her account ID).
  std::string log_line(int status) const {
    return "entry api " + seq_ + ": " + call_.verb + " " + call_.path + ": " +
           (status ? "http " + std::to_string(status) : std::string("no answer"));
  }

private:
  static int digit(char c) { return c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : -1; }
  void finish(int status, std::string_view body) {
    file_ = "sbo-api " + seq_ + " " + std::to_string(status) + "\n" + std::string(body);
    busy_ = false;
  }

  Call call_;
  std::string seq_, file_;
  bool busy_ = false, posting_ = false, retried_ = false;
};

} // namespace sbo::entry
