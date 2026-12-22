// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The characters' item names (characters/text.h) on the build machine: the 18 keys are the Name keys the batch's items
// carry (characters/characters_rows.h), unique, each with a text, in ItemStringTable as SB's boot load names it. Then
// chartext::pass over a fake table: none added before the table is registered and loaded; then the 18 under both
// locks; a second pass adds nothing; a key already there is never written; a table that lost its keys is filled
// again; the table is closed after each pass. Then the log line.
#include "characters/characters_rows.h"
#include "characters/text.h"
#include <cassert>
#include <cstdio>
#include <map>
#include <set>
#include <string>
using namespace sbo::chartext;
namespace {
struct Fake {
  bool registered = false, loaded = false;
  std::map<std::u16string, std::u16string> keys;
  int locks = 0, closes = 0, adds = 0, unlocked_adds = 0;
  bool open() { return registered && loaded; }
  bool has(const char16_t *key) {
    assert(registered && loaded);
    return keys.count(key) != 0;
  }
  void lock() { locks += 2; }
  void unlock() {
    assert(locks == 2);
    locks = 0;
  }
  void add(const char16_t *key, const char16_t *text) {
    assert(!keys.count(key)); // Only absent keys.
    if (locks != 2)
      ++unlocked_adds;
    keys[key] = text;
    ++adds;
  }
  void close() { ++closes; }
};
std::string ascii(const char16_t *s) {
  std::string out;
  for (; *s; ++s) {
    assert(*s < 0x80);
    out += char(*s);
  }
  return out;
}
} // namespace

int main() {
  assert(std::wstring(kTable) == L"/Game/Local/Localize/ItemStringTable.ItemStringTable");
  // The 18 keys: the Name (+0x30) of each ItemTable row of the batch, in its order, each with a text.
  std::set<std::string> names, keys;
  for (size_t i = 0; i < sbo::lion::kCharactersRows; ++i) {
    const sbo::lion::Row &r = sbo::lion::kCharactersRecipe[i];
    for (size_t p = r.first; p < size_t(r.first) + r.count; ++p)
      if (r.table == sbo::lion::Table::item && sbo::lion::kCharactersPatches[p].at == 0x30)
        names.insert(sbo::lion::kCharactersPatches[p].text);
  }
  static_assert(kKeyCount == 18, "one name per roster row");
  for (const Key &k : kKeys) {
    const std::string key = ascii(k.key);
    assert(keys.insert(key).second && !ascii(k.text).empty() && key.rfind("Item_SBOChar_", 0) == 0);
  }
  assert(keys == names && names.size() == 18);

  // Not registered, then not loaded: nothing added, the table closed each time.
  Fake f;
  Passes p;
  pass(f, p);
  f.registered = true;
  pass(f, p);
  assert(f.adds == 0 && !p.filled && p.passes == 0 && f.closes == 2);
  // Loaded, with one key already there (SB's or a pass of an older run): the 17 others added under both locks.
  f.loaded = true;
  f.keys[kKeys[3].key] = u"kept";
  pass(f, p);
  assert(f.adds == 17 && f.unlocked_adds == 0 && f.keys[kKeys[3].key] == u"kept" && p.filled && p.passes == 1 &&
         p.added == 17 && f.closes == 3);
  // A second pass adds nothing and takes no lock.
  pass(f, p);
  assert(f.adds == 17 && p.passes == 1 && f.locks == 0 && f.closes == 4);
  // The engine dropped and loaded the table again: filled again.
  f.keys.clear();
  pass(f, p);
  assert(f.adds == 35 && p.passes == 2 && p.added == 18);
  for (const Key &k : kKeys)
    assert(f.keys.count(k.key));
  // The log line from the published word.
  assert(line(pack(2, 18)) == "chartext ItemStringTable: 18 of the characters' 18 item names added (pass 2)");
  std::puts("characters_text_test: ok");
  return 0;
}
