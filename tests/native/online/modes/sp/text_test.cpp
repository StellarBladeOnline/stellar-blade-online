// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SP's text keys (online/modes/sp/text.h) on the build machine: the 40 keys (unique, each named by SP's rows, ASCII
// text) and the table ids as SB's boot load builds them. Then sptext::pass over fake tables: a table that is missing or
// not loaded waits, the absent keys go in under both locks, a present key is never written, nothing is removed, a
// table that lost its keys is filled again, each opened table is closed. Then the log line.
#include "online/modes/sp/text.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>

using namespace sbo::sptext;

namespace {
// A fake table: registered and loaded or not, its keys and their texts, its locks' depth.
struct FakeTable {
  bool registered = false, loaded = false;
  std::map<std::u16string, std::u16string> keys;
  int locks = 0;
};
struct Fake {
  FakeTable tables[kTableCount];
  std::vector<size_t> opened;
  int closes = 0, adds = 0, unlocked_adds = 0;
  bool open(size_t t) {
    opened.push_back(t);
    return tables[t].registered && tables[t].loaded;
  }
  bool has(size_t t, const char16_t *key) {
    assert(tables[t].registered && tables[t].loaded);
    return tables[t].keys.count(key) != 0;
  }
  void lock(size_t t) { tables[t].locks += 2; }
  void unlock(size_t t) {
    assert(tables[t].locks == 2);
    tables[t].locks = 0;
  }
  void add(size_t t, const char16_t *key, const char16_t *text) {
    assert(!tables[t].keys.count(key)); // Only absent keys.
    if (tables[t].locks != 2)
      ++unlocked_adds;
    tables[t].keys[key] = text;
    ++adds;
  }
  void close(size_t) { ++closes; }
};
std::string ascii(const char16_t *s) {
  std::string out;
  for (; *s; ++s) {
    assert(*s < 0x80);
    out += char(*s);
  }
  return out;
}
bool holds_all(const FakeTable &f, size_t t) {
  for (size_t i = 0; i < kTables[t].count; ++i) {
    const auto it = f.keys.find(kTables[t].keys[i].key);
    if (it == f.keys.end() || it->second != kTables[t].keys[i].text)
      return false;
  }
  return true;
}
} // namespace

int main() {
  // The tables as 0x1421ff0b0 names them ("/Game/Local/Localize/%s.%s" over 0x146f69710's index 5 and 17).
  static_assert(kTableCount == 2, "ItemStringTable and StringTable_UI");
  assert(std::wstring(kTables[0].id) == L"/Game/Local/Localize/ItemStringTable.ItemStringTable");
  assert(std::wstring(kTables[1].id) == L"/Game/Local/Localize/StringTable_UI.StringTable_UI");
  assert(std::string(kTables[0].name) == "ItemStringTable" && std::string(kTables[1].name) == "StringTable_UI");
  assert(kTables[0].count == 20 && kTables[1].count == 20 && kMetaLock == 0x148);

  // The keys: unique, the names SP's rows give (ItemTable's Name, TurntableSoundTable's TitleStringKey), not the
  // copyright keys, each with a text.
  std::set<std::string> keys;
  for (size_t t = 0; t < kTableCount; ++t)
    for (size_t i = 0; i < kTables[t].count; ++i) {
      const std::string key = ascii(kTables[t].keys[i].key), text = ascii(kTables[t].keys[i].text);
      assert(keys.insert(key).second && !text.empty());
      if (t == 0)
        assert(key.rfind("Item_SP_LP_", 0) == 0 && key.size() > 5 && key.substr(key.size() - 5) == "_Name" &&
               text.rfind("Survival Protocol LP: ", 0) == 0);
      else
        assert(key.rfind("UI_Turntable_Music_SP_", 0) == 0);
    }
  assert(keys.size() == 40 && !keys.count("UI_Lobby_CopyRight") && !keys.count("UI_Lobby_CopyRight_PC"));
  // Each item key's title is the turntable key's with "Survival Protocol LP: " before it.
  for (size_t i = 0; i < kTables[0].count; ++i) {
    const std::string item = ascii(kItemKeys[i].key), ui = ascii(kUiKeys[i].key);
    assert(item.substr(11, item.size() - 16) == ui.substr(22));
    assert(ascii(kItemKeys[i].text) == "Survival Protocol LP: " + ascii(kUiKeys[i].text));
  }

  Fake g;
  Passes p;
  const std::u16string shipped = u"UI_Turntable_Music_Other";
  g.tables[1].keys[shipped] = u"A shipped title"; // SB's own key: never touched.

  // Not registered yet, then registered but not loaded: nothing is read or added; every table opened is closed.
  pass(g, p);
  g.tables[0].registered = g.tables[1].registered = true;
  pass(g, p);
  assert(g.adds == 0 && g.closes == 4 && g.opened.size() == 4 && !p.filled[0] && !p.filled[1]);

  // StringTable_UI loads first: its 20 keys go in under both locks, ItemStringTable waits.
  g.tables[1].loaded = true;
  pass(g, p);
  assert(g.adds == 20 && g.unlocked_adds == 0 && holds_all(g.tables[1], 1) && g.tables[0].keys.empty());
  assert(g.tables[1].keys.size() == 21 && g.tables[1].keys[shipped] == u"A shipped title");
  assert(p.filled[1] && p.passes[1] == 1 && p.added[1] == 20 && !p.filled[0]);
  assert(line(1, pack(p.passes[1], p.added[1])) == "sptext StringTable_UI: 20 of SP's 20 keys added (pass 1)");

  // ItemStringTable loads with 3 of SP's keys already in (SP's old pak): those keep their text, the 17 others go in.
  g.tables[0].loaded = true;
  g.tables[0].keys[kItemKeys[0].key] = u"old";
  g.tables[0].keys[kItemKeys[7].key] = u"old";
  g.tables[0].keys[kItemKeys[19].key] = u"old";
  pass(g, p);
  assert(g.adds == 37 && p.added[0] == 17 && p.passes[0] == 1 && p.passes[1] == 1);
  assert(g.tables[0].keys.size() == 20 && g.tables[0].keys[kItemKeys[7].key] == u"old");
  assert(line(0, pack(p.passes[0], p.added[0])) == "sptext ItemStringTable: 17 of SP's 20 keys added (pass 1)");

  // Filled: the next passes only look for each table's first key.
  pass(g, p);
  pass(g, p);
  assert(g.adds == 37 && p.passes[0] == 1 && p.passes[1] == 1);

  // StringTable_UI loaded again without SP's keys (the engine dropped it): they go in once more, pass 2.
  g.tables[1].keys = {{shipped, u"A shipped title"}};
  pass(g, p);
  assert(g.adds == 57 && holds_all(g.tables[1], 1) && p.passes[1] == 2 && p.added[1] == 20 && p.passes[0] == 1);
  assert(line(1, pack(p.passes[1], p.added[1])) == "sptext StringTable_UI: 20 of SP's 20 keys added (pass 2)");

  // Unloaded again: a wait, nothing written, nothing removed.
  g.tables[1].loaded = false;
  pass(g, p);
  assert(g.adds == 57 && g.tables[1].keys.size() == 21);
  assert(g.closes == int(g.opened.size()) && g.tables[0].locks == 0 && g.tables[1].locks == 0);
  std::puts("sp text: ok");
  return 0;
}
