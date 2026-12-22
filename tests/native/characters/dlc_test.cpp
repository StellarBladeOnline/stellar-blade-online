// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's view of the characters' items (characters/dlc.h) on the build machine: the 18 batch items in order, scarlet
// with the NIKKE group and lily_yorha with the NieR group only; the text from fake calls (slot 5, held, pass); a
// group that fails greys only its item; unread values give 2; 'none' before her FSB; the stream hands the text one
// character a call, then 1, then a new text.
#include "characters/dlc.h"
#include <cassert>
#include <cstdio>
#include <map>
#include <string>
using namespace sbo::chardlc;
namespace {
struct Fake {
  bool there = true;
  std::string slot = "BS_05";
  int slot_read = 1;                // 1 read, 0 none, -1 unread.
  std::map<std::string, int> holds;  // By alias; missing: 0.
  std::map<std::string, int> passes; // By group; missing: 1.
  std::map<uint64_t, std::string> names;
  int built = 0;
  bool ready() { return there; }
  uint64_t name(const char *text) {
    const uint64_t n = names.size() + 1;
    names[n] = text;
    return n;
  }
  int held(uint64_t n) {
    auto it = holds.find(names.at(n));
    return it == holds.end() ? 0 : it->second;
  }
  int pass(uint64_t n) {
    ++built;
    auto it = passes.find(names.at(n));
    return it == passes.end() ? 1 : it->second;
  }
  int slot5(char *out, size_t cap) {
    if (slot_read <= 0)
      return slot_read;
    std::snprintf(out, cap, "%s", slot.c_str());
    return int(slot.size());
  }
};
std::string run(Fake &f) {
  char out[512];
  const size_t n = text(f, out, sizeof out);
  assert(std::string(out).size() == n);
  return out;
}
} // namespace

int main() {
  Entry e[kMaxItems];
  const size_t n = entries(e, kMaxItems);
  assert(n == 18);
  assert(std::string(e[0].alias) == "SBOChar_tachy" && !e[0].group);
  int groups = 0;
  for (size_t k = 0; k < n; ++k) {
    if (std::string(e[k].alias) == "SBOChar_scarlet")
      assert(e[k].group && std::string(e[k].group) == "CG_NikkeDLC_Item");
    else if (std::string(e[k].alias) == "SBOChar_lily_yorha")
      assert(e[k].group && std::string(e[k].group) == "CG_NierDLC_Item");
    else
      assert(!e[k].group);
    groups += e[k].group != nullptr;
  }
  assert(groups == 2);

  Fake f; // Nothing held, every group passes.
  std::string all;
  for (size_t k = 0; k < n; ++k)
    all += "01";
  assert(run(f) == "BS_05 " + all);
  assert(f.built == 2);

  // Lily held, NIKKE missing: scarlet greys, the rest passes; slot 5 holds Lily's item.
  Fake g;
  g.slot = "SBOChar_lily";
  g.holds["SBOChar_lily"] = 1;
  g.passes["CG_NikkeDLC_Item"] = 0;
  const std::string t = run(g);
  assert(t.rfind("SBOChar_lily ", 0) == 0);
  const std::string pairs = t.substr(std::string("SBOChar_lily ").size());
  assert(pairs.size() == 36);
  for (size_t k = 0; k < n; ++k) {
    const std::string a = e[k].alias, two = pairs.substr(2 * k, 2);
    if (a == "SBOChar_lily")
      assert(two == "11");
    else if (a == "SBOChar_scarlet")
      assert(two == "00");
    else
      assert(two == "01");
  }

  // Unread: a held read that fails and a group that cannot be read give 2; slot 5 unread gives '?', none gives '-'.
  Fake u;
  u.slot_read = -1;
  u.holds["SBOChar_tachy"] = -1;
  u.passes["CG_NierDLC_Item"] = -1;
  const std::string ut = run(u);
  assert(ut.rfind("? ", 0) == 0);
  assert(ut.substr(2, 2) == "21");
  for (size_t k = 0; k < n; ++k)
    if (std::string(e[k].alias) == "SBOChar_lily_yorha")
      assert(ut.substr(2 + 2 * k, 2) == "02");
  u.slot_read = 0;
  assert(run(u).rfind("- ", 0) == 0);

  Fake gone;
  gone.there = false;
  assert(run(gone) == "none");
  assert(gone.built == 0);

  // The stream: 1 + each character, then 1, then the next text from a new fill.
  Stream s;
  int fills = 0;
  const auto fill = [&](char *buf, size_t cap) {
    ++fills;
    return size_t(std::snprintf(buf, cap, "%s", fills == 1 ? "ab" : "c"));
  };
  assert(s.next(fill) == 1 + 'a' && s.next(fill) == 1 + 'b' && s.next(fill) == 1);
  assert(s.next(fill) == 1 + 'c' && s.next(fill) == 1 && fills == 2);
  std::puts("dlc_test ok");
  return 0;
}
