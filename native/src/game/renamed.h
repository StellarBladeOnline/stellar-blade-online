// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The rename to SBO: the mod folder Mods\StellarCoop became Mods\StellarBladeOnline and its files coop-<name> became
// sbo-<name>. At the first run after it, the player's own files (kKept, kFamilies) are copied once to their new names:
// from our folder (where tools/install.py copied the old folder's files) or else from the old folder beside it. The old
// files stay where they are. A name already copied is listed in kRecord, so a new file the player later deletes is
// never copied again. Platform-free: glue/steam.cpp lists the two folders, makes the copies and writes the record.
#pragma once

#include <algorithm>
#include <cstring>
#include <set>
#include <string>
#include <vector>

namespace coop::renamed {
constexpr char kOldFolder[] = "StellarCoop";  // The mod's folder before the rename, beside ours under Mods.
constexpr char kOldPrefix[] = "coop-";        // The old file names' prefix.
constexpr char kNewPrefix[] = "sbo-";         // The new one.
constexpr char kRecord[] = "sbo-renamed.txt"; // The old names copied so far, one a line.
constexpr size_t kMaxName = 200, kMaxFiles = 4096, kMaxRecord = 1 << 20;

// The player's files with a fixed name, after kOldPrefix: settings (and the copy kept at each change), the block list,
// the best runs, the character, the closet (outfit, options, presets, shape, colours, studio, each comrade's), the
// keep, the first-run guide's mark, the character creator's choice, the CNS assets set aside, the race tracks' list,
// Matrix XIII's Mila and the test recordings. Not the chat files: the native part deletes them at every start.
constexpr const char *kKept[] = {
    "settings.txt", "settings.old.txt", "blocked.txt", "records.txt", "character.txt", "character-closet.txt",
    "closet.txt", "closet-options.txt", "closet-presets.txt", "closet-presets-v1.txt", "closet-shape.txt",
    "closet-colour.txt", "closet-studio.txt", "closet-lily.txt", "closet-lily-colour.txt", "closet-adam.txt",
    "closet-adam-colour.txt", "closet-adam-world.txt", "closet-drone.txt", "closet-drone-colour.txt",
    "closet-drone-world.txt", "keep.txt", "guide.txt", "creator.txt", "creator-unsent.txt", "cns-aside.txt",
    "cns-call.txt", "tracks.txt", "mxiii-mila.txt", "fight-record.txt", "quests-record.txt", "record.bin"};
// The player's files in families, after kOldPrefix: a prefix, then a SteamID or a slot (a digit first), then .txt.
// The bike's and the lift's places, the gifts, Night Operation's, the tiers' and the raids' wallets, Survival
// Protocol's ledgers and purchases, Matrix XIII's talks. The actors' paths beside them (bike-stand.txt,
// lift-actors.txt, gift-toast.txt) start with a letter: they matter for one game run only.
constexpr const char *kFamilies[] = {"bike-", "lift-", "gift-", "night-", "tiers-", "raid-", "sp-ledger-", "sp-bought-",
                                     "mxiii-talks-"};
constexpr char kTracks[] = "track-"; // The race tracks, track-<name>.txt: any name.

// Whether name (a file name, no folder) is one of the player's files under its old name.
inline bool kept(const std::string &name) {
  const size_t p = std::strlen(kOldPrefix);
  if (name.size() > kMaxName || name.compare(0, p, kOldPrefix) != 0)
    return false;
  for (char c : name)
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' ||
          c == '.'))
      return false;
  const std::string rest = name.substr(p);
  for (const char *k : kKept)
    if (rest == k)
      return true;
  const std::string txt = ".txt";
  if (rest.size() <= txt.size() || rest.compare(rest.size() - txt.size(), txt.size(), txt) != 0 ||
      rest.find("..") != std::string::npos)
    return false;
  if (rest.size() > std::strlen(kTracks) + txt.size() && rest.compare(0, std::strlen(kTracks), kTracks) == 0)
    return true;
  for (const char *f : kFamilies) {
    const size_t n = std::strlen(f);
    if (rest.size() > n + txt.size() && rest.compare(0, n, f) == 0 && rest[n] >= '0' && rest[n] <= '9')
      return true;
  }
  return false;
}

// The new name of an old one: kNewPrefix in place of kOldPrefix.
inline std::string new_name(const std::string &old) { return kNewPrefix + old.substr(std::strlen(kOldPrefix)); }

// One copy to make: the old name, read from our folder (false) or the old folder (true), and the new name.
struct Copy {
  std::string from;
  bool old_folder;
  std::string to;
};

// The copies to make, ours first: ours and old list the file names of our folder and of the old folder, record is
// kRecord's text (empty when absent). A kept old name is copied when kRecord does not list it and its new name is not
// in our folder yet. At most kMaxFiles, in name order.
inline std::vector<Copy> plan(const std::vector<std::string> &ours, const std::vector<std::string> &old,
                              const std::string &record) {
  std::set<std::string> done, here(ours.begin(), ours.end()), seen;
  for (size_t at = 0; at < record.size();) {
    size_t end = record.find('\n', at);
    if (end == std::string::npos)
      end = record.size();
    std::string line = record.substr(at, end - at);
    if (!line.empty() && line.back() == '\r')
      line.pop_back();
    done.insert(line);
    at = end + 1;
  }
  std::vector<Copy> out;
  for (int side = 0; side < 2; ++side) {
    std::vector<std::string> names = side ? old : ours;
    std::sort(names.begin(), names.end());
    for (const std::string &name : names) {
      if (out.size() >= kMaxFiles)
        return out;
      if (!kept(name) || done.count(name) || here.count(new_name(name)) || !seen.insert(name).second)
        continue;
      out.push_back({name, side == 1, new_name(name)});
    }
  }
  return out;
}

// The old folder of ours: the same parent, kOldFolder as its last part, a separator after it. dir ends with a
// separator; empty when it has no parent or is the old folder itself.
template <class S> S old_folder(const S &dir) {
  if (dir.size() < 2)
    return S();
  const size_t cut = dir.find_last_of(typename S::value_type('\\'), dir.size() - 2);
  const size_t cut2 = dir.find_last_of(typename S::value_type('/'), dir.size() - 2);
  const size_t at = cut == S::npos ? cut2 : cut2 == S::npos ? cut : std::max(cut, cut2);
  if (at == S::npos)
    return S();
  S name;
  for (const char *c = kOldFolder; *c; ++c)
    name += typename S::value_type(*c);
  if (dir.compare(at + 1, dir.size() - at - 2, name) == 0)
    return S();
  return dir.substr(0, at + 1) + name + dir.substr(dir.size() - 1);
}
} // namespace coop::renamed
