// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The living enemies of a Survival Protocol run for SP's strains (legacy/main.lua's rlStrainRead): each one's
// character address, GUID, charId and whether its HP is at or below half, and whether EVE carries the Rushers' frost
// (strain_rows.h's 9104001). Its EventSpawnId and SpawnIndex are the same on both PCs of a Coop session: SP's arrivals
// order a wave's bodies by them. Read only. SP needs the GUID for SB's effect call and Lua reads neither it nor HP.
//
// The walk is online.modes.sp's copy of fight/tiers/tiers_game.inc's census over SB's logic actor map (game/types.h's
// offsets, read again in Ghidra on build 26123051: the map at logic +0x170 as FindActor 0x141ad7cf0 searches it, an
// actor's FSBActor +0x60 and pending death +0x414 as ApplyStat 0x141ba9960 reads them, its charId +0x618 as
// 0x141ba7f60 writes it, EventSpawnId +0x61c and SpawnIndex +0x620 as the same function writes them at 0x141ba8738
// and 0x141ba874b, HP and MaxHP at FSBActor +0x118 + 4 * stat as SetStat 0x141a68770 stores them, the actor type
// +0x368 as 0x141bd0810 reads it, the effect list +0x170 as 0x141ba7560 walks it). It runs on the game thread. The
// caller asks pilot::logic_busy first: with no logic task in flight nothing else changes the map in that frame.
#pragma once

#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>
#include <vector>

#include "game/types.h" // The logic actor map, logic actors and FSBActors.

namespace sbo::spfoes {

constexpr int32_t kFrostRow = 9104001; // strain_rows.h's SBOStrain_Frost.
constexpr size_t kMaxFoes = 64;        // Of the line; more are left out.
constexpr uint64_t kReadMs = 250, kStaleMs = 1500; // A look's age past which the line says idle.
constexpr int kHp = 1, kMaxHp = 2;     // ESBActorStatType

struct Foe {
  uint32_t guid = 0, chr = 0;
  bool low = false;     // HP at or below half of MaxHP
  uint32_t spawn = 0;   // EventSpawnId
  uint8_t index = 0;    // SpawnIndex
  uint64_t address = 0; // Its ASBCharacter, what Lua's GetAddress() gives. The caller finds it.
};
struct Look {
  std::vector<Foe> foes;
  bool frost = false;
};

// Whether the effect list of the logic actor la holds the row.
template <class Read> bool carries(Read &&read, uint64_t la, int32_t row) {
  uint64_t list = 0;
  int32_t n = 0;
  if (!read(la + fight::kEffects, &list, sizeof list) || !read(la + fight::kEffectCount, &n, sizeof n) || n <= 0 ||
      n > fight::kMaxEffects || !game::plausible(list))
    return false;
  for (int32_t i = 0; i < n; ++i) {
    uint64_t effect = 0;
    int32_t id = 0;
    if (read(list + 8 * uint64_t(i), &effect, sizeof effect) && game::plausible(effect) &&
        read(effect + fight::kEffectId, &id, sizeof id) && id == row)
      return true;
  }
  return false;
}
// One slot's logic actor: out's frost when it is EVE, a new foe when it is a living Monster or BossMonster.
template <class Read> void actor(Read &&read, uint64_t base, uint64_t la, uint32_t guid, uint32_t eve, Look &out) {
  uint64_t vtable = 0, fsb = 0;
  uint32_t own = 0;
  if (!game::plausible(la) || !read(la, &vtable, sizeof vtable) ||
      vtable != base + (fight::kActorVtable - game::kImageBase) || !read(la + fight::kGuid, &own, sizeof own) ||
      own != guid)
    return;
  if (guid == eve) {
    out.frost = carries(read, la, kFrostRow);
    return;
  }
  uint8_t type = 0, pending = 0;
  int32_t life = 0;
  float hp = 0, max = 0;
  Foe f;
  f.guid = guid;
  if (out.foes.size() >= kMaxFoes || !read(la + fight::kFsb, &fsb, sizeof fsb) || !game::plausible(fsb) ||
      !read(fsb + fight::kActorType, &type, sizeof type) || (type != fight::kTypeMonster && type != fight::kTypeBoss) ||
      !read(la + fight::kPendingDeath, &pending, sizeof pending) || pending ||
      !read(fsb + fight::kLife, &life, sizeof life) || (life >= 3 && life <= 5) || // Dead, Despawn, Destroy
      !read(fsb + fight::kStatBase + 4 * kHp, &hp, sizeof hp) ||
      !read(fsb + fight::kStatBase + 4 * kMaxHp, &max, sizeof max) || !(hp > 0) || !(max > 0) ||
      !read(la + fight::kCharId, &f.chr, sizeof f.chr) || !read(la + fight::kSpawnId, &f.spawn, sizeof f.spawn) ||
      !read(la + fight::kSpawnIndex, &f.index, sizeof f.index))
    return;
  f.low = hp * 2 <= max;
  out.foes.push_back(f);
}
// The whole map. False when it fails a check: the look is then empty.
template <class Read> bool walk(Read &&read, uint64_t base, uint64_t logic, uint32_t eve, Look &out) {
  using namespace fight;
  out = Look();
  uint64_t data = 0, heap = 0;
  int32_t num = 0, bits = 0;
  if (!read(logic + kMapData, &data, sizeof data) || !read(logic + kMapBitsHeap, &heap, sizeof heap) ||
      !read(logic + kMapNum, &num, sizeof num) || !read(logic + kMapNumBits, &bits, sizeof bits))
    return false;
  const int32_t slots = std::min(num, bits);
  if (num < 0 || bits < 0 || num > fight::kMaxSlots || bits > fight::kMaxSlots || (slots && !game::plausible(data)) ||
      (heap ? !game::plausible(heap) : bits > kInlineBits))
    return false;
  const uint64_t words = heap ? heap : logic + kMapBits;
  uint32_t word = 0;
  for (int32_t i = 0; i < slots; ++i) {
    if (i % 32 == 0 && !read(words + 4 * uint64_t(i / 32), &word, sizeof word))
      return false;
    if (!(word >> (i % 32) & 1))
      continue;
    uint32_t guid = 0;
    uint64_t la = 0;
    const uint64_t element = data + uint64_t(i) * kElement;
    if (read(element, &guid, sizeof guid) && read(element + 8, &la, sizeof la))
      actor(read, base, la, guid, eve, out);
  }
  return true;
}

// sbo-status.txt's line: the state, EVE's frost, then "address.guid.charId.low.spawnId.spawnIndex" for each foe, the
// address in hex.
// idle: no look of the last kStaleMs (SP's host does not ask, the map loads or the rest of SP's native part is off).
enum class State : uint8_t { in, idle, off, fault };
inline std::string status_line(State s, const Look &look) {
  if (s != State::in)
    return s == State::off ? "spfoes=off" : s == State::fault ? "spfoes=fault" : "spfoes=idle";
  std::string line = look.frost ? "spfoes=in frost=1" : "spfoes=in frost=0";
  char one[80];
  for (const Foe &f : look.foes) {
    std::snprintf(one, sizeof one, " %llx.%u.%u.%d.%u.%u", static_cast<unsigned long long>(f.address), f.guid, f.chr,
                  f.low ? 1 : 0, f.spawn, unsigned(f.index));
    line += one;
  }
  return line;
}

} // namespace sbo::spfoes
