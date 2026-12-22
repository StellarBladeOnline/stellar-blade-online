// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/presence/keys.h: the opaque group value, the three keys by state (Steam off removes them all, no raw lobby id
// anywhere), the writer's changes and the read-back that finds the game's clear.
#include "online/presence/keys.h"

#include <cassert>
#include <cstdio>

using namespace sbo::presence;

int main() {
  const uint64_t lobby = 109775241234567890ull;
  const std::string g = group_value(lobby);
  assert(g.size() == 20 && g.rfind("sbo-", 0) == 0 && g == group_value(lobby) && g != group_value(lobby + 1));
  assert(g.find(std::to_string(lobby)) == std::string::npos);

  State s;
  s.steam = true, s.group = lobby, s.size = 2;
  Keys k = steam_keys(s);
  assert(std::string(k[0].first) == "steam_player_group" && k[0].second == g);
  assert(std::string(k[1].first) == "steam_player_group_size" && k[1].second == "2");
  assert(std::string(k[2].first) == "connect" && k[2].second.empty());
  s.join = true, s.follow = "Tok3n_-abcdefghij";
  assert(steam_keys(s)[2].second == "+sbo_follow Tok3n_-abcdefghij");
  s.join = false;
  assert(steam_keys(s)[2].second.empty());
  s.join = true, s.follow = "short";
  assert(steam_keys(s)[2].second.empty());
  s.follow = "Tok3n_-abcdefghij", s.size = 0;
  k = steam_keys(s);
  assert(k[0].second.empty() && k[1].second.empty() && !k[2].second.empty());
  s.steam = false, s.size = 2;
  for (const auto &kv : steam_keys(s))
    assert(kv.second.empty());

  Writer w;
  s.steam = true, s.join = false;
  k = steam_keys(s);
  assert(w.changes(k).size() == 3 && !w.known()); // The first write sets all three, the "" ones too.
  w.wrote(k);
  assert(w.changes(k).empty() && w.group() == g);
  State t = s;
  t.size = 3;
  auto c = w.changes(steam_keys(t));
  assert(c.size() == 1 && std::string(c[0].first) == "steam_player_group_size" && c[0].second == "3");

  ReadBack r;
  assert(r.due(0));
  assert(!r.check(0, g.c_str(), w) && !r.due(kReadBackMs - 1) && r.due(kReadBackMs));
  assert(r.check(kReadBackMs, "", w)); // The game cleared every key: write them again.
  w.forget();
  assert(w.changes(k).size() == 3);
  w.wrote(k);
  assert(!r.check(2 * kReadBackMs, g.c_str(), w) && !r.blind()); // Read back after the write: the read sees our keys.
  assert(r.check(3 * kReadBackMs, "", w) && !r.blind());          // A later clear by the game.
  assert(r.check(4 * kReadBackMs, "", w) && r.blind()); // Gone again right after the write: the read cannot see it.
  assert(!r.due(4 * kReadBackMs + kBlindMs - 1) && r.due(4 * kReadBackMs + kBlindMs));
  assert(r.check(4 * kReadBackMs + kBlindMs, g.c_str(), w)); // Blind: all keys again every 30 s, whatever it reads.
  ReadBack none_export;
  assert(none_export.check(0, nullptr, w) && none_export.blind() && !none_export.due(kBlindMs - 1));
  Writer none;
  ReadBack r2;
  assert(!r2.check(0, "", none)); // Nothing written yet: nothing to restore.
  State off;
  none.wrote(steam_keys(off));
  assert(!r2.check(0, "", none) && !none.any()); // No group of ours: an empty read is right.
  ReadBack blind_off;
  assert(!blind_off.check(0, nullptr, none)); // Blind with only removals written: nothing to write again.
  std::puts("presence_keys_test ok");
}
