// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The SBO login's state and the gate on Lua's public requests: the server's answer read, when a login is due (first
// sign-in, renewal 30 min before the proof's exp, retry after a failure), the state the status line shows and which
// requests wait for the login. Time on the proof is server time: our clock plus the offset from our proof's iat. The
// glue runs the login; this header has no Windows call and keeps the proof and the token out of every text it makes.
// tests/native/online/auth/login_test.cpp checks it.
#pragma once

#include "link/protocol.h"
#include "online/auth/card.h"
#include "online/auth/jwt.h"

#include <algorithm>
#include <cstdint>
#include <map>
#include <string>
#include <string_view>
#include <vector>

namespace sbo::auth {

// Where the sign-in connects. glue/auth.h reads kEndpoint and nothing else: no setting, file, environment variable or
// command changes it at run time. A release talks TLS to auth.stellarbladeonline.com on port 443. The owner's test
// build (CMake option SBO_AUTH_LOCAL, tools/install.py --auth-local, which --zip refuses) talks plain HTTP to her own
// sbo-api on 127.0.0.1:8787. It sends X-Forwarded-Proto: https itself, standing in for the proxy in front of the
// server. It skips Windows' proxy settings, so the ticket never leaves her PC.
struct Endpoint {
  const char *host;
  uint16_t port;
  bool tls;             // HTTPS; false: plain HTTP.
  bool forwarded_proto; // The client adds X-Forwarded-Proto: https.
  bool system_proxy;    // Windows' proxy settings apply; false: always a direct connection.
};
#ifdef SBO_AUTH_LOCAL
constexpr bool kLocalTest = true;
#else
constexpr bool kLocalTest = false;
#endif
constexpr Endpoint kEndpoint = kLocalTest ? Endpoint{"127.0.0.1", 8787, false, true, false}
                                          : Endpoint{"auth.stellarbladeonline.com", 443, true, false, true};
constexpr char kLoginPath[] = "/v1/login", kJwksPath[] = "/.well-known/jwks.json";
// WinHTTP's redirect policy for every job: WINHTTP_OPTION_REDIRECT_POLICY_NEVER (0; glue/auth.h checks it against
// winhttp.h). WinHTTP's default follows HTTPS to any other HTTPS host and sends a POST body again on 307 and 308. With
// this policy a 3xx comes back as it is and counts as unreachable: the ticket never goes to another host.
constexpr uint32_t kRedirectPolicy = 0;
// kJobMs: how long a sign-in or JWKS job may read. Past it the job stops at its next read with no answer, so a server
// that sends its body one byte at a time cannot hold the login for days.
constexpr uint64_t kJobMs = 60000;
constexpr int64_t kRenewBeforeS = 1800;
// kKeysAgainMs: the least time between two JWKS fetches for a kid our keys lack.
constexpr uint64_t kFirstRetryMs = 30000, kMaxRetryMs = 900000, kTicketMs = 10000, kKeysAgainMs = 600000;
constexpr size_t kMaxBanReason = 60, kMaxCode = 40;

// integrity: the server refused SBO's files (reinstall); update: its version gate refused this SBO (update). Both
// keep public play and Online closed like a ban, until a sign-in passes.
enum class State : uint8_t { off, signing, ok, banned, unreachable, expired, integrity, update };
inline const char *word(State s) {
  static const char *const kWords[] = {"off",         "signing", "ok",        "banned",
                                       "unreachable", "expired", "integrity", "update"};
  return kWords[static_cast<uint8_t>(s)];
}

// retry: the challenge's nonce was unknown, used or too old (challenge_expired): the job asks one new challenge.
enum class Outcome : uint8_t { ok, banned, unreachable, integrity, update, retry };
struct Answer {
  Outcome outcome = Outcome::unreachable;
  std::string proof, token, reason, code; // code: a log word for an unreachable answer.
  std::string parts, version; // integrity: the parts that differ, comma-joined; integrity and update: the version.
  bool has_card = false; // banned: its sanction card read and kept every rule (never a kick in a refusal).
  Card card;
};

// POST kLoginPath's answer. 200 with a string proof and token: ok. 403 with error banned: banned, with the reason
// when it is a string and its sanction card when one reads (card.h). A card of kind ban_owner leaves no reason: a
// license borrower reads owner_body in her language, never the server's English text. 403 integrity: integrity, with its parts and
// version (SBO-Server docs/api.md, "Login challenge"). 403 update_required: update, with its version. 403
// challenge_expired: retry. Anything else: unreachable, code the error string (cleaned, it reaches a log line), else
// "http <status>", else "no answer" for status 0.
inline Answer parse_answer(int http_status, std::string_view body) {
  using jwt_detail::text;
  Answer a;
  std::map<std::string, Value> f;
  const bool read = fields(body, f);
  if (read && http_status == 200 && text(f, "proof", a.proof) && text(f, "token", a.token)) {
    a.outcome = Outcome::ok;
    return a;
  }
  a.proof.clear(), a.token.clear();
  if (read && http_status == 403 && jwt_detail::is(f, "error", "banned")) {
    a.outcome = Outcome::banned;
    text(f, "reason", a.reason);
    const auto card = f.find("card"); // An older server sends none: the banned notice alone.
    a.has_card = card != f.end() && card_json(card->second, a.card) && a.card.kind != kCardKick;
    if (!a.has_card)
      a.card = Card();
    else if (a.card.kind == kCardBanOwner) // The server's fixed English text: Lua says owner_body in her language.
      a.reason.clear();
    return a;
  }
  if (read && http_status == 403 &&
      (jwt_detail::is(f, "error", "integrity") || jwt_detail::is(f, "error", "update_required"))) {
    a.outcome = jwt_detail::is(f, "error", "integrity") ? Outcome::integrity : Outcome::update;
    text(f, "version", a.version);
    a.version = clean(a.version, kMaxBanReason);
    std::vector<std::string> parts;
    if (f.count("parts") && elements(f["parts"].text, parts))
      for (const std::string &p : parts) // Each a JSON string of a few letters: its quotes go, the log reads it.
        if (p.size() > 2 && p.front() == '"' && p.back() == '"')
          a.parts += (a.parts.empty() ? "" : ",") + clean(p.substr(1, p.size() - 2), 8);
    a.code = a.outcome == Outcome::integrity ? "integrity" : "update_required";
    return a;
  }
  if (read && http_status == 403 && jwt_detail::is(f, "error", "challenge_expired")) {
    a.outcome = Outcome::retry;
    a.code = "challenge_expired";
    return a;
  }
  if (read)
    text(f, "error", a.code);
  a.code = clean(a.code, kMaxCode);
  if (a.code.empty())
    a.code = http_status ? "http " + std::to_string(http_status) : "no answer";
  return a;
}

// The endpoint as a URL without a path: https://auth.stellarbladeonline.com, http://127.0.0.1:8787.
inline std::string origin(const Endpoint &e) {
  const bool usual = e.port == (e.tls ? 443 : 80);
  return std::string(e.tls ? "https://" : "http://") + e.host + (usual ? "" : ":" + std::to_string(e.port));
}

// The headers a request adds, each ending in CRLF: the JSON body's type, then X-Forwarded-Proto when e asks for it.
// "" for a GET to the release endpoint.
inline std::string request_headers(const Endpoint &e, bool json_body) {
  return std::string(json_body ? "Content-Type: application/json\r\n" : "") +
         (e.forwarded_proto ? "X-Forwarded-Proto: https\r\n" : "");
}

// The line sbo-link.log gets when the DLL loads, so nobody mistakes the test build for a release. "" in a release.
inline std::string test_build_line() {
  return kLocalTest ? "auth: LOCAL TEST BUILD: the SBO sign-in goes to " + origin(kEndpoint) +
                          ", never to the SBO server"
                    : std::string();
}

class Login {
public:
  // A login is due when it is wanted (or again() holds), none runs, the retry wait has passed and we hold no valid proof
  // or the proof ends within kRenewBeforeS. asked: a call of the Online flow waits for a token (online/entry/api.h).
  // After a ban the server is then asked again at once, so her entry or Try again never meets the retry wait. Lua
  // stops its other callers while the Online flow holds a ban (online/entry/flow.lua).
  bool due(bool wanted, uint64_t now_ms, int64_t unix_s, bool asked = false) const {
    return (wanted || again_) && !running_ && (now_ms >= retry_at_ms_ || (asked && last_ == Last::banned)) &&
           (proof(unix_s).empty() || server_time(unix_s) >= exp_ - kRenewBeforeS);
  }
  bool running() const { return running_; }
  void start(uint64_t) { running_ = true; }
  // iat and exp come from the verified proof.
  void end_ok(std::string proof, std::string token, int64_t iat, int64_t exp, int64_t unix_s) {
    if (ended_stale())
      return;
    proof_ = std::move(proof), token_ = std::move(token), exp_ = exp, offset_ = iat - unix_s;
    running_ = false, last_ = Last::ok, last_at_ = iat, wait_ms_ = 0, retry_at_ms_ = 0, again_ = false;
  }
  // A ban, a file refusal or a version refusal drops the proof and the token (reason: the ban's reason or the
  // version to install); another failure keeps them until exp. retry counts as unreachable.
  void end_failed(Outcome why, std::string reason, uint64_t now_ms, int64_t unix_s) {
    if (ended_stale())
      return;
    running_ = false, reason_ = std::move(reason), last_at_ = server_time(unix_s);
    last_ = why == Outcome::banned      ? Last::banned
            : why == Outcome::integrity ? Last::integrity
            : why == Outcome::update    ? Last::update
                                        : Last::unreachable;
    if (last_ != Last::unreachable) // The server answered: no sign-in again on its own.
      proof_.clear(), token_.clear(), again_ = false;
    wait_ms_ = wait_ms_ ? std::min(wait_ms_ * 2, kMaxRetryMs) : kFirstRetryMs;
    retry_at_ms_ = now_ms + wait_ms_;
  }
  // A new Lua load: the proof, the token and the last result go, the retry wait ends. A login that runs now ends with
  // its result thrown away by end_ok() or end_failed() (its hashes are of the older Lua load). When a sign-in was held
  // or ran, a new one is due at once whether a pass wants it or not (again(), her decision of 2026-12-08): a fresh
  // challenge, the hashes of the new Lua load. A failure the server did not decide keeps it with the usual retry wait.
  void drop() {
    again_ = again_ || running_ || !token_.empty();
    proof_.clear(), token_.clear(), reason_.clear();
    exp_ = 0, last_ = Last::none, wait_ms_ = 0, retry_at_ms_ = 0;
    stale_ = running_;
  }
  // The running login was started before drop(): its result will be thrown away.
  bool stale() const { return stale_; }
  // A new Lua load dropped a sign-in: one is due until a login ends with an answer of the server (see drop()).
  bool again() const { return again_; }
  // The server refused our token (the realm join's 401): the proof and the token count as lapsed, so the next pass
  // signs in again.
  void lapse() { exp_ = 0; }
  // Our proof, or "" when we hold none or it reached its exp.
  std::string proof(int64_t unix_s) const {
    return proof_.empty() || server_time(unix_s) >= exp_ ? std::string() : proof_;
  }
  const std::string &token() const { return token_; }
  const std::string &reason() const { return reason_; }
  // A sign-in refused with a sanction card (the glue calls it after end_failed): kept for the acard= line, counted so
  // Lua shows each refusal's card once. A new Lua load keeps them.
  void carded(const Card &card) { card_ = card, ++cards_; }
  const Card &card() const { return card_; }
  uint32_t cards() const { return cards_; }
  int64_t server_time(int64_t unix_s) const { return unix_s + offset_; }
  State state(int64_t unix_s, bool wanted) const {
    if (!proof(unix_s).empty())
      return State::ok;
    if (running_)
      return State::signing;
    if (!proof_.empty()) // Lapsed.
      return last_ == Last::unreachable && last_at_ >= exp_ ? State::unreachable
             : wanted                                       ? State::expired
                                                            : State::off;
    return last_ == Last::banned        ? State::banned
           : last_ == Last::unreachable ? State::unreachable
           : last_ == Last::integrity   ? State::integrity
           : last_ == Last::update      ? State::update
                                        : State::off;
  }

private:
  bool ended_stale() {
    if (!stale_)
      return false;
    stale_ = running_ = false;
    return true;
  }
  enum class Last : uint8_t { none, ok, banned, unreachable, integrity, update };
  std::string proof_, token_, reason_;
  Card card_;
  uint32_t cards_ = 0;
  int64_t exp_ = 0, offset_ = 0, last_at_ = 0; // last_at_: server time of the last result.
  Last last_ = Last::none;
  bool running_ = false, stale_ = false, again_ = false;
  uint64_t wait_ms_ = 0, retry_at_ms_ = 0;
};

// The requests that wait for the login: host public, list public, match search.
inline bool gated(const Request &r) {
  return (r.command == Command::host && r.who == Who::everyone) ||
         (r.command == Command::list && r.who == Who::everyone && !r.off) ||
         (r.command == Command::match && r.match == MatchAsk::search);
}

// The requests that drop a held public ask.
inline bool drops_held(const Request &r) {
  return r.command == Command::leave || r.command == Command::host || r.command == Command::join ||
         r.command == Command::list || r.command == Command::match;
}

enum class Ask : uint8_t { pass, hold, refuse };
inline Ask ask(const Request &r, const Login &l, uint64_t now_ms, int64_t unix_s) {
  if (!gated(r) || !l.proof(unix_s).empty())
    return Ask::pass;
  return l.running() || l.due(true, now_ms, unix_s) ? Ask::hold : Ask::refuse;
}

// Lua's request of this pass against the held one: a held ask is dropped by a newer host, join, list, match or leave;
// a request that must wait becomes the held one; a refused one is cleared.
inline Ask take(std::string &request, std::string &held, const Login &l, uint64_t now_ms, int64_t unix_s) {
  if (request.empty())
    return Ask::pass;
  const Request r = parse_request(request);
  if (!held.empty() && drops_held(r))
    held.clear();
  const Ask a = ask(r, l, now_ms, unix_s);
  if (a == Ask::hold)
    held = std::move(request);
  if (a != Ask::pass)
    request.clear();
  return a;
}

// The held ask after the login's pass. It waits while the login runs (hold). With no login running and no proof it is
// dropped (refuse). With a proof it becomes Lua's request when Lua sent none this pass (pass), else it waits one more
// pass (hold). pass too when nothing is held.
inline Ask release(std::string &request, std::string &held, const Login &l, int64_t unix_s) {
  if (held.empty())
    return Ask::pass;
  if (l.running())
    return Ask::hold;
  if (l.proof(unix_s).empty()) {
    held.clear();
    return Ask::refuse;
  }
  if (!request.empty())
    return Ask::hold;
  request = std::move(held);
  held.clear();
  return Ask::pass;
}

// A guest who waits for a proof of ours (link/core/proofs.inc's waits_proof()) stops waiting when no login runs and
// none is due: the last one failed and its retry wait runs.
inline bool gives_up(const Login &l, uint64_t now_ms, int64_t unix_s) {
  return !l.running() && !l.due(true, now_ms, unix_s);
}

// Whether a peer's proof that fails with our keys waits for a JWKS fetch (true) or fails (false). kid: the kid it
// names that our keys lack, "" for none. fetching: the kid of the fetch that is due or runs, "" for none. A new fetch
// is asked (fetching = kid) when none is due or runs and kKeysAgainMs passed since the last one began (last_ms; 0:
// never).
inline bool kid_waits(const std::string &kid, std::string &fetching, uint64_t last_ms, uint64_t now_ms) {
  if (kid.empty())
    return false;
  if (kid == fetching)
    return true;
  if (!fetching.empty() || (last_ms && now_ms < last_ms + kKeysAgainMs))
    return false;
  fetching = kid;
  return true;
}

// auth=<state> <asks refused> <bad hosts> <players refused>, plus the ban reason (cleaned to kMaxBanReason) for
// banned, the version for integrity and update. The test build writes auth=local <state> ... No line end.
inline std::string status_line(State s, uint32_t asks, uint32_t hosts, uint32_t players, const std::string &reason) {
  std::string line = std::string(kLocalTest ? "auth=local " : "auth=") + word(s) + " " + std::to_string(asks) + " " +
                     std::to_string(hosts) + " " + std::to_string(players);
  if (const std::string why = clean(reason, kMaxBanReason);
      (s == State::banned || s == State::integrity || s == State::update) && !why.empty())
    line += " " + why;
  return line;
}

} // namespace sbo::auth
