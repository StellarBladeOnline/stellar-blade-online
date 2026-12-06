// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Survival Protocol's text keys, the native half free of Windows: the 20 keys SP v0.1.8 adds to ItemStringTable (its
// records' item names) and the 20 it adds to StringTable_UI (the turntable's titles), added at run time to SB's live
// tables so SP no longer ships the two tables whole. SP's rows (online/modes/sp/sp_rows.h) name these keys: ItemTable's
// Name and TurntableSoundTable's TitleStringKey. The 2 copyright keys SP's StringTable_UI changes are an older build's
// text and are left alone. tests/native/online/modes/sp/text_test.cpp checks it on the build machine.
//
// Read in Ghidra on build 26123051. Both tables are UStringTable (class 0x14495fbb0), not UDataTable: no AddRow. SB
// names its 18 string tables in a list at 0x146f69710 (0x10 each, filled at static init by 0x1408079c0):
// ItemStringTable is index 5 and StringTable_UI index 17. The boot load 0x1421ff0b0 loads each as
// "/Game/Local/Localize/<name>.<name>". A string table text's GetDisplayString (0x14287d690) runs ResolveStringTableEntry (0x14287e8a0), which caches only a found entry: a key added later shows
// at its next read. The build has no FStringTable::SetSourceString. ImportStrings (0x14285f990) first calls
// ClearSourceStrings (0x14285e8e0), so it is never called here. A key goes in by ImportStrings' own per-key steps
// (14285ffb1-142860143) under its two locks: FStringTable +0xd0 (KeysToEntries and DisplayStringsToKeys) then +0x148
// (the metadata), the order ImportStrings and ClearSourceStrings take them. Nothing is ever removed: a key already in
// the table (SP's old pak, a pass before) is left as it is.
#pragma once

#include <cstddef>
#include <cstdint>
#include <string>

namespace sbo::sptext {
// FStringTable's second lock, KeyMetaDataCS: ImportStrings enters it at 0x14285fccf, right after +0xd0 at 0x14285fcb3.
// The first lock, the table's loaded byte, its namespace, its two maps and the calls are game/camp_text.h's.
constexpr size_t kMetaLock = 0x148;
constexpr uint64_t kCheckMs = 250;

struct Key {
  const char16_t *key, *text;
};
// SP v0.1.8's ItemStringTable keys, in its table's order. English only, as SP ships them: no localization names these
// keys, so every culture shows the source.
constexpr Key kItemKeys[] = {
    {u"Item_SP_LP_d1_a_Name", u"Survival Protocol LP: Sector One Combat"},
    {u"Item_SP_LP_d1_b_Name", u"Survival Protocol LP: Vector Surge"},
    {u"Item_SP_LP_win_a_Name", u"Survival Protocol LP: Mission Accomplished"},
    {u"Item_SP_LP_fail_a_Name", u"Survival Protocol LP: System Failure"},
    {u"Item_SP_LP_d2_a_Name", u"Survival Protocol LP: Arena Protocol"},
    {u"Item_SP_LP_d2_b_Name", u"Survival Protocol LP: Grid Sector Apocalypse"},
    {u"Item_SP_LP_win_b_Name", u"Survival Protocol LP: Mission Accomplished II"},
    {u"Item_SP_LP_fail_b_Name", u"Survival Protocol LP: Signal Terminated"},
    {u"Item_SP_LP_d3_a_Name", u"Survival Protocol LP: Choked Blade Arena"},
    {u"Item_SP_LP_d3_b_Name", u"Survival Protocol LP: Steel and Circuit"},
    {u"Item_SP_LP_sub_a_Name", u"Survival Protocol LP: Cryogenic Arena Fight"},
    {u"Item_SP_LP_d4_a_Name", u"Survival Protocol LP: Grid Sector Carnage"},
    {u"Item_SP_LP_d4_b_Name", u"Survival Protocol LP: Titan Arena Shutdown"},
    {u"Item_SP_LP_sub_b_Name", u"Survival Protocol LP: Subzero Matrix Combat"},
    {u"Item_SP_LP_final_a_Name", u"Survival Protocol LP: Apex Sentinel"},
    {u"Item_SP_LP_d5_a_Name", u"Survival Protocol LP: Industrial Nightmare Arena"},
    {u"Item_SP_LP_d5_b_Name", u"Survival Protocol LP: Abyssal Arena"},
    {u"Item_SP_LP_final_b_Name", u"Survival Protocol LP: Apex of the Machine Deity"},
    {u"Item_SP_LP_d5_c_Name", u"Survival Protocol LP: Nightmare Overdrive"},
    {u"Item_SP_LP_omega_a_Name", u"Survival Protocol LP: Final Boss Overdrive"},
};
// SP v0.1.8's StringTable_UI keys, in its table's order.
constexpr Key kUiKeys[] = {
    {u"UI_Turntable_Music_SP_d1_a", u"Sector One Combat"},
    {u"UI_Turntable_Music_SP_d1_b", u"Vector Surge"},
    {u"UI_Turntable_Music_SP_win_a", u"Mission Accomplished"},
    {u"UI_Turntable_Music_SP_fail_a", u"System Failure"},
    {u"UI_Turntable_Music_SP_d2_a", u"Arena Protocol"},
    {u"UI_Turntable_Music_SP_d2_b", u"Grid Sector Apocalypse"},
    {u"UI_Turntable_Music_SP_win_b", u"Mission Accomplished II"},
    {u"UI_Turntable_Music_SP_fail_b", u"Signal Terminated"},
    {u"UI_Turntable_Music_SP_d3_a", u"Choked Blade Arena"},
    {u"UI_Turntable_Music_SP_d3_b", u"Steel and Circuit"},
    {u"UI_Turntable_Music_SP_sub_a", u"Cryogenic Arena Fight"},
    {u"UI_Turntable_Music_SP_d4_a", u"Grid Sector Carnage"},
    {u"UI_Turntable_Music_SP_d4_b", u"Titan Arena Shutdown"},
    {u"UI_Turntable_Music_SP_sub_b", u"Subzero Matrix Combat"},
    {u"UI_Turntable_Music_SP_final_a", u"Apex Sentinel"},
    {u"UI_Turntable_Music_SP_d5_a", u"Industrial Nightmare Arena"},
    {u"UI_Turntable_Music_SP_d5_b", u"Abyssal Arena"},
    {u"UI_Turntable_Music_SP_final_b", u"Apex of the Machine Deity"},
    {u"UI_Turntable_Music_SP_d5_c", u"Nightmare Overdrive"},
    {u"UI_Turntable_Music_SP_omega_a", u"Final Boss Overdrive"},
};
// A table: its id as the boot load 0x1421ff0b0 builds it (an FName, no number suffix), its name for the log, its keys.
struct Table {
  const wchar_t *id;
  const char *name;
  const Key *keys;
  size_t count;
};
constexpr Table kTables[] = {
    {L"/Game/Local/Localize/ItemStringTable.ItemStringTable", "ItemStringTable", kItemKeys,
     sizeof kItemKeys / sizeof *kItemKeys},
    {L"/Game/Local/Localize/StringTable_UI.StringTable_UI", "StringTable_UI", kUiKeys,
     sizeof kUiKeys / sizeof *kUiKeys},
};
constexpr size_t kTableCount = sizeof kTables / sizeof *kTables;

// What the passes did, the game thread's: per table, whether a pass ended, the passes that wrote and the keys the
// last of them added.
struct Passes {
  bool filled[kTableCount] = {};
  uint32_t passes[kTableCount] = {}, added[kTableCount] = {};
};

// One pass over both tables. Game: open(t) true when table t is registered and loaded (it holds the table until
// close(t), which is always called), has(t, key), lock(t) and unlock(t) (both of the table's locks), add(t, key, text).
// A table is written until a pass ended, then again only when it no longer holds its first key: the engine dropped and
// loaded it again [inference: not seen in game]. Only absent keys are added.
template <class Game> void pass(Game &g, Passes &p) {
  for (size_t t = 0; t < kTableCount; ++t) {
    const Table &table = kTables[t];
    if (g.open(t) && (!p.filled[t] || !g.has(t, table.keys[0].key))) {
      uint32_t added = 0;
      g.lock(t);
      for (size_t i = 0; i < table.count; ++i)
        if (!g.has(t, table.keys[i].key))
          g.add(t, table.keys[i].key, table.keys[i].text), ++added;
      g.unlock(t);
      p.filled[t] = true, p.added[t] = added, ++p.passes[t];
    }
    g.close(t);
  }
}

// The word the game thread publishes for a table. The worker's log line for it.
constexpr uint32_t pack(uint32_t passes, uint32_t added) { return passes << 8 | (added & 0xff); }
inline std::string line(size_t t, uint32_t word) {
  return std::string("sptext ") + kTables[t].name + ": " + std::to_string(word & 0xff) + " of SP's " +
         std::to_string(kTables[t].count) + " keys added (pass " + std::to_string(word >> 8) + ")";
}
} // namespace sbo::sptext
