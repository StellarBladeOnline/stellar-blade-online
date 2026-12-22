// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The cut swap (plan C, world fit e): when SB dresses our EVE's body slot with one of its suits while a Lily row is
// chosen for the coop slot being played, SB loads the Lily cut of that suit instead, or Lily's own body when the suit
// has no cut. SB then does all the rest of its dress on that mesh (materials, MIDs, leader pose, physics, events).
// characters/cut_game.inc makes the detour and the game calls; this file holds the decisions, free of Windows, which
// tests/native/characters/cut_test.cpp checks on the build machine.
//
// SetMeshInfo FUN_1420c0ba0(character, uint slot, FName mesh by value, ...), 17 parameters, 13 on the stack (D: 17 in
// its signature; A: the body reads [RBP+0x160] to [RBP+0x1c0], the caller's RSP+0x28 to RSP+0x88). Every body dress
// goes through it: the row apply FUN_1420c33a0, the appearance path FUN_14b9565b0 and two RPC bodies. Its first 12
// bytes (M and A): MOV [RSP+0x20],R9; MOV [RSP+0x18],R8; PUSH RBP; PUSH RBX, back to 0x1420c0bac (PUSH RSI). RAX is
// first written at 0x1420c0bc5 (MOV RAX,[0x146d2b740]). No jump lands inside the 12 bytes (A scan of the function).
// It returns AL 0 at every early exit (0x1420c241d XOR AL,AL: +0x22e8 set, slot above 15, the mesh did not load at
// 0x1420c0d00, slot at or above the record count at 0x1420c0d0d, no record at 0x1420c0d21) and when no body component
// could be made (0x1420c11e5 XOR BL,BL); its full path returns BL 1 (0x1420c23dc MOV BL,0x1, 0x1420c2418 MOVZX
// EAX,BL). A failed call writes nothing before it returns (the mesh load is the first step), so a second call is the
// only dress. The slot records: character +0x1fa8 (D param_1[0x3f5]; A 0x1420c0d1a), their count +0x1fb0 (D
// param_1[0x3f6]; A 0x1420c0d06), 0x2f0 bytes a slot (A 0x1420c0d13); the slot's component at record +0x28 (A
// 0x1420c11b5, written back at 0x1420c1257); its SkeletalMesh at component +0x568 (A 0x1420c1b49; FPropertyParams
// 0x14665d7e0). Read in Ghidra on build 26123051 on 2026-12-19.
//
// The player test: SB finds the character it dresses by the FSBActor's FGuid (+0x4a4, 16 bytes) in the registry's
// character map, FUN_14201d4e0(map, &guid) (the appearance path: D line 101, A 0x14b9567ff LEA RDX,[R14+0x4a4] then
// CALL 0x14201d4e0; the row apply: A 0x141a7270b LEA R14,[R13+0x4a4] before FUN_14227ac90). The registry is the
// global 0x1470373c8 (its getter FUN_141a98bc0 allocates on null), the map at +0x48 (A 0x14b9567d0; D line 98). Our
// FSBActor: FindActor FUN_141aae0d0(world +0xc8, client +0x58) (A 0x141fe2ce3 to 0x141fe2cf7; D of FUN_141b1ada0, the
// presentation equip job, on the same world), the world the global 0x1470373d0 (its getter FUN_141a98b50). So the
// test holds for a character dressed before possession too. The coop slot played: client +0x54, which SB's load
// FUN_141cd8230 stores before it parses the save (D line 65 then line 193; A 0x141cd82ed MOV [RSI+0x54],EDI), so it
// names the slot at SB's first dress of a load. The client is the global 0x1470373f8.
//
// Slot 5 of our FSBActor (review F2): SB's equip job SBPresentation::FSBActorEquip::Execute FUN_141b26d80 hands the
// FSBActor of FindActor FUN_141aae0d0(world +0xc8, the job's actor ID) to FUN_141a88130 (A 0x141b26db7 then RCX=R14
// at 0x141b26e88; D). That function files the item in the FSBActor's equipped map at +0x3e8 under its equip type
// (D; A 0x141a88156 LEA RSI,[RCX+0x3e8]): elements of 0x160 bytes, the key at +0, the next index at +0x158, the item
// instance copied at +8 (A 0x141a881d4; D FUN_141a87c50(element + 8, item)), whose FName at +0x20 keys SB's row find
// FUN_141a9b870 (A 0x141a884cc LEA R8,[R14+0x20]; D: an FName against None), so the alias at element +0x28. SB's find
// FUN_141a9aa60(map, &index, key) walks the same map (D and A: +8 against +0x34, buckets +0x38 or +0x40, mask +0x48).
// Only then does it dress: FUN_141a71fc0 (0x141a8853a), the row apply FUN_141a72340 (0x141a72212), FUN_14227ac90
// (0x141a7276e), FUN_1420c33a0 (0x14227af0d; D line 74), SetMeshInfo (0x1420c3800). So at an equip's dress slot 5
// already holds the new item. Read in Ghidra on build 26123051 on 2026-12-19.
//
// The mesh text: R8's text from the name pool (game/pilot.h's fname). SB's EquipmentTable holds a suit's path in two
// forms, "SkeletalMesh'/Game/Art/Character/PC/CH_P_EVE_20/CH_P_EVE_20.CH_P_EVE_20'" (166 suit paths) and the bare
// path (25) [zen dump 2026-12-18], DLC suits under /Game/DLC_<n>/. Text compares ignore case, as FNames do.
#pragma once

#include "characters/cuts_table.h"
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstring>

namespace sbo::charcut {

constexpr uint64_t kSetMeshInfo = 0x1420c0ba0; // FUN_1420c0ba0: SB's SetMeshInfo, every body dress.
constexpr uint64_t kResume = 0x1420c0bac;      // Its PUSH RSI: the first instruction after the 12 bytes.
constexpr uint8_t kPrologue[12] = {0x4c, 0x89, 0x4c, 0x24, 0x20, 0x4c, 0x89, 0x44, 0x24, 0x18, 0x55, 0x53};
constexpr size_t kParams = 17; // SetMeshInfo's parameters: 4 in registers, 13 on the stack.
constexpr size_t kRecords = 0x1fa8, kRecordCount = 0x1fb0, kRecordBytes = 0x2f0, kComponent = 0x28, kMesh = 0x568;
constexpr uint64_t kClient = 0x1470373f8;   // The client singleton (FUN_141a987d0's global).
constexpr uint64_t kWorld = 0x1470373d0;    // The world (FUN_141a98b50's global): its actor manager at +0xc8.
constexpr uint64_t kRegistry = 0x1470373c8; // SB's registry (FUN_141a98bc0's global): its character map at +0x48.
constexpr uint64_t kLogic = 0x1470373e0;    // The logic singleton: +0x5c0 the logic task in flight, 0 for none.
constexpr uint64_t kFindActor = 0x141aae0d0;     // FUN_141aae0d0(manager, int32 id): the FSBActor of an actor ID.
constexpr uint64_t kFindCharacter = 0x14201d4e0; // FUN_14201d4e0(map, FGuid *): the character, 0 when none.
constexpr uint64_t kSlotFind = 0x141a9aa60;      // FUN_141a9aa60(map, int *index, key): the equipped map's find.
constexpr size_t kEntered = 0x54, kPlayerId = 0x58, kActorManager = 0xc8, kCharacterMap = 0x48, kFsbGuid = 0x4a4,
                 kLogicTask = 0x5c0;
constexpr size_t kEquipped = 0x3e8, kSlotElement = 0x160, kSlotAlias = 0x28; // The FSBActor's equipped map (above).
constexpr int32_t kNanoSuit = 5;                                             // Equip slot 5, the body suit.
constexpr int kSlots = 5;          // Coop slots 00 to 04 (game/slot.h's kSlots).
constexpr size_t kMaxText = 512;   // An FName's text at most (a mesh path), with its NUL.
constexpr size_t kMaxLatched = 64; // Cuts latched off a run; more are tried again at each dress.
constexpr size_t kMaxSaid = 128;   // Meshes whose no-cut line was said this run; more are said again.

// Lily's seven roster rows (characters/roster.lua, of='lily'): her body there, and her skin group
// (characters/skins.lua's Skins.rows), which names the folder of her cuts. cut_test.cpp compares them with both files.
struct Row {
  const char *id, *group, *body;
};
constexpr Row kRows[] = {
    {"lily", "lily", "/Game/Art/Character/SBO/Lily/SBO_Lily_Artemis_Body.SBO_Lily_Artemis_Body"},
    {"lily_stargazer", "lily_stargazer",
     "/Game/Art/Character/SBO/Lily/SBO_Lily_Stargazer_Body.SBO_Lily_Stargazer_Body"},
    {"lily_rainy", "lily_rainy", "/Game/Art/Character/SBO/Lily/SBO_Lily_Rainy_Body.SBO_Lily_Rainy_Body"},
    {"lily_shower", "lily_rainy", "/Game/Art/Character/SBO/Lily/SBO_Lily_Shower_Body.SBO_Lily_Shower_Body"},
    {"lily_offduty", "lily_offduty", "/Game/Art/Character/SBO/Lily/SBO_Lily_OffDuty_Body.SBO_Lily_OffDuty_Body"},
    {"lily_dayoff", "lily_offduty", "/Game/Art/Character/SBO/Lily/SBO_Lily_DayOff_Body.SBO_Lily_DayOff_Body"},
    {"lily_yorha", "lily_yorha", "/Game/Art/Character/SBO/Lily/SBO_Lily_YoRHa_Body.SBO_Lily_YoRHa_Body"},
};
constexpr int kRowCount = int(sizeof kRows / sizeof kRows[0]);
// The folder of a group's cuts: <kCutRoot><group>/<suit asset>.<suit asset> (the cut keeps the suit's object name).
// A suit with no skin material has one cut for every group, in <kCutRoot>all/ (characters/cuts_table.h's kSharedCuts).
constexpr const char *kCutRoot = "/Game/Art/Character/SBO/LilyCuts/";
constexpr const char *kSharedFolder = "all";

inline bool same(const char *a, const char *b, size_t n) {
  for (size_t k = 0; k < n; ++k) {
    char x = a[k], y = b[k];
    if (x >= 'A' && x <= 'Z')
      x = char(x - 'A' + 'a');
    if (y >= 'A' && y <= 'Z')
      y = char(y - 'A' + 'a');
    if (x != y)
      return false;
  }
  return true;
}
// The row index of a roster id, -1 for none.
inline int row_of(const char *id, size_t n) {
  for (int r = 0; r < kRowCount; ++r)
    if (std::strlen(kRows[r].id) == n && std::memcmp(kRows[r].id, id, n) == 0)
      return r;
  return -1;
}

// sbo-character-slots.txt, the characters' per-coop-slot store (Lua writes it): one line per coop slot of
// space-separated key=value fields, "slot=<0-4>" and "row=<Lily row id>" read here; '-' or no row= is none. Other
// fields and lines are skipped. The last line of a slot wins. tests/native/characters/sbo-character-slots.txt is the
// shared example the Lua writer's test reads too.
struct Slots {
  int8_t row[kSlots] = {-1, -1, -1, -1, -1};
};
inline Slots parse_slots(const char *text, size_t n) {
  Slots out;
  size_t at = 0;
  while (at < n) {
    size_t end = at;
    while (end < n && text[end] != '\n')
      ++end;
    int slot = -1, row = -1;
    bool has_row = false;
    for (size_t k = at; k < end;) {
      while (k < end && (text[k] == ' ' || text[k] == '\t' || text[k] == '\r'))
        ++k;
      size_t f = k;
      while (f < end && text[f] != ' ' && text[f] != '\t' && text[f] != '\r')
        ++f;
      const char *field = text + k;
      const size_t len = f - k;
      if (len == 6 && std::memcmp(field, "slot=", 5) == 0 && field[5] >= '0' && field[5] < '0' + kSlots)
        slot = field[5] - '0';
      else if (len > 4 && std::memcmp(field, "row=", 4) == 0) {
        has_row = true;
        row = row_of(field + 4, len - 4);
      }
      k = f;
    }
    if (slot >= 0 && has_row)
      out.row[slot] = int8_t(row);
    else if (slot >= 0)
      out.row[slot] = -1;
    at = end + 1;
  }
  return out;
}
// The worker's rows after one read of the store: the parsed rows, or last when the file was not there. link.lua's put
// removes the store before it renames the new one over it: a read in that gap keeps the rows it had. A fresh install
// has no store: its rows stay -1.
inline Slots read_slots(const Slots &last, const char *text, size_t n, bool exists) {
  return exists ? parse_slots(text, n) : last;
}

// The asset name of one of EVE's suits in either text form, or 0: a path holding "/Art/Character/PC/CH_P_EVE_" whose
// object name follows its last '.'. asset points into text.
inline size_t eve_asset(const char *text, size_t n, const char *&asset) {
  static constexpr char kPrefix[] = "SkeletalMesh'", kEve[] = "/Art/Character/PC/CH_P_EVE_";
  const size_t prefix = sizeof kPrefix - 1, eve = sizeof kEve - 1;
  if (n > prefix + 1 && same(text, kPrefix, prefix) && text[n - 1] == '\'') {
    text += prefix;
    n -= prefix + 1;
  }
  if (n < 6 || !same(text, "/Game/", 6))
    return 0;
  bool found = false;
  for (size_t k = 0; k + eve <= n && !found; ++k)
    found = same(text + k, kEve, eve);
  size_t dot = n;
  while (dot > 0 && text[dot - 1] != '.' && text[dot - 1] != '/')
    --dot;
  if (!found || dot == 0 || text[dot - 1] != '.' || dot == n)
    return 0;
  asset = text + dot;
  return n - dot;
}
// Whether the cut table (suit asset names, characters/cut_game.inc's list) holds the asset.
inline bool has_cut(const char *const *table, size_t count, const char *asset, size_t n) {
  for (size_t k = 0; k < count; ++k)
    if (std::strlen(table[k]) == n && same(table[k], asset, n))
      return true;
  return false;
}
// The cut's object path of a suit asset for a row: <kCutRoot><group, or all when shared>/<asset>.<asset>, or 0 when
// cap is too small.
inline size_t cut_path(int row, const char *asset, size_t n, bool shared, char *out, size_t cap) {
  const char *folder = shared ? kSharedFolder : kRows[row].group;
  const size_t root = std::strlen(kCutRoot), group = std::strlen(folder), len = root + group + 2 * n + 2;
  if (len + 1 > cap)
    return 0;
  char *o = out;
  std::memcpy(o, kCutRoot, root);
  o += root;
  std::memcpy(o, folder, group);
  o += group;
  *o++ = '/';
  std::memcpy(o, asset, n);
  o += n;
  *o++ = '.';
  std::memcpy(o, asset, n);
  o += n;
  *o = 0;
  return len;
}
// The pinned build's bytes at SetMeshInfo: the detour goes in only over them.
inline bool pinned(const uint8_t *bytes) { return std::memcmp(bytes, kPrologue, sizeof kPrologue) == 0; }

// SetMeshInfo's 17 parameters as SB passed them, each in its 8-byte slot: v[0] RCX the character, v[1] EDX the slot
// (its high half not SB's), v[2] R8 the mesh FName (comparison index low, number high), v[3] R9, v[4] to v[16] the
// stack. The detour hands all 17 on, with only v[2] changed.
struct Args {
  uint64_t v[kParams];
};

// The swap's run state, the game thread's: on (Lua's wish, through sbo_char_cut_on and sbo_char_cut_off), faulted
// (latched for the run), the cut suits (the table), the cuts latched off (their FNames), the meshes said and the
// dresses it changed this run.
struct State {
  bool on = false, faulted = false, busy_said = false;
  uint32_t swaps = 0;
  const char *const *cuts = nullptr;
  size_t cut_count = 0;
  const char *const *shared = nullptr; // The cut suits whose one cut serves every row (the folder all).
  size_t shared_count = 0;
  uint64_t latched[kMaxLatched] = {};
  size_t latched_count = 0;
  uint64_t said[kMaxSaid] = {};
  size_t said_count = 0;
  // The in-game diagnosis (her first test showed no swap and no line): explain says why a slot 0 dress is left to SB
  // when the reason changes; probe_limit logs the first calls' raw values. Both off in the tests by default.
  bool explain = false;
  int skip_said = 0;
  uint32_t probes = 0, probe_limit = 0;
};
inline bool holds(const uint64_t *set, size_t n, uint64_t v) {
  for (size_t k = 0; k < n; ++k)
    if (set[k] == v)
      return true;
  return false;
}

// What one dress tries, in order, before SB's own mesh: the cut, then the row's own body. count 0: SB's own only.
struct Pick {
  uint64_t name[2] = {};
  int count = 0;
  bool cut = false; // name[0] is the cut.
  int row = -1;
};

// The Game (cut_game.inc on the game thread, a fake in the test):
//   bool coop()                    the coop save is the game's (game/slot.h's Saves::coop, the worker's last read);
//   int entered()                  client +0x54;
//   int row(int slot)              the store's Lily row for that coop slot, -1 for none;
//   bool busy()                    a logic task in flight (logic +0x5c0), or no logic singleton to tell;
//   uint64_t player()              our character (FindActor, then the character map), 0 when none;
//   size_t slot5(char *out, size_t cap)  the alias in our FSBActor's slot 5 after player(), 0 for none or unread;
//   size_t text(uint64_t name, char *out, size_t cap)  the FName's text from the name pool, 0 when unread;
//   uint64_t name(const char *text) the FName of a text (FNAME_Add, SB's split of a trailing number), 0 for none;
//   uint64_t mesh(uint64_t character)  slot 0's SkeletalMesh (record +0x28, then +0x568), 0 for none;
//   bool guard(F &&f)              runs f, false when it faulted;
//   void say(const char *line)     one line for the log.
// The decision, inside the Game's guard: the player's slot 0 with an EVE suit while the coop slot played has a Lily
// row and slot 5 holds no SBOChar_ item. A suit without a cut, or whose cut is latched off, gets the row's own body (her answer for a suit with no cut).
template <class Game> Pick choose(Game &g, State &s, uint64_t character, uint64_t mesh) {
  Pick p;
  char why[kMaxText + 96];
  // Says why the dress is left to SB, once per reason in a row; a dress the swap takes resets it.
  auto skip = [&](int code) {
    if (s.explain && s.skip_said != code) {
      s.skip_said = code;
      char line[kMaxText + 160];
      std::snprintf(line, sizeof line, "characters cut: slot 0 dress left to SB: %s", why);
      g.say(line);
    }
    return p;
  };
  if (!g.coop()) {
    std::snprintf(why, sizeof why, "not the coop save");
    return skip(1);
  }
  const int slot = g.entered();
  const int row = slot >= 0 && slot < kSlots ? g.row(slot) : -1;
  if (row < 0 || row >= kRowCount) {
    std::snprintf(why, sizeof why, "no Lily row for coop slot %d", slot);
    return skip(2);
  }
  if (g.busy()) { // The lookups walk maps a logic task may grow: SB's mesh this time.
    if (!s.busy_said)
      g.say("characters cut: a dress ran during a logic task; SB's suit stays on until the next dress");
    s.busy_said = true;
    return p;
  }
  if (const uint64_t ours = g.player(); !character || ours != character) {
    std::snprintf(why, sizeof why, "character 0x%llx is not ours (0x%llx)", static_cast<unsigned long long>(character),
                  static_cast<unsigned long long>(ours));
    return skip(3);
  }
  char text[kMaxText];
  if (g.slot5(text, sizeof text) > 8 && same(text, "SBOChar_", 8)) {
    std::snprintf(why, sizeof why, "slot 5 holds %s, whose body is SB's", text);
    return skip(4); // An SBOChar_ item's body is SB's: raven's and scarlet's are SB's suit meshes too (review F2).
  }

  const size_t n = g.text(mesh, text, sizeof text);
  const char *asset = nullptr;
  const size_t an = n ? eve_asset(text, n, asset) : 0;
  if (!an) {
    std::snprintf(why, sizeof why, "the mesh %.*s is no EVE suit", int(n ? n : 6), n ? text : "unread");
    return skip(5);
  }
  s.skip_said = 0;
  p.row = row;
  if (has_cut(s.cuts, s.cut_count, asset, an)) {
    char path[kMaxText];
    const bool one = has_cut(s.shared, s.shared_count, asset, an);
    const uint64_t cut = cut_path(row, asset, an, one, path, sizeof path) ? g.name(path) : 0;
    if (cut && !holds(s.latched, s.latched_count, cut)) {
      p.name[p.count++] = cut;
      p.cut = true;
    }
  } else if (!holds(s.said, s.said_count, mesh)) {
    if (s.said_count < kMaxSaid)
      s.said[s.said_count++] = mesh;
    char line[kMaxText + 128];
    std::snprintf(line, sizeof line, "characters cut: %.*s has no cut: %s wears her own outfit", int(n), text,
                  kRows[row].id);
    g.say(line);
  }
  if (const uint64_t own = g.name(kRows[row].body))
    p.name[p.count++] = own;
  return p;
}

// One SetMeshInfo call through the swap. sb(const Args &) calls SB's own function (the trampoline) and gives its RAX.
// Not slot 0, off or latched: SB's call as it came. A fault in the decision latches the swap off and still runs SB's
// call with R8 unchanged. Each pick is tried in order; a call dressed when it gave AL nonzero or slot 0's mesh changed.
// A failed load is AL 0 with the mesh unchanged: the next pick is tried, then SB's own mesh. The cut is latched off
// for the run only when a later call dressed, so an exit for another reason (all calls fail) latches nothing.
template <class Game, class Sb> uint64_t dress(Game &g, State &s, const Args &a, Sb &&sb) {
  if (s.on && !s.faulted && s.probes < s.probe_limit) {
    ++s.probes;
    if (!g.guard([&] {
          char t[kMaxText], line[kMaxText + 200];
          const size_t n = g.text(a.v[2], t, sizeof t);
          std::snprintf(line, sizeof line,
                        "characters cut: call %u: slot %u, character 0x%llx, ours 0x%llx, coop %d, coop slot %d, mesh %.*s",
                        s.probes, uint32_t(a.v[1]), static_cast<unsigned long long>(a.v[0]),
                        static_cast<unsigned long long>(g.player()), int(g.coop()), g.entered(), int(n ? n : 6),
                        n ? t : "unread");
          g.say(line);
        })) {
      s.faulted = true;
      g.say("characters cut: fault in the call probe; the swap is off for this run");
      return sb(a);
    }
  }
  if (uint32_t(a.v[1]) != 0 || !s.on || s.faulted)
    return sb(a);
  Pick p;
  if (!g.guard([&] { p = choose(g, s, a.v[0], a.v[2]); })) {
    s.faulted = true;
    g.say("characters cut: fault in the decision; the swap is off for this run");
    return sb(a);
  }
  for (int i = 0; i < p.count; ++i) {
    Args b = a;
    b.v[2] = p.name[i];
    uint64_t before = 0, after = 0;
    if (!g.guard([&] { before = g.mesh(a.v[0]); })) {
      s.faulted = true;
      g.say("characters cut: fault reading the body slot; the swap is off for this run");
      return sb(a);
    }
    const uint64_t ret = sb(b);
    if (!g.guard([&] { after = g.mesh(a.v[0]); })) {
      s.faulted = true;
      g.say("characters cut: fault reading the body slot; the swap is off for this run");
      return ret;
    }
    if (uint8_t(ret) == 0 && after == before)
      continue; // Not dressed: the next pick.
    ++s.swaps;
    if (i > 0 && p.cut && s.latched_count < kMaxLatched) {
      s.latched[s.latched_count++] = p.name[0];
      char line[160];
      std::snprintf(line, sizeof line, "characters cut: a cut for %s did not load; off for this run, her own outfit",
                    kRows[p.row].id);
      g.say(line);
    }
    return ret;
  }
  return sb(a);
}

} // namespace sbo::charcut
