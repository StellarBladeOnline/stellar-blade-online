// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's own map screen in SBO Xion (world.mapmarks), with SBO's places on it as SB's own icons. No Windows types.
//
// Three things keep SB's map shut there, since the zone's row is of type 5, a Boss Challenge's (sboxion_rows.h):
// 1. The map page's "is it unlocked" (vtable 0x145c27d60 +0xa0) says no in a type 5 zone.
// 2. The map key's function 0x141e33500 lets only pages 1, 4 and 5 through there. The map is page 3. It also wants the
//    story achievement that SB's constant GameMenu_OpenMapAchievement names, which an Online character never earned.
// 3. The page finds its map by the world's alias: SB's index over WorldMapTable's column WorldAlias. No row names SBO
//    Xion's world.
// While EVE is in SBO Xion the first two say yes, and the row of SB's Xion, Xion_Ground, belongs to SBO Xion's world. So
// SB shows its own picture of Xion and none of its own places, which belong to the other world. The row's links to the
// maps below and above are taken out too. All of it is put back when she leaves and at sbo off.
//
// SB shows a map only while EVE's feet are inside the box of the map's volume (0x142293d10). Xion_Ground's box ends at
// Z -1100. The floor of SBO Xion's lower level lies at -1103 to -1107, so the box is made taller while the row is SBO
// Xion's.
//
// SB's icons come from a list the page fills at each rebuild (FUN_141de23e0). It starts with the entries of an array of
// the page (+0x1f8), which SB leaves empty. The page's tick (vtable +0x48) is where ours are put into it, for that call
// only.
//
// Ghidra, build 26123051, 2026-12-21. Nothing here is saved.
#pragma once

#include <charconv>
#include <cstddef>
#include <cstdint>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#include "game/memory.h"        // plausible(), kImageBase
#include "game/quests/engine.h" // kNoneName
#include "game/travel.h"        // kRegistryAt
#include "game/types.h"         // fight::kTables, kTablesAt
#include "rows/rows.h"          // lion::kTableVtable

namespace sbo::mapmarks {

// The map page's vtable slots and what they hold: its tick (logic, seconds) and its "is it unlocked" (logic).
constexpr uint64_t kTickSlot = 0x145c27da8, kTick = 0x141dde710, kUnlockedSlot = 0x145c27e00, kUnlocked = 0x141ddfd50;
// The map key's test in a type 5 zone: LEA EAX,[RDI-4] and CMP EAX,1. The four bytes from the first one's operand to
// the second one's: pages 4 and 5 pass. With kKeyOurs 3, 4 and 5 do.
constexpr uint64_t kKeyTest = 0x141e3358f;
constexpr uint32_t kKeyTheirs = 0x01f883fc, kKeyOurs = 0x02f883fd;
// The same function after its look for that achievement: the distance of the JZ 0x141e3368a to the function's end. With
// 0 the JZ goes to the next instruction, as an achievement that is there does.
constexpr uint64_t kKeyEarned = 0x141e3368c;
constexpr uint32_t kEarnedTheirs = 0x000001c7, kEarnedOurs = 0;
// SB's index of a table: find a column in it (map, &place, FName; -1 absent), and add a row to it (table, &row name,
// block, &columns), which AddRow 0x1441815b0 calls. The second reads of a column's property only its offset in the block.
constexpr uint64_t kColumnFind = 0x141aa7780, kIndexAdd = 0x144182060;
constexpr size_t kIndex = 0x170, kPropertyOffset = 0x4c;
// SB's tables by number: a map in the registry (fight::kTablesAt) of {number, weak pointer, ...}. 0x78 is WorldMapTable.
constexpr size_t kTableList = 0x8, kTableCount = 0x10, kTableElement = 0x14, kTableWeak = 4;
constexpr int32_t kWorldMap = 0x78, kMaxTables = 4096;
// A row of WorldMapTable: the world it belongs to, the maps its two page buttons open.
constexpr size_t kAlias = 0x14, kPrevious = 0x1c, kNext = 0x24;
constexpr const char *kRow = "Xion_Ground", *kTheirWorld = "Xion", *kOurWorld = "SBO_Xion", *kZone = "Zone_SBO_Xion",
                     *kColumn = "WorldAlias";
// The page: rebuild the icons at the next tick, the array its rebuild starts from {data, count, max}, its map's name.
constexpr size_t kRebuild = 0x110, kGiven = 0x1f8, kGivenCount = 0x200, kGivenMax = 0x204, kShownMap = 0xc0;

constexpr size_t kMaxMarks = 16, kMaxId = 24;

struct Mark {
  std::string id;
  float at[3] = {};
  bool followed = false; // The player follows it: SB's icon and its words say so.
};
using Marks = std::vector<Mark>;

// "<id>:<x>:<y>:<z>" words with one space between, 1 to kMaxMarks of them, in whole cm, with ":1" after one the player
// follows. An id is of a-z, 0-9 and _.
inline bool parse(std::string_view text, Marks &out) {
  Marks marks;
  while (true) {
    const size_t space = text.find(' ');
    const std::string_view word = text.substr(0, space);
    const size_t colon = word.find(':');
    if (colon == std::string_view::npos || !colon || colon > kMaxId || marks.size() == kMaxMarks)
      return false;
    Mark m;
    m.id = word.substr(0, colon);
    if (m.id.find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789_") != std::string::npos)
      return false;
    const char *p = word.data() + colon, *const end = word.data() + word.size();
    for (float &v : m.at) {
      int32_t n = 0;
      if (p == end || *p++ != ':')
        return false;
      const auto [next, error] = std::from_chars(p, end, n);
      if (error != std::errc())
        return false;
      p = next, v = float(n);
    }
    m.followed = std::string_view(p, size_t(end - p)) == ":1";
    if (p != end && !m.followed)
      return false;
    marks.push_back(std::move(m));
    if (space == std::string_view::npos)
      break;
    text.remove_prefix(space + 1);
  }
  out = std::move(marks);
  return true;
}

// SB's icon entry. type 10 is a place, with its picture by the tag.
struct Text {
  const char16_t *data = nullptr;
  int32_t num = 0, max = 0; // num with the null.
};
struct Entry {
  int32_t type = 10, state = 0;
  uint64_t quest = 0;
  float at[3] = {};
  int32_t pad = 0;
  Text title, about; // Keys of SB's texts.
  uint64_t target = 0, tag = 0;
  uint8_t tracked = 0, dim = 0;
  int32_t pin = -1;
};
static_assert(sizeof(Entry) == 0x58 && offsetof(Entry, at) == 0x10 && offsetof(Entry, title) == 0x20 &&
              offsetof(Entry, about) == 0x30 && offsetof(Entry, target) == 0x40 && offsetof(Entry, tag) == 0x48 &&
              offsetof(Entry, dim) == 0x51 && offsetof(Entry, pin) == 0x54);

constexpr const char *kTag = "Shop"; // SB's own picture until Lua gives the icon its own.
constexpr const char16_t *kTitle = u"UI_SBO_Map_"; // With the mark's id: Lua knows the icon by it.
// With the mark's id: the target SB follows at a click (FUN_141dfb8d0). No table of SB's has that name, so SB's list of
// followed targets drops it at once and Lua follows the place (world/mapmarks/skin.lua). Without a name of its own the
// next click would take the player's first map pin out of that list, since a pin has none.
constexpr const char *kTarget = "SBO_";

// The entries of marks, their texts beside them. SB copies both.
struct Entries {
  std::vector<std::u16string> titles;
  std::vector<Entry> list;
  // name(text): the FName.
  template <class Name> void make(const Marks &marks, uint64_t tag, Name &&name) {
    titles.clear(), list.clear();
    titles.reserve(marks.size());
    for (const Mark &m : marks) {
      titles.push_back(kTitle + std::u16string(m.id.begin(), m.id.end()));
      Entry e;
      e.at[0] = m.at[0], e.at[1] = m.at[1], e.at[2] = m.at[2];
      const int32_t n = int32_t(titles.back().size() + 1);
      e.title = {titles.back().c_str(), n, n};
      e.target = name((kTarget + m.id).c_str()), e.tag = tag, e.tracked = m.followed;
      list.push_back(e);
    }
  }
};

// Xion_Ground's row while it is SBO Xion's: where it is and what it held.
struct Held {
  uint64_t row = 0;
  uint64_t alias = 0, previous = 0, next = 0;
};

// Gives SB's row to SBO Xion's world: nullptr and held filled, or the word for what was not as expected, with nothing
// written. Game: read(address, out, n), write(address, in, n), name(text) the FName, object(weak pointer's address),
// row(table, FName) 0 when absent, column(table, FName) whether SB's index has it, index(table, row name, block,
// column's {name, property}).
template <class Game> const char *take(Game &g, uint64_t base, Held &held) {
  const auto get = [&g](uint64_t at, auto &out) { return g.read(at, &out, sizeof out); };
  uint64_t holder = 0, registry = 0, list = 0, table = 0;
  int32_t count = 0;
  uint32_t none_index = 0;
  if (!get(base + (quest::kNoneName - game::kImageBase), none_index) ||
      !get(base + (fight::kTables - game::kImageBase), holder) || !game::plausible(holder) ||
      !get(holder + fight::kTablesAt, registry) || !game::plausible(registry) || !get(registry + kTableList, list) ||
      !game::plausible(list) || !get(registry + kTableCount, count) || count < 0 || count > kMaxTables)
    return "registry";
  for (int32_t i = 0; i < count && !table; ++i) {
    const uint64_t at = list + kTableElement * uint64_t(i);
    int32_t number = 0;
    uint64_t vtable = 0;
    if (!get(at, number))
      return "registry";
    if (number != kWorldMap)
      continue;
    table = g.object(at + kTableWeak);
    if (!game::plausible(table) || !get(table, vtable) || vtable != base + (lion::kTableVtable - game::kImageBase))
      table = 0;
  }
  if (!table)
    return "table";
  const uint64_t name = g.name(kRow), ours = g.name(kOurWorld), column = g.name(kColumn);
  Held h;
  h.row = g.row(table, name);
  if (!game::plausible(h.row))
    return "row";
  if (!get(h.row + kAlias, h.alias) || !get(h.row + kPrevious, h.previous) || !get(h.row + kNext, h.next) ||
      h.alias != g.name(kTheirWorld))
    return "alias";
  if (!g.column(table, column))
    return "index";
  g.index(table, name, ours, column); // The same row again changes nothing: it is a map's key.
  const uint64_t none = none_index;
  g.write(h.row + kAlias, &ours, sizeof ours);
  g.write(h.row + kPrevious, &none, sizeof none);
  g.write(h.row + kNext, &none, sizeof none);
  held = h;
  return nullptr;
}
template <class Game> void give_back(Game &g, Held &held) {
  if (!held.row)
    return;
  g.write(held.row + kAlias, &held.alias, sizeof held.alias);
  g.write(held.row + kPrevious, &held.previous, sizeof held.previous);
  g.write(held.row + kNext, &held.next, sizeof held.next);
  held = {};
}

// SB's map volume of a map (0x142293d10 and 0x1425c2d10): the registry's world, its places, their map from a map's name
// to its SBWorldMapVolume, and that actor's box component. SB works the box out of the component's place in the world
// at each look, a brush of 100 cm to each side.
constexpr size_t kRegistryWorld = 0x58, kWorldPlaces = 0x28, kVolumes = 0x418, kVolumeActor = 8, kVolumeBox = 0x2e0,
                 kBoxPlace = 0x1f0;
struct Box { // UE's FTransform.
  float turn[4], at[4], scale[4];
};
// Xion_Ground's in E04_LD_Respawn, as SB ships it: Z -1100 to 2100. Ours: -1500 to 2500, under the lowest cell EVE
// walks in SBO Xion (-1195).
constexpr Box kTheirBox = {{0, 0, 0, 1}, {-5020, 5200, 500, 0}, {305.859375f, 305.859375f, 16, 0}};
constexpr float kOurHeight = 20;

// The box of Xion_Ground ours or SB's. Its level streams in after EVE, so this is asked each frame. Nothing is written
// when the box is not the one above. Game: pair(map, FName) the address of a map's pair, 0 when absent.
template <class Game> void stretch(Game &g, uint64_t base, bool ours) {
  const auto next = [&g](uint64_t at, uint64_t &out) { return g.read(at, &out, sizeof out) && game::plausible(out); };
  uint64_t registry = 0, world = 0, places = 0, actor = 0, component = 0;
  if (!next(base + (travel::kRegistryAt - game::kImageBase), registry) || !next(registry + kRegistryWorld, world) ||
      !next(world + kWorldPlaces, places))
    return;
  const uint64_t pair = g.pair(places + kVolumes, g.name(kRow));
  Box box{};
  if (!pair || !next(pair + kVolumeActor, actor) || !next(actor + kVolumeBox, component) ||
      !g.read(component + kBoxPlace, &box, sizeof box))
    return;
  const float from = ours ? kTheirBox.scale[2] : kOurHeight, to = ours ? kOurHeight : kTheirBox.scale[2];
  if (box.scale[2] != from || box.scale[0] != kTheirBox.scale[0] || box.scale[1] != kTheirBox.scale[1] ||
      box.at[0] != kTheirBox.at[0] || box.at[1] != kTheirBox.at[1] || box.at[2] != kTheirBox.at[2])
    return;
  g.write(component + kBoxPlace + offsetof(Box, scale) + 2 * sizeof(float), &to, sizeof to);
}

// Before the page's tick: ours into its empty array when it is about to rebuild, or fresh asks it to. True when given;
// after() then takes them out again, since the page frees that array itself.
template <class Game> bool before(Game &g, uint64_t page, const std::vector<Entry> &list, bool fresh) {
  uint8_t rebuild = 0;
  uint64_t data = 0;
  int32_t count = 0;
  if (!g.read(page + kRebuild, &rebuild, 1) || !g.read(page + kGiven, &data, 8) ||
      !g.read(page + kGivenCount, &count, 4) || data || count || !(rebuild || fresh))
    return false;
  if (!rebuild) {
    rebuild = 1;
    g.write(page + kRebuild, &rebuild, 1);
  }
  if (list.empty())
    return false;
  data = reinterpret_cast<uint64_t>(list.data()), count = int32_t(list.size());
  g.write(page + kGiven, &data, 8);
  g.write(page + kGivenCount, &count, 4);
  g.write(page + kGivenMax, &count, 4);
  return true;
}
template <class Game> void after(Game &g, uint64_t page) {
  const uint64_t none[2] = {};
  g.write(page + kGiven, none, sizeof none);
}

// sbo-status.txt's line: mapmarks=<on, off, build, fault, or the word of what was refused> open=<0 or 1> marks=<n>
// built=<how often the page took them>.
inline std::string status_line(const char *why, bool open, size_t marks, uint32_t built) {
  return std::string("mapmarks=") + why + " open=" + (open ? "1" : "0") + " marks=" + std::to_string(marks) +
         " built=" + std::to_string(built);
}

} // namespace sbo::mapmarks
