// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The file check of the SBO sign-in (SBO-Server docs/api.md, "Login challenge"): the server's challenge read, the
// framing of the three hashes and the login body with the version gate's fields. The glue (glue/auth.h) reads the
// files and hashes them with CNG; this header has no Windows call. tests/native/online/auth/integrity_test.cpp checks
// it, with tests/native/online/auth/integrity/, the copy of SBO-Server's fixture.
// The three hashes, each SHA-256 in lower-case hex:
//   dll  = the bytes of StellarBladeOnline.dll, then the nonce as 32 raw bytes.
//   lua  = for each Scripts/ path ending in .lua that sbo-files.txt names, in byte order: path NUL size NUL bytes (a
//          missing file: size 0, no bytes); then the nonce.
//   paks = for each range of the challenge, in its order: path NUL offset NUL count NUL the bytes read (at most
//          kRangeBytes; a missing file reads none); then the nonce.
// The nonce binds the pak ranges and the answer's freshness. It cannot stop an edited DLL that carries the clean
// streams' hash states: the server's grants and relay checks are the real lock.
#pragma once

#include "online/auth/json.h"
#include "online/auth/jwt.h" // jwt_detail::text

#include <algorithm>
#include <cstdint>
#include <map>
#include <string>
#include <string_view>
#include <vector>

namespace sbo::auth {

constexpr uint64_t kRangeBytes = 65536;
constexpr size_t kMaxRanges = 16, kMaxRangePath = 200, kMaxBuildName = 64;
constexpr char kChallengePath[] = "/v1/login/challenge";
constexpr char kFileList[] = "sbo-files.txt"; // In the mod folder: tools/install.py's package() writes it.
constexpr std::string_view kPakFolder = "SB/Content/Paks/~mods/";

struct Range {
  std::string path; // Game-relative, '/' separators, under kPakFolder.
  uint64_t offset = 0;
};
struct Challenge {
  std::string nonce_hex; // 64 lower-case hex digits.
  std::vector<Range> ranges;
};
struct Hashes {
  std::string dll, lua, paks; // Lower-case hex; all empty when no challenge was taken.
};

namespace integrity_detail {
inline bool lower_hex(std::string_view s, size_t n) {
  return s.size() == n &&
         std::all_of(s.begin(), s.end(), [](char c) { return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'); });
}
} // namespace integrity_detail

// A range path the game may read: under kPakFolder, at most kMaxRangePath bytes, no "..", backslash or colon. So the
// server can never make the game read another file.
inline bool pak_path(std::string_view p) {
  return p.size() <= kMaxRangePath && p.size() > kPakFolder.size() && p.substr(0, kPakFolder.size()) == kPakFolder &&
         p.find("..") == std::string_view::npos && p.find('\\') == std::string_view::npos &&
         p.find(':') == std::string_view::npos;
}

// POST kChallengePath's 200 answer: {"nonce":"<64 hex>","ranges":[{"path","offset"}, ...],"expires_in":60}. False for
// any other status, a nonce that is not 64 lower-case hex digits, more than kMaxRanges ranges or a range whose path
// pak_path() refuses or whose offset is not a whole number.
inline bool parse_challenge(int status, std::string_view body, Challenge &out) {
  out = Challenge();
  std::map<std::string, Value> f;
  std::vector<std::string> items;
  if (status != 200 || !fields(body, f) || !jwt_detail::text(f, "nonce", out.nonce_hex) ||
      !integrity_detail::lower_hex(out.nonce_hex, 64) || !f.count("ranges") || f["ranges"].kind != 'a' ||
      !elements(f["ranges"].text, items) || items.size() > kMaxRanges)
    return out = Challenge(), false;
  for (const std::string &item : items) {
    std::map<std::string, Value> r;
    Range range;
    int64_t offset = 0;
    if (!fields(item, r) || !jwt_detail::text(r, "path", range.path) || !pak_path(range.path) || !r.count("offset") ||
        !integer(r["offset"], offset))
      return out = Challenge(), false;
    range.offset = uint64_t(offset);
    out.ranges.push_back(std::move(range));
  }
  return true;
}

// What the sign-in does after POST kChallengePath: answer the challenge parse_challenge() took, post the login without
// the check on a 404 (a server with no challenge route), else stop: no answer, a 429, a 5xx or a body that is no
// challenge. A stop ends the job as unreachable, so the retry wait applies. A login without the check to a server that
// asks one counts as an install with no nonce (an integrity row, a refusal in enforce).
enum class ChallengeStep : uint8_t { answer, plain, stop };
inline ChallengeStep challenge_step(int status, bool parsed) {
  return parsed ? ChallengeStep::answer : status == 404 ? ChallengeStep::plain : ChallengeStep::stop;
}

// A line of sbo-files.txt the Lua hash takes, by SBO-Server's rule: Scripts/<...>.lua with '/' separators, no empty,
// "." or ".." part, no backslash, colon or NUL.
inline bool lua_path(std::string_view rel) {
  const std::string_view head = "Scripts/", tail = ".lua";
  constexpr std::string_view kBad("\\:\0", 3); // A backslash, a colon, a NUL.
  if (rel.size() <= head.size() + tail.size() || rel.substr(0, head.size()) != head ||
      rel.substr(rel.size() - tail.size()) != tail || rel.find_first_of(kBad) != std::string_view::npos)
    return false;
  for (size_t at = 0; at <= rel.size();) {
    const size_t end = std::min(rel.find('/', at), rel.size());
    const std::string_view part = rel.substr(at, end - at);
    if (part.empty() || part == "." || part == "..")
      return false;
    at = end + 1;
  }
  return true;
}

// Byte order, as the server sorts them: "Scripts/A/b.lua" before "Scripts/a/c.lua". Duplicates go.
inline void sort_paths(std::vector<std::string> &paths) {
  std::sort(paths.begin(), paths.end());
  paths.erase(std::unique(paths.begin(), paths.end()), paths.end());
}

// The lines of sbo-files.txt that lua_path() takes, sorted (CR before LF is dropped). A .lua file under Scripts/ that
// the list does not name stays out of the hash: a file a newer build dropped, or one written at run time.
inline std::vector<std::string> listed_lua(std::string_view list) {
  std::vector<std::string> out;
  while (!list.empty()) {
    const size_t end = list.find('\n');
    std::string_view line = list.substr(0, end);
    list = end == std::string_view::npos ? std::string_view() : list.substr(end + 1);
    if (!line.empty() && line.back() == '\r')
      line.remove_suffix(1);
    if (lua_path(line))
      out.emplace_back(line);
  }
  sort_paths(out);
  return out;
}

// path NUL size NUL: what comes before a Lua file's bytes.
inline std::string file_head(std::string_view path, uint64_t size) {
  return std::string(path) + '\0' + std::to_string(size) + '\0';
}
// path NUL offset NUL count NUL: what comes before a range's bytes.
inline std::string range_head(std::string_view path, uint64_t offset, uint64_t length) {
  return std::string(path) + '\0' + std::to_string(offset) + '\0' + std::to_string(length) + '\0';
}
// How many bytes a range reads in a file of size bytes.
inline uint64_t range_count(uint64_t size, uint64_t offset) {
  return offset < size ? std::min(kRangeBytes, size - offset) : 0;
}

// The Lua stream before the nonce, given to add(std::string_view) piece by piece. paths: listed_lua()'s. read(path,
// std::string &bytes) reads a file of the mod folder; false when it is missing (size 0, no bytes).
template <class Read, class Add> void lua_stream(const std::vector<std::string> &paths, Read read, Add add) {
  std::string bytes;
  for (const std::string &path : paths) {
    if (!read(path, bytes))
      bytes.clear();
    add(file_head(path, bytes.size()));
    add(bytes);
  }
}
// The pak stream before the nonce. read(path, offset, std::string &bytes) reads range_count() bytes of a
// game-relative file at offset; none when the file is missing.
template <class Read, class Add> void pak_stream(const Challenge &c, Read read, Add add) {
  std::string bytes;
  for (const Range &r : c.ranges) {
    if (!read(r.path, r.offset, bytes))
      bytes.clear();
    add(range_head(r.path, r.offset, bytes.size()));
    add(bytes);
  }
}

// The nonce's 32 raw bytes, or "" when it is not 64 lower-case hex digits.
inline std::string nonce_bytes(std::string_view hex) {
  if (!integrity_detail::lower_hex(hex, 64))
    return std::string();
  std::string out;
  for (size_t i = 0; i < 64; i += 2) {
    const auto nib = [](char c) { return c <= '9' ? c - '0' : c - 'a' + 10; };
    out += char(nib(hex[i]) << 4 | nib(hex[i + 1]));
  }
  return out;
}

// The build name the sign-in reports: SBO_VERSION (git describe) when it is 1 to kMaxBuildName of 0-9 A-Z a-z . _ +
// -, the first a letter or a digit (SBO-Server's rule), else "dev". The server finds its copy of that build by this
// name.
inline std::string build_name(std::string_view version) {
  const auto alnum = [](char c) { return (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z'); };
  const bool ok = !version.empty() && version.size() <= kMaxBuildName && alnum(version[0]) &&
                  std::all_of(version.begin(), version.end(),
                              [&](char c) { return alnum(c) || c == '.' || c == '_' || c == '+' || c == '-'; });
  return ok ? std::string(version) : std::string("dev");
}

// The version gate's fields (SBO-Server docs/api.md, "POST /v1/login"): mod is SBO_VERSION's x.y.z, stamp and image
// the game exe's TimeDateStamp and SizeOfImage as %08x, sbo_build build_name()'s.
struct Gate {
  std::string mod;
  int protocol = 0;
  uint32_t steam_build = 0;
  std::string stamp, image, sbo_build;
};

inline std::string challenge_body(const Gate &g) { return R"({"sbo_build":")" + g.sbo_build + R"("})"; }

// The login body: the ticket, the gate's fields, then the file check's answer when a challenge was taken (nonce_hex
// not empty). Every value is hex, digits or a build name: nothing needs escaping.
inline std::string login_body(const std::string &ticket_hex, const Gate &g, const std::string &nonce_hex,
                              const Hashes &h) {
  std::string body = R"({"ticket":")" + ticket_hex + R"(","mod":")" + g.mod +
                     R"(","protocol":)" + std::to_string(g.protocol) + R"(,"steam_build":)" +
                     std::to_string(g.steam_build) + R"(,"stamp":")" + g.stamp + R"(","image":")" + g.image +
                     R"(","sbo_build":")" + g.sbo_build + '"';
  if (!nonce_hex.empty())
    body += R"(,"integrity":{"nonce":")" + nonce_hex + R"(","dll":")" + h.dll + R"(","lua":")" + h.lua +
            R"(","paks":")" + h.paks + R"("})";
  return body + '}';
}

} // namespace sbo::auth
