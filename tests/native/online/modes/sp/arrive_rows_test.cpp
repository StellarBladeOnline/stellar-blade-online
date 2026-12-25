// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's arrival effects (online/modes/sp/arrive_rows.h): five rows of one template, each with the show of its class, the
// Monster condition, the kept show and a life that ends by itself. The template's states stay.
#include "online/modes/sp/arrive_rows.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <set>
#include <string>

using namespace sbo::lion;

int main() {
  assert(!std::strcmp(kArrive.word, "arrive") && kArrive.count == 5 && kArriveRows == 5);
  const char *const names[] = {"SBOArrive_Antlion", "SBOArrive_Hydra", "SBOArrive_LesserLurker", "SBOArrive_LurkerA",
                               "SBOArrive_LurkerB"};
  const char *const folders[] = {"CH_M_NA_11_Antlion/", "CH_M_NA_09_Hydra/", "CH_M_NA_47_LesserLurker/",
                                 "CH_M_NA_45_Lurker/", "CH_M_NA_45_Lurker/"};
  std::set<std::string> shows;
  size_t next = 0;
  for (size_t i = 0; i < kArriveRows; ++i) {
    const Row &r = kArriveRecipe[i];
    assert(r.table == Table::effect && !std::strcmp(r.name, names[i]) && !std::strcmp(r.donor, "M_Common_WarpStart") &&
           r.id == 9106001u + i && r.first == next && r.count == 5);
    next += r.count;
    const Patch *p = &kArrivePatches[r.first];
    assert(p[0].at == 0x14 && p[0].kind == Kind::name && !std::strcmp(p[0].text, "SBOArrive"));
    assert(p[1].at == 0x68 && p[1].kind == Kind::u8 && p[1].f == 3);
    assert(p[2].at == 0x19c && p[2].kind == Kind::f32 && p[2].f > 0 && p[2].f <= 1.1f);
    assert(p[3].at == 0x24a && p[3].kind == Kind::u8 && p[3].f == 1);
    assert(p[4].at == 0x250 && p[4].kind == Kind::string && !std::strncmp(p[4].text, folders[i], std::strlen(folders[i])));
    assert(shows.insert(p[4].text).second);
  }
  assert(next == sizeof kArrivePatches / sizeof kArrivePatches[0]);
  std::puts("arrive_rows_test ok");
}
