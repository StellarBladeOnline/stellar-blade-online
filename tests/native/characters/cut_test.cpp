// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The cut swap's decisions (characters/cut.h) on the build machine: the player's slot 0 with a suit of the cut table
// gets the cut; another actor, another slot, an SBOChar_ body, the Online save, no row and the swap off keep SB's
// name; a suit with no cut gets the row's own body with one line per mesh; all 17 parameters reach SB unchanged but
// R8; a faulting decision still runs SB's call; a cut that did not load is tried with the row's own body, then SB's
// name; the cut is latched only when a later call dressed; both text forms and FNames with a trailing number or a
// leading zero match; the coop slot played picks the store's row; a suit with no skin material takes its one cut in
// the folder all; the prologue compare; the store's shared fixture.
#include "characters/cut.h"
#include "rows/rows.h"
#include <algorithm>
#include <cassert>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
using namespace sbo::charcut;
namespace {
struct Fake {
  bool is_coop = true, is_busy = false, fault = false;
  int slot = 2;
  Slots store;
  uint64_t me = 0x1000;
  std::map<uint32_t, std::string> pool; // Comparison index to text, as the name pool holds it.
  std::map<uint64_t, uint64_t> meshes;  // Character to slot 0's mesh.
  std::vector<std::string> lines;
  bool coop() { return is_coop; }
  int entered() { return slot; }
  int row(int s) { return store.row[s]; }
  bool busy() { return is_busy; }
  std::string five; // Slot 5's alias, empty for none.
  size_t slot5(char *out, size_t cap) {
    if (five.size() >= cap)
      return 0;
    std::memcpy(out, five.c_str(), five.size() + 1);
    return five.size();
  }
  uint64_t player() {
    if (fault)
      throw 1;
    return me;
  }
  // FName's split of a trailing number (rows.h's split_number), the text pooled once.
  uint64_t name(const char *text) {
    const sbo::lion::NameParts p = sbo::lion::split_number(text);
    const std::string base(text, p.len);
    for (const auto &e : pool)
      if (e.second == base)
        return uint64_t(p.number) << 32 | e.first;
    const uint32_t index = uint32_t(pool.size() + 1);
    pool[index] = base;
    return uint64_t(p.number) << 32 | index;
  }
  size_t text(uint64_t n, char *out, size_t cap) {
    auto it = pool.find(uint32_t(n));
    if (it == pool.end())
      return 0;
    std::string t = it->second;
    if (n >> 32)
      t += "_" + std::to_string((n >> 32) - 1);
    if (t.size() >= cap)
      return 0;
    std::memcpy(out, t.c_str(), t.size() + 1);
    return t.size();
  }
  uint64_t mesh(uint64_t c) { return meshes[c]; }
  template <class F> bool guard(F &&f) {
    try {
      f();
      return true;
    } catch (int) {
      return false;
    }
  }
  void say(const char *line) { lines.push_back(line); }
};
// SB's SetMeshInfo stand-in: records each call; a name in fails does not load (AL 0, mesh unchanged); refuse makes
// every call exit early.
struct Sb {
  explicit Sb(Fake &fake) : f(fake) {}
  Fake &f;
  std::vector<Args> calls;
  std::vector<uint64_t> fails;
  bool refuse = false;
  uint64_t operator()(const Args &a) {
    calls.push_back(a);
    if (refuse || std::find(fails.begin(), fails.end(), a.v[2]) != fails.end())
      return 0xabcd00; // AL 0, the high bytes SB's.
    f.meshes[a.v[0]] = a.v[2] + 0x7000000000000000ull; // The loaded mesh: a stand-in object per name.
    return 0xabcd01;
  }
};
Args args(uint64_t character, uint64_t slot, uint64_t mesh) {
  Args a;
  for (size_t k = 0; k < kParams; ++k)
    a.v[k] = 0x5100 + k;
  a.v[0] = character;
  a.v[1] = slot;
  a.v[2] = mesh;
  return a;
}
const char *const kTable[] = {"CH_P_EVE_20", "CH_P_EVE_09", "CH_P_EVE_49"};
std::string body(int row) { return kRows[row].body; }
std::string file(const char *path) {
  std::ifstream in(path, std::ios::binary);
  std::stringstream s;
  s << in.rdbuf();
  return s.str();
}
} // namespace

int main() {
  const std::string fixture = file("tests/native/characters/sbo-character-slots.txt");
  assert(!fixture.empty());
  const Slots from_file = parse_slots(fixture.data(), fixture.size());
  assert(from_file.row[2] == row_of("lily_stargazer", 14) && from_file.row[0] == -1 && from_file.row[1] == -1);
  // Lily's rows equal the roster's bodies and the skin groups' rows.
  const std::string roster = file("mod/StellarBladeOnline/Scripts/characters/roster.lua"),
                    skins = file("mod/StellarBladeOnline/Scripts/characters/skins.lua");
  for (const Row &r : kRows) {
    const size_t at = roster.find(std::string("{id='") + r.id + "',");
    assert(at != std::string::npos);
    assert(roster.find(std::string("body='") + r.body + "'", at) < roster.find("{id='", at + 1));
    assert(skins.find(std::string("    ") + r.id + "='" + r.group + "',") != std::string::npos);
  }
  // The store: unknown fields and lines skipped, '-' and an unknown row are none, the last line of a slot wins.
  const char store[] = "slot=1 id=lily row=lily\r\nnonsense\nslot=4 row=kaya\nslot=3 row=lily_yorha x=1\n"
                       "slot=9 row=lily\nslot=1 row=-\nslot=0 row=lily_dayoff";
  const Slots s5 = parse_slots(store, sizeof store - 1);
  assert(s5.row[0] == 5 && s5.row[1] == -1 && s5.row[3] == 6 && s5.row[4] == -1 && s5.row[2] == -1);
  // A read in the gap of link.lua's put (the store removed, the new one not yet renamed) keeps the rows.
  const Slots kept = read_slots(s5, "", 0, false);
  assert(kept.row[0] == 5 && kept.row[3] == 6 && kept.row[1] == -1);
  assert(read_slots(Slots{}, "", 0, false).row[0] == -1);
  const Slots read = read_slots(s5, "slot=0 row=-", 12, true);
  assert(read.row[0] == -1 && read.row[3] == -1);
  // The prologue compare.
  uint8_t bytes[12];
  std::memcpy(bytes, kPrologue, 12);
  assert(pinned(bytes));
  bytes[11] = 0x56;
  assert(!pinned(bytes));
  // Both text forms of a suit, a DLC suit, and what is not one of EVE's suits.
  const char *asset = nullptr;
  const char *quoted = "SkeletalMesh'/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20'";
  assert(eve_asset(quoted, std::strlen(quoted), asset) == 11 && std::string(asset, 11) == "CH_P_EVE_20");
  const char *bare = "/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09";
  assert(eve_asset(bare, std::strlen(bare), asset) == 11 && std::string(asset, 11) == "CH_P_EVE_09");
  const char *dlc = "/Game/DLC_1/Art/Character/PC/CH_P_EVE_Nier_01/CH_P_EVE_Nier_01.CH_P_EVE_Nier_01";
  assert(eve_asset(dlc, std::strlen(dlc), asset) == 16);
  for (const char *other : {"/Game/Art/Character/SBO/Kaya/SBO_Kaya_Body.SBO_Kaya_Body",
                            "/Game/Art/Character/NPC/CH_NPC_TachyNPC/CH_NPC_TachyNPC_Body.CH_NPC_TachyNPC_Body",
                            "/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20", "CH_P_EVE_20", ""})
    assert(eve_asset(other, std::strlen(other), asset) == 0);

  const int stargazer = row_of("lily_stargazer", 14);
  // The player's slot 0 with a suit of the table: the cut, the 16 other parameters unchanged.
  {
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    State s;
    s.on = true;
    s.cuts = kTable;
    s.cut_count = 3;
    Sb sb(f);
    const uint64_t suit = f.name("SkeletalMesh'/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20'");
    const Args a = args(f.me, 0xdead00000000ull, suit); // EDX 0, the register's high half not SB's.
    assert(dress(f, s, a, sb) == 0xabcd01);
    assert(sb.calls.size() == 1);
    char t[kMaxText];
    assert(f.text(sb.calls[0].v[2], t, sizeof t) &&
           std::string(t) == "/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_20.CH_P_EVE_20");
    for (size_t k = 0; k < kParams; ++k)
      assert(k == 2 || sb.calls[0].v[k] == a.v[k]);
    assert(f.lines.empty() && s.swaps == 1);
    // The bare form, a trailing number (CH_P_EVE_20: base CH_P_EVE_20.CH_P_EVE, number 21) and a leading zero
    // (CH_P_EVE_09: whole text, number 0) match too.
    const uint64_t bare20 = f.name("/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20");
    assert(bare20 >> 32 == 21);
    const uint64_t bare09 = f.name("/Game/Art/Character/PC/CH_P_EVE_09/CH_P_EVE_09.CH_P_EVE_09");
    assert(bare09 >> 32 == 0);
    sb.calls.clear();
    dress(f, s, args(f.me, 0, bare20), sb);
    dress(f, s, args(f.me, 0, bare09), sb);
    assert(sb.calls.size() == 2);
    assert(f.text(sb.calls[0].v[2], t, sizeof t) &&
           std::string(t) == "/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_20.CH_P_EVE_20");
    assert(f.text(sb.calls[1].v[2], t, sizeof t) &&
           std::string(t) == "/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_09.CH_P_EVE_09");
    // R8 unchanged: another actor, another slot, an SBOChar_ body, the Online save, no row, the swap off.
    const uint64_t kaya = f.name("/Game/Art/Character/SBO/Kaya/SBO_Kaya_Body.SBO_Kaya_Body");
    struct Case {
      uint64_t character, slot, mesh;
      bool coop, on;
      int row;
    };
    for (const Case &c : {Case{0x2000, 0, suit, true, true, stargazer}, Case{f.me, 1, suit, true, true, stargazer},
                          Case{f.me, 0, kaya, true, true, stargazer}, Case{f.me, 0, suit, false, true, stargazer},
                          Case{f.me, 0, suit, true, true, -1}, Case{f.me, 0, suit, true, false, stargazer}}) {
      f.is_coop = c.coop;
      s.on = c.on;
      f.store.row[2] = int8_t(c.row);
      sb.calls.clear();
      const Args b = args(c.character, c.slot, c.mesh);
      dress(f, s, b, sb);
      assert(sb.calls.size() == 1 && std::memcmp(sb.calls[0].v, b.v, sizeof b.v) == 0);
    }
    f.is_coop = true;
    s.on = true;
    f.store.row[2] = int8_t(stargazer);
    // Raven's and Scarlet's bodies are SB's suits BS_Raven_Hair and BS_Nikke_01 too (review F2): with their SBOChar_
    // item in slot 5, R8 stays SB's; with SB's suit there, Lily's row dresses.
    for (const char *path : {"/Game/Art/Character/PC/CH_P_EVE_11/CH_P_EVE_11_1.CH_P_EVE_11_1",
                             "/Game/DLC_2/Art/Character/PC/CH_P_EVE_Nikke_01/CH_P_EVE_Nikke_01.CH_P_EVE_Nikke_01"}) {
      const uint64_t m = f.name(path);
      for (const char *five : {"SBOChar_raven", "SBOChar_scarlet", "BS_Raven_Hair"}) {
        f.five = five;
        sb.calls.clear();
        const Args b = args(f.me, 0, m);
        dress(f, s, b, sb);
        const bool sbo = std::string(five).rfind("SBOChar_", 0) == 0;
        assert(sb.calls.size() == 1 && (sb.calls[0].v[2] == m) == sbo);
      }
    }
    f.five.clear();
    f.lines.clear(); // The two meshes' no-cut lines.
    // The coop slot played picks its row: slot 0 holds lily_dayoff, whose group is lily_offduty.
    f.slot = 0;
    f.store.row[0] = int8_t(row_of("lily_dayoff", 11));
    sb.calls.clear();
    dress(f, s, a, sb);
    assert(f.text(sb.calls[0].v[2], t, sizeof t) &&
           std::string(t) == "/Game/Art/Character/SBO/LilyCuts/lily_offduty/CH_P_EVE_20.CH_P_EVE_20");
    // A logic task in flight: SB's name, one line once.
    f.is_busy = true;
    sb.calls.clear();
    dress(f, s, a, sb);
    dress(f, s, a, sb);
    assert(sb.calls.size() == 2 && sb.calls[0].v[2] == suit && sb.calls[1].v[2] == suit && f.lines.size() == 1);
  }
  // A suit with no skin material (characters/cuts_table.h's kSharedCuts): its one cut in the folder all, for any row.
  {
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    State s;
    s.on = true;
    const char *const cuts[] = {"CH_P_EVE_20", "CH_P_EVE_10"}, *const one[] = {"CH_P_EVE_10"};
    s.cuts = cuts;
    s.cut_count = 2;
    s.shared = one;
    s.shared_count = 1;
    Sb sb(f);
    char t[kMaxText];
    dress(f, s, args(f.me, 0, f.name("/Game/Art/Character/PC/CH_P_EVE_10/CH_P_EVE_10.CH_P_EVE_10")), sb);
    dress(f, s, args(f.me, 0, f.name("/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20")), sb);
    assert(sb.calls.size() == 2);
    assert(f.text(sb.calls[0].v[2], t, sizeof t) &&
           std::string(t) == "/Game/Art/Character/SBO/LilyCuts/all/CH_P_EVE_10.CH_P_EVE_10");
    assert(f.text(sb.calls[1].v[2], t, sizeof t) &&
           std::string(t) == "/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_20.CH_P_EVE_20");
    // The generated table: each shared suit is one of the cut suits.
    for (size_t k = 0; k < kSharedCutCount; ++k)
      assert(has_cut(kCutSuits, kCutSuitCount, kSharedCuts[k], std::strlen(kSharedCuts[k])));
  }
  // A suit with no cut: the row's own body, one line per mesh per run.
  {
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    State s;
    s.on = true;
    s.cuts = kTable;
    s.cut_count = 3;
    Sb sb(f);
    const uint64_t suit = f.name("SkeletalMesh'/Game/Art/Character/PC/CH_P_EVE_37/CH_P_EVE_37.CH_P_EVE_37'");
    dress(f, s, args(f.me, 0, suit), sb);
    dress(f, s, args(f.me, 0, suit), sb);
    assert(sb.calls.size() == 2 && sb.calls[0].v[2] == f.name(body(stargazer).c_str()));
    assert(f.lines.size() == 1 && f.lines[0].find("CH_P_EVE_37") != std::string::npos &&
           f.lines[0].find("lily_stargazer") != std::string::npos);
  }
  // A faulting decision still runs SB's call with R8 unchanged, then the swap stays off.
  {
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    f.fault = true;
    State s;
    s.on = true;
    s.cuts = kTable;
    s.cut_count = 3;
    Sb sb(f);
    const uint64_t suit = f.name("/Game/Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49.CH_P_EVE_49");
    const Args a = args(f.me, 0, suit);
    assert(dress(f, s, a, sb) == 0xabcd01 && s.faulted);
    f.fault = false;
    dress(f, s, a, sb);
    assert(sb.calls.size() == 2 && sb.calls[0].v[2] == suit && sb.calls[1].v[2] == suit);
  }
  // A cut that does not load: the row's own body, latched for the run; then SB's name when that fails too.
  {
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    State s;
    s.on = true;
    s.cuts = kTable;
    s.cut_count = 3;
    Sb sb(f);
    const uint64_t suit = f.name("/Game/Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49.CH_P_EVE_49");
    const uint64_t cut = f.name("/Game/Art/Character/SBO/LilyCuts/lily_stargazer/CH_P_EVE_49.CH_P_EVE_49");
    const uint64_t own = f.name(body(stargazer).c_str());
    sb.fails = {cut};
    assert(dress(f, s, args(f.me, 0, suit), sb) == 0xabcd01);
    assert(sb.calls.size() == 2 && sb.calls[0].v[2] == cut && sb.calls[1].v[2] == own);
    assert(s.latched_count == 1 && f.lines.size() == 1);
    sb.calls.clear();
    dress(f, s, args(f.me, 0, suit), sb); // Latched: the own body at once.
    assert(sb.calls.size() == 1 && sb.calls[0].v[2] == own);
    // A new pawn whose own body fails too: SB's name last.
    sb.fails = {cut, own};
    f.me = 0x3000;
    sb.calls.clear();
    dress(f, s, args(f.me, 0, suit), sb);
    assert(sb.calls.size() == 2 && sb.calls[1].v[2] == suit);
  }
  // Every call exits early (another reason than the load): each pick tried, SB's name last, nothing latched.
  {
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    State s;
    s.on = true;
    s.cuts = kTable;
    s.cut_count = 3;
    Sb sb(f);
    sb.refuse = true;
    const uint64_t suit = f.name("/Game/Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49.CH_P_EVE_49");
    assert(dress(f, s, args(f.me, 0, suit), sb) == 0xabcd00);
    assert(sb.calls.size() == 3 && sb.calls[2].v[2] == suit && s.latched_count == 0 && f.lines.empty());
  }
  // An AL 0 exit with the mesh changed counts as dressed: no second call, nothing latched.
  {
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    State s;
    s.on = true;
    s.cuts = kTable;
    s.cut_count = 3;
    std::vector<uint64_t> names;
    auto changed = [&](const Args &a) -> uint64_t {
      names.push_back(a.v[2]);
      f.meshes[a.v[0]] = 0x77;
      return 0;
    };
    const uint64_t suit = f.name("/Game/Art/Character/PC/CH_P_EVE_49/CH_P_EVE_49.CH_P_EVE_49");
    dress(f, s, args(f.me, 0, suit), changed);
    assert(names.size() == 1 && s.latched_count == 0);
  }
  // The in-game diagnosis (her first test showed no swap and no line): with explain on, each reason a slot 0 dress is
  // left to SB is said once in a row, and a dress the swap takes resets it; probe_limit logs the first calls' values.
  {
    const auto npos = std::string::npos;
    Fake f;
    f.store.row[2] = int8_t(stargazer);
    State s;
    s.on = true;
    s.cuts = kTable;
    s.cut_count = 3;
    s.explain = true;
    s.probe_limit = 1;
    Sb sb(f);
    const uint64_t suit = f.name("/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20");
    dress(f, s, args(0x2000, 0, suit), sb);
    assert(f.lines.size() == 2);
    assert(f.lines[0].find("call 1: slot 0, character 0x2000, ours 0x1000, coop 1, coop slot 2, mesh ") != npos);
    assert(f.lines[1].find("left to SB: character 0x2000 is not ours (0x1000)") != npos);
    dress(f, s, args(0x2000, 0, suit), sb);
    assert(f.lines.size() == 2);
    f.is_coop = false;
    dress(f, s, args(f.me, 0, suit), sb);
    assert(f.lines.size() == 3 && f.lines[2].find("left to SB: not the coop save") != npos);
    f.is_coop = true;
    dress(f, s, args(f.me, 0, suit), sb);
    f.is_coop = false;
    dress(f, s, args(f.me, 0, suit), sb);
    assert(f.lines.size() == 4 && f.lines[3].find("not the coop save") != npos);
    f.is_coop = true;
    f.store.row[2] = -1;
    dress(f, s, args(f.me, 0, suit), sb);
    assert(f.lines.size() == 5 && f.lines[4].find("no Lily row for coop slot 2") != npos);
  }
  std::puts("cut_test ok");
  return 0;
}
