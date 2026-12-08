// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/auth/integrity.h: the challenge's checks (path, count, nonce), the step after a challenge (only a 404 posts
// the login without the check), the framing of a Lua file and of a range, the byte order of paths, sbo-files.txt's
// lines, the streams over integrity/ (the copy of SBO-Server's fixture; a .lua file the list does not name stays out)
// and the login body with the gate's and the check's fields.
#include "online/auth/integrity.h"

#include <cassert>
#include <cstdio>
#include <fstream>
#include <sstream>

using namespace sbo::auth;

namespace {
const std::string kFixture = "tests/native/online/auth/integrity/";
const std::string kNonce(64, 'a');

std::string challenge(const std::string &ranges, const std::string &nonce = kNonce) {
  return R"({"nonce":")" + nonce + R"(","ranges":[)" + ranges + R"(],"expires_in":60})";
}
std::string range(const std::string &path, const std::string &offset = "0") {
  return R"({"path":")" + path + R"(","offset":)" + offset + "}";
}
bool read_file(const std::string &path, std::string &out) {
  std::ifstream f(path, std::ios::binary);
  if (!f)
    return false;
  std::ostringstream s;
  s << f.rdbuf();
  out = s.str();
  return true;
}
} // namespace

int main() {
  // parse_challenge
  Challenge c;
  const std::string pak = "SB/Content/Paks/~mods/zTest_P.pak";
  assert(parse_challenge(200, challenge(range(pak, "4096") + "," + range(pak)), c));
  assert(c.nonce_hex == kNonce && c.ranges.size() == 2 && c.ranges[0].path == pak && c.ranges[0].offset == 4096);
  assert(parse_challenge(200, challenge(""), c) && c.ranges.empty()); // the server holds no build
  assert(!parse_challenge(429, challenge(range(pak)), c) && c.nonce_hex.empty());
  for (const std::string &bad : {std::string("SB/Content/Paks/zTest_P.pak"),      // outside ~mods
                                 std::string("SB/Content/Paks/~mods/../x.pak"),   // ..
                                 std::string("SB/Content/Paks/~mods/a\\\\b.pak"), // a backslash
                                 std::string("SB/Content/Paks/~mods/C:x.pak"),    // a colon
                                 std::string("SB/Content/Paks/~mods/"),           // the folder itself
                                 "SB/Content/Paks/~mods/" + std::string(179, 'p')}) // 201 bytes
    assert(!parse_challenge(200, challenge(range(bad)), c) && c.ranges.empty());
  assert(parse_challenge(200, challenge(range("SB/Content/Paks/~mods/" + std::string(178, 'p'))), c)); // 200 bytes
  std::string sixteen, seventeen;
  for (int i = 0; i < 16; ++i)
    sixteen += (i ? "," : "") + range(pak, std::to_string(i));
  seventeen = sixteen + "," + range(pak, "16");
  assert(parse_challenge(200, challenge(sixteen), c) && c.ranges.size() == 16);
  assert(!parse_challenge(200, challenge(seventeen), c));
  for (const std::string &nonce : {std::string(63, 'a'), std::string(65, 'a'), std::string(64, 'A'),
                                   std::string(63, 'a') + "g"})
    assert(!parse_challenge(200, challenge(range(pak), nonce), c));
  assert(!parse_challenge(200, challenge(range(pak, "-1")), c));
  assert(!parse_challenge(200, challenge(range(pak, "1.5")), c));
  assert(!parse_challenge(200, R"({"nonce":")" + kNonce + R"("})", c)); // no ranges
  // challenge_step: only a 404 (no challenge route) posts the login without the check
  assert(challenge_step(200, true) == ChallengeStep::answer);
  assert(challenge_step(404, false) == ChallengeStep::plain);
  for (int status : {0, 200, 400, 429, 500, 502, 503})
    assert(challenge_step(status, false) == ChallengeStep::stop);
  // framing
  assert(file_head("Scripts/main.lua", 12) == std::string("Scripts/main.lua\0" "12\0", 20));
  assert(range_head(pak, 4096, 65536) == pak + std::string("\0" "4096\0" "65536\0", 12));
  assert(range_count(70000, 0) == 65536 && range_count(70000, 65536) == 4464 && range_count(70000, 70000) == 0);
  assert(nonce_bytes(std::string(62, '0') + "ff") == std::string(31, '\0') + "\xff" && nonce_bytes("ab").empty());
  // sort_paths: byte order, upper case before lower case
  std::vector<std::string> paths = {"Scripts/a/c.lua", "Scripts/main.lua", "Scripts/A/b.lua", "Scripts/A/b.lua"};
  sort_paths(paths);
  assert((paths == std::vector<std::string>{"Scripts/A/b.lua", "Scripts/a/c.lua", "Scripts/main.lua"}));
  // lua_path and listed_lua: only Scripts/**.lua lines, CRLF taken, the rest left out
  assert(lua_path("Scripts/main.lua") && !lua_path("Scripts/x.png") && !lua_path("main.lua") &&
         !lua_path("Scripts/../x.lua") && !lua_path("Scripts\\x.lua") && !lua_path("Scripts/.lua"));
  // SBO-Server's part rule: no empty, "." or ".." part, no colon or NUL; ".." inside a name is a name.
  assert(!lua_path("Scripts//a.lua") && !lua_path("Scripts/./a.lua") && !lua_path("Scripts/a:b.lua") &&
         !lua_path(std::string_view("Scripts/a\0.lua", 14)));
  assert(lua_path("Scripts/a..b.lua") && lua_path("Scripts/A/b.lua"));
  assert((listed_lua("StellarBladeOnline.dll\r\nScripts/b.lua\r\nScripts/icon.png\nScripts/A.lua\n") ==
          std::vector<std::string>{"Scripts/A.lua", "Scripts/b.lua"}));
  // the streams over the fixture: a .lua file that sbo-files.txt does not name stays out of the lua stream
  std::string list;
  assert(read_file(kFixture + kFileList, list));
  const std::vector<std::string> listed = listed_lua(list);
  assert(listed.size() == 4 && listed.front() == "Scripts/A/b.lua");
  std::string stream;
  lua_stream(listed, [](const std::string &p, std::string &out) { return read_file(kFixture + p, out); },
             [&](std::string_view piece) { stream += piece; });
  assert(stream.find("Scripts/old.lua") == std::string::npos && stream.find("Scripts/a/c.lua") != std::string::npos);
  std::string main_lua;
  assert(read_file(kFixture + "Scripts/main.lua", main_lua) &&
         stream.find(file_head("Scripts/main.lua", main_lua.size()) + main_lua) != std::string::npos);
  // a missing file: its path with size 0 and no bytes
  stream.clear();
  lua_stream({"Scripts/gone.lua"}, [](const std::string &, std::string &) { return false; },
             [&](std::string_view piece) { stream += piece; });
  assert(stream == file_head("Scripts/gone.lua", 0));
  // pak_stream frames each range with the count read
  parse_challenge(200, challenge(range(pak, "65536") + "," + range("SB/Content/Paks/~mods/missing.pak")), c);
  stream.clear();
  pak_stream(
      c,
      [](const std::string &p, uint64_t offset, std::string &out) {
        std::string all;
        if (!read_file(kFixture + p, all))
          return false;
        out = all.substr(offset, range_count(all.size(), offset));
        return true;
      },
      [&](std::string_view piece) { stream += piece; });
  assert(stream.rfind(range_head(pak, 65536, 4464), 0) == 0 &&
         stream.substr(stream.size() - range_head("SB/Content/Paks/~mods/missing.pak", 0, 0).size()) ==
             range_head("SB/Content/Paks/~mods/missing.pak", 0, 0));
  // build_name: git describe's text, else dev
  assert(build_name("v0.12.1-1549-gb7edb374-dirty") == "v0.12.1-1549-gb7edb374-dirty" && build_name("") == "dev" &&
         build_name("a b") == "dev" && build_name(std::string(65, 'v')) == "dev" && build_name(".v1") == "dev" &&
         build_name("-x") == "dev");
  // login_body: the gate's fields always, the check's when a challenge was taken (parsed back)
  Gate g{"0.12.1", 36, 26123051, "6ad8eff1", "15fa3000", "v0.12.1-1549-gb7edb374"};
  Hashes h{std::string(64, '1'), std::string(64, '2'), std::string(64, '3')};
  std::map<std::string, Value> f, in;
  assert(fields(login_body("0a", g, kNonce, h), f));
  int64_t n = 0;
  assert(f["ticket"].text == "0a" && f["mod"].text == "0.12.1" && integer(f["protocol"], n) && n == 36);
  assert(integer(f["steam_build"], n) && n == 26123051 && f["stamp"].text == "6ad8eff1" &&
         f["image"].text == "15fa3000" && f["sbo_build"].text == "v0.12.1-1549-gb7edb374");
  assert(f["integrity"].kind == 'o' && fields(f["integrity"].text, in) && in["nonce"].text == kNonce &&
         in["dll"].text == h.dll && in["lua"].text == h.lua && in["paks"].text == h.paks);
  assert(fields(login_body("0a", g, "", Hashes()), f) && !f.count("integrity") && f["sbo_build"].kind == 's');
  assert(fields(challenge_body(g), f) && f.size() == 1 && f["sbo_build"].text == g.sbo_build);
  std::puts("integrity_test ok");
}
