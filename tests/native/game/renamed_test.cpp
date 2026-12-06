// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The first run after the rename to SBO (game/renamed.h): which old files are the player's, their new names, the copies
// planned from our folder and the old one with the record, and the old folder beside ours.
#include "game/renamed.h"

#include <cassert>
#include <cstdio>
#include <string>
#include <vector>

using namespace coop::renamed;

int main() {
  // The player's files, fixed and in families; the native part's files of one run are not.
  for (const char *name : {"coop-settings.txt", "coop-settings.old.txt", "coop-blocked.txt", "coop-records.txt",
                           "coop-character.txt", "coop-closet-presets-v1.txt", "coop-closet-drone-world.txt",
                           "coop-keep.txt", "coop-guide.txt", "coop-record.bin", "coop-bike-76561198000000001-coop2.txt",
                           "coop-lift-76561198000000001-main4.txt", "coop-gift-76561198000000001-3.txt",
                           "coop-night-76561198000000001-4.txt", "coop-tiers-42-2.txt", "coop-raid-7656-1.txt",
                           "coop-sp-ledger-7656-2.txt", "coop-sp-bought-7656.txt", "coop-track-loop.txt",
                           "coop-tracks.txt", "coop-mxiii-talks-3.txt", "coop-mxiii-mila.txt"})
    assert(kept(name) && name);
  for (const char *name : {"coop-status.txt", "coop-request.txt", "coop-chat.txt", "coop-say.txt", "coop-link.log",
                           "coop-night.txt", "coop-bike-stand.txt", "coop-bike-copies.txt", "coop-lift-actors.txt",
                           "coop-gift-toast.txt", "coop-remote-3.txt", "coop-settings.txt.tmp", "sbo-settings.txt",
                           "settings.txt", "coop-track-.txt", "coop-track-a..txt", "coop-track-a b.txt",
                           "coop-bike-.txt", "COOP-settings.txt", "coop-closet-thumbs.txt"})
    assert(!kept(name) && name);
  assert(!kept("coop-track-" + std::string(kMaxName, 'a') + ".txt"));
  assert(new_name("coop-settings.txt") == "sbo-settings.txt");
  assert(new_name("coop-bike-7656-coop2.txt") == "sbo-bike-7656-coop2.txt"); // The save's kind stays.

  // Ours first; a name the record lists, or whose new name is here already, is left; each name once.
  const std::vector<std::string> ours = {"coop-settings.txt", "sbo-blocked.txt", "coop-blocked.txt", "coop-status.txt",
                                         "enabled.txt", "coop-guide.txt"};
  const std::vector<std::string> old = {"coop-settings.txt", "coop-records.txt", "coop-guide.txt", "coop-link.log",
                                        "coop-closet.txt"};
  std::vector<Copy> got = plan(ours, old, "coop-guide.txt\r\n");
  assert(got.size() == 3);
  assert(got[0].from == "coop-settings.txt" && !got[0].old_folder && got[0].to == "sbo-settings.txt");
  assert(got[1].from == "coop-closet.txt" && got[1].old_folder && got[1].to == "sbo-closet.txt");
  assert(got[2].from == "coop-records.txt" && got[2].old_folder && got[2].to == "sbo-records.txt");
  assert(plan({}, {}, "").empty());
  got = plan({}, old, "coop-settings.txt\ncoop-records.txt\ncoop-guide.txt\ncoop-closet.txt");
  assert(got.empty()); // Everything copied once already.
  std::vector<std::string> many;
  for (size_t k = 0; k < kMaxFiles + 10; ++k)
    many.push_back("coop-track-" + std::to_string(k) + ".txt");
  assert(plan(many, {}, "").size() == kMaxFiles);

  // The old folder beside ours, with either separator; none when ours is the old one or has no parent.
  assert(old_folder(std::wstring(L"C:\\SB\\Mods\\StellarBladeOnline\\")) == L"C:\\SB\\Mods\\StellarCoop\\");
  assert(old_folder(std::string("D:/SB/Mods/StellarBladeOnline/")) == "D:/SB/Mods/StellarCoop/");
  assert(old_folder(std::string("C:\\SB\\Mods\\StellarCoop\\")).empty());
  assert(old_folder(std::string("StellarBladeOnline\\")).empty());
  assert(old_folder(std::string("\\")).empty());
  std::puts("renamed_test: ok");
}
