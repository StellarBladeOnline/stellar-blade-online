// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Wine test of the SBO sign-in's file check, built and run by tools/wine_realm.py --integrity. glue/auth.h's CNG
// hashes over tests/native/online/auth/integrity/ (the copy of SBO-Server's fixture) against its expected.txt: the DLL
// and the Lua files of sbo-files.txt hashed once, then two challenges answered from duplicates of those states (the
// second must give the same three hashes), the unlisted Scripts/old.lua left out. The argument is the fixture folder.
// Exit code 0 on success.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

#include <cstdio>
#include <string>

#include "glue/auth.h"

namespace {
int failures = 0;
void check(bool ok, const char *what) {
  std::printf("%s: %s\n", ok ? "ok" : "FAILED", what);
  failures += !ok;
}
std::wstring wide(const std::string &s) { return std::wstring(s.begin(), s.end()); }
} // namespace

int main(int argc, char **argv) {
  if (argc < 2) {
    std::printf("usage: integrity.exe <fixture folder with its trailing separator>\n");
    return 2;
  }
  const std::wstring folder = wide(argv[1]);
  std::string text;
  check(sbo::net::auth_detail::read(folder + L"expected.txt", 0, false, text), "expected.txt read");
  sbo::auth::Challenge c;
  std::string dll, lua, paks;
  for (size_t at = 0; at < text.size();) {
    const size_t end = text.find('\n', at);
    const std::string line = text.substr(at, end - at);
    at = end == std::string::npos ? text.size() : end + 1;
    const size_t sp = line.find(' ');
    const std::string key = line.substr(0, sp), rest = line.substr(sp + 1);
    if (key == "nonce")
      c.nonce_hex = rest;
    else if (key == "range")
      c.ranges.push_back({rest.substr(0, rest.rfind(' ')), std::stoull(rest.substr(rest.rfind(' ') + 1))});
    else if (key == "dll")
      dll = rest;
    else if (key == "lua")
      lua = rest;
    else if (key == "paks")
      paks = rest;
  }
  check(c.ranges.size() == 2 && !dll.empty(), "expected.txt holds a nonce, two ranges and three hashes");

  sbo::net::Prepared p = sbo::net::hash_prepare(folder, folder + L"StellarBladeOnline.dll");
  check(p.dll && p.lua && p.listed, "hash_prepare made both states from sbo-files.txt");
  check(p.files == 4 && p.missing == 0, "four listed Lua files read, Scripts/old.lua left out");
  for (int round = 0; round < 2; ++round) {
    sbo::net::Job job;
    job.game_root = folder;
    job.dll = sbo::net::auth_detail::duplicate(p.dll);
    job.lua = sbo::net::auth_detail::duplicate(p.lua);
    const sbo::auth::Hashes h = sbo::net::hash_finish(job, c);
    std::printf("dll %s\nlua %s\npaks %s\n", h.dll.c_str(), h.lua.c_str(), h.paks.c_str());
    check(h.dll == dll, "dll equals expected.txt");
    check(h.lua == lua, "lua equals expected.txt");
    check(h.paks == paks, "paks equals expected.txt");
    sbo::net::hash_free(job.dll);
    sbo::net::hash_free(job.lua);
  }
  // A range in a missing pak reads no bytes; the hash still comes.
  sbo::net::Job job;
  job.game_root = folder;
  job.dll = sbo::net::auth_detail::duplicate(p.dll);
  job.lua = sbo::net::auth_detail::duplicate(p.lua);
  c.ranges = {{"SB/Content/Paks/~mods/missing.pak", 0}};
  check(sbo::net::hash_finish(job, c).paks.size() == 64, "a missing pak still gives a pak hash");
  sbo::net::hash_free(job.dll);
  sbo::net::hash_free(job.lua);
  sbo::net::hash_free(p);
  std::printf(failures ? "integrity: %d FAILED\n" : "integrity: ok\n", failures);
  return failures ? 1 : 0;
}
