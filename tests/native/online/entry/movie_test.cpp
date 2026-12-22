// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SBO's title movie (online/entry/movie.h) on the build machine: SB's title names made SBO_Title in place and given
// back, other names and short buffers left alone, the log's list and the movie's path from the exe's.
#include "online/entry/movie.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

using namespace sbo::movie;

namespace {
struct Owned {
  std::vector<char16_t> chars;
  Name name() { return Name{chars.data(), int32_t(std::char_traits<char16_t>::length(chars.data()) + 1), int32_t(chars.size())}; }
};
Owned make(const char16_t *text, size_t extra = 0) {
  Owned o;
  o.chars.assign(text, text + std::char_traits<char16_t>::length(text) + 1);
  o.chars.resize(o.chars.size() + extra, 0);
  return o;
}
bool same(const Name &n, const char16_t *text) {
  return n.num == int32_t(std::char_traits<char16_t>::length(text) + 1) &&
         std::memcmp(n.data, text, size_t(n.num) * sizeof(char16_t)) == 0;
}
} // namespace

int main() {
  // EVE_Title (Num 10, as SBO_Title's), TITLE_mov_L, a loading movie, EVE_Title_Fusion.
  Owned a = make(u"EVE_Title"), b = make(u"TITLE_mov_L"), c = make(u"Loading_01"), d = make(u"EVE_Title_Fusion");
  Name list[4] = {a.name(), b.name(), c.name(), d.name()};
  Kept kept[kMaxNames];
  assert(rename(list, 4, kept, kMaxNames) == 3);
  assert(same(list[0], u"SBO_Title") && same(list[1], u"SBO_Title") && same(list[2], u"Loading_01") &&
         same(list[3], u"SBO_Title"));
  char text[128];
  describe(list, 4, text, sizeof text);
  assert(std::strcmp(text, "SBO_Title, SBO_Title, Loading_01, SBO_Title") == 0);
  restore(list, kept, 3);
  assert(same(list[0], u"EVE_Title") && same(list[1], u"TITLE_mov_L") && same(list[2], u"Loading_01") &&
         same(list[3], u"EVE_Title_Fusion"));
  describe(list, 2, text, sizeof text);
  assert(std::strcmp(text, "EVE_Title, TITLE_mov_L") == 0);
  describe(list, 4, text, 8); // Cut at the buffer.
  assert(std::strcmp(text, "EVE_Tit") == 0);

  // Left alone: a buffer shorter than SBO_Title's, a name without its terminator, no data, a list out of bounds.
  Owned shortname = make(u"EVE_Title");
  Name tight = shortname.name();
  tight.max = kOursNum - 1;
  tight.num = kOursNum - 1;
  shortname.chars[8] = 0;
  assert(!stock(tight));
  Owned open = make(u"EVE_Title");
  Name unterminated = open.name();
  open.chars[9] = u'x';
  assert(!stock(unterminated));
  assert(!stock(Name{nullptr, 10, 10}));
  assert(rename(list, 0, kept, kMaxNames) == 0 && rename(list, kMaxNames + 1, kept, kMaxNames) == 0);
  assert(rename(nullptr, 2, kept, kMaxNames) == 0);
  assert(rename(list, 4, kept, 1) == 1 && same(list[0], u"SBO_Title") && same(list[1], u"TITLE_mov_L"));
  restore(list, kept, 1);
  assert(same(list[0], u"EVE_Title"));

  // The entry playing renamed: replayed; another entry or none: not.
  Kept two[2];
  two[0].index = 0;
  two[1].index = 3;
  assert(replay(two, 2, 0) && replay(two, 2, 3) && !replay(two, 2, 1) && !replay(two, 2, -1) && !replay(two, 0, 0));

  // The movie's path from the exe's.
  assert(movie_path(L"C:\\Games\\StellarBlade\\SB\\Binaries\\Win64\\SB-Win64-Shipping.exe") ==
         L"C:\\Games\\StellarBlade\\SB\\Content\\Movies\\SBO_Title.bk2");
  assert(movie_path(L"Win64\\SB-Win64-Shipping.exe").empty());
  std::puts("movie_test ok");
  return 0;
}
