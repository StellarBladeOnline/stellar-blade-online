// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The CNS pack list for closet/packs.lua (closet/packs.h, sbo-cns-packs.txt) on the build machine: only CNS packs,
// "<size> <time> <path>" in decimal, sorted by path, the path last with its spaces and '\\' kept; empty text without
// packs; kMaxCnsPacks lines at most; a path with a byte outside ASCII copied (a tab and the copy's name at the end of
// its line, the copies numbered from 1 in list order), a path with a tab or a line end left out.
#include "closet/packs.h"

#include <cassert>
#include <cstdio>

using sbo::kMaxCnsPacks;
using sbo::closet::copy_name;
using sbo::closet::pack_list;
using sbo::closet::PackFile;
using Copies = std::vector<std::pair<std::string, std::string>>;

int main() {
  assert(pack_list({}).text.empty() && pack_list({}).copies.empty());
  assert(pack_list({{"pakchunk0-WindowsNoEditor.pak", 9, 1}, {"~mods/a.pak", 2, 3}}).text.empty());
  const auto two = pack_list({{"~mods\\Z Pack\\z one.dekcns.json", 48213, 133771234560000000ull},
                              {"~mods\\a.pak", 5, 6},
                              {"~mods\\A\\a.dekcns.json", 18446744073709551615ull, 0}});
  assert(two.text == "18446744073709551615 0 ~mods\\A\\a.dekcns.json\n"
                     "48213 133771234560000000 ~mods\\Z Pack\\z one.dekcns.json\n" &&
         two.copies.empty());
  // A path in UTF-8 with letters outside ASCII (an e with an acute accent, two CJK letters): its line ends in a tab and
  // its copy's name, numbered in list order; an ASCII path between them gets none. A tab or a line end in a path: left
  // out.
  const auto utf8 = pack_list({{"~mods\\\u670d\u88c5\\b.dekcns.json", 2, 20},
                               {"~mods\\Tenues d'\u00e9t\u00e9\\robe.dekcns.json", 1, 10},
                               {"~mods\\Plain\\p.dekcns.json", 3, 30},
                               {"~mods\\Tab\there.dekcns.json", 4, 40},
                               {"~mods\\Line\nend.dekcns.json", 5, 50}});
  assert(utf8.text == "3 30 ~mods\\Plain\\p.dekcns.json\n"
                      "1 10 ~mods\\Tenues d'\u00e9t\u00e9\\robe.dekcns.json\tsbo-cns-pack-1.json\n"
                      "2 20 ~mods\\\u670d\u88c5\\b.dekcns.json\tsbo-cns-pack-2.json\n");
  assert(utf8.copies == (Copies{{"~mods\\Tenues d'\u00e9t\u00e9\\robe.dekcns.json", "sbo-cns-pack-1.json"},
                                {"~mods\\\u670d\u88c5\\b.dekcns.json", "sbo-cns-pack-2.json"}}));
  assert(copy_name(1) == "sbo-cns-pack-1.json" && copy_name(256) == "sbo-cns-pack-256.json");
  // Sidecars under ~mods follow the packs (closet/packs.lua finds one a Vortex deploy left under an older prefix), in
  // ASCII only: Lua reads them in place. One outside ~mods: none.
  const auto sides = pack_list({{"~mods\\BGD-K\\k.closet.json", 618, 2},
                                {"~mods\\BFU-K\\k.dekcns.json", 782, 1},
                                {"~mods\\服\\c.Closet.JSON", 1, 1},
                                {"other\\x.closet.json", 1, 1}});
  assert(sides.text == "782 1 ~mods\\BFU-K\\k.dekcns.json\n618 2 ~mods\\BGD-K\\k.closet.json\n" &&
         sides.copies.empty());
  std::vector<PackFile> packs;
  for (size_t k = 0; k <= kMaxCnsPacks; ++k)
    packs.push_back({"~mods/" + std::to_string(1000 + k) + ".dekcns.json", k, k});
  const std::string listed = pack_list(packs).text;
  assert(std::count(listed.begin(), listed.end(), '\n') == long(kMaxCnsPacks));
  assert(listed.rfind("0 0 ~mods/1000.dekcns.json\n", 0) == 0 && 
         listed.find(std::to_string(1000 + kMaxCnsPacks) + ".dekcns") == std::string::npos);
  std::printf("packs_test: ok\n");
}
