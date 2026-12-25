// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The enemies behind SP's strains (online/modes/sp/foes.h) over fake memory: Monsters and BossMonsters that live, with
// their GUID, charId and half health; the dead, NPCs, players, free slots and foreign objects left out; EVE's frost
// from her effect list; the cap of 64; the bits on the heap; a broken map or list refused; the status line.
#include "online/modes/sp/foes.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>

using namespace sbo;
using namespace sbo::spfoes;

namespace {
constexpr uint64_t kBase = 0x7ff600000000, kLogic = 0x10000000, kSlots = 0x20000000, kHeap = 0x30000000,
                   kActors = 0x40000000, kStep = 0x10000, kList = 0x70000000;
struct Memory {
  std::map<uint64_t, uint8_t> bytes;
  template <class T> void put(uint64_t at, T value) {
    uint8_t raw[sizeof value];
    std::memcpy(raw, &value, sizeof value);
    for (size_t i = 0; i < sizeof value; ++i)
      bytes[at + i] = raw[i];
  }
  // Unwritten memory reads as 0; below 0x10000 nothing is readable.
  bool operator()(uint64_t at, void *out, size_t n) const {
    if (at < 0x10000)
      return false;
    for (size_t i = 0; i < n; ++i) {
      const auto it = bytes.find(at + i);
      static_cast<uint8_t *>(out)[i] = it == bytes.end() ? 0 : it->second;
    }
    return true;
  }
  void slots(int32_t n) {
    put(kLogic + fight::kMapData, kSlots);
    put(kLogic + fight::kMapNum, n), put(kLogic + fight::kMapNumBits, n);
  }
  void used(int32_t i, uint64_t words = kLogic + fight::kMapBits) {
    uint32_t word = 0;
    (*this)(words + 4 * uint64_t(i / 32), &word, sizeof word);
    put(words + 4 * uint64_t(i / 32), word | 1u << (i % 32));
  }
  // Slot i: an actor of that GUID. Its logic actor; its FSBActor is 0x8000 after it.
  uint64_t actor(int32_t i, uint32_t guid, uint8_t type, float hp, float max, uint32_t chr = 7) {
    const uint64_t la = kActors + uint64_t(i) * kStep, fsb = la + 0x8000;
    put(kSlots + uint64_t(i) * fight::kElement, guid), put(kSlots + uint64_t(i) * fight::kElement + 8, la);
    put(la, kBase + (fight::kActorVtable - game::kImageBase));
    put(la + fight::kGuid, guid), put(la + fight::kFsb, fsb), put(la + fight::kCharId, chr);
    put(fsb + fight::kActorType, type), put(fsb + 0x11c, hp), put(fsb + 0x120, max);
    return la;
  }
};
Look look(const Memory &m, uint32_t eve = 1) {
  Look l;
  assert(walk(m, kBase, kLogic, eve, l));
  return l;
}
} // namespace

int main() {
  Memory m;
  m.slots(12);
  for (int i = 0; i < 12; ++i)
    if (i != 9) // A freed slot keeps its old actor.
      m.used(i);
  const uint64_t eve = m.actor(0, 1, fight::kTypePc, 100, 100);
  const uint64_t first = m.actor(1, 50, fight::kTypeMonster, 51, 100, 985040102);
  m.put(first + fight::kSpawnId, uint32_t(1593020001)), m.put(first + fight::kSpawnIndex, uint8_t(2));
  m.actor(2, 51, fight::kTypeMonster, 50, 100);
  m.actor(3, 52, fight::kTypeBoss, 1, 100);
  m.actor(4, 53, uint8_t(2), 1, 100);
  m.actor(5, 54, fight::kTypeMonster, 0, 100);
  m.put(m.actor(6, 55, fight::kTypeMonster, 60, 100) + fight::kPendingDeath, uint8_t(1));
  m.put(m.actor(7, 56, fight::kTypeMonster, 60, 100) + 0x8000 + fight::kLife, int32_t(3));
  m.put(m.actor(8, 57, fight::kTypeMonster, 60, 100), uint64_t(0x145000000)); // Another object's vtable.
  m.actor(9, 58, fight::kTypeMonster, 60, 100);
  m.put(m.actor(10, 59, fight::kTypeMonster, 60, 100) + fight::kGuid, uint32_t(60)); // Reused under the map.
  m.actor(11, 61, fight::kTypePc, 60, 100); // Another player's.
  Look l = look(m);
  assert(l.foes.size() == 3 && !l.frost);
  assert(l.foes[0].guid == 50 && l.foes[0].chr == 985040102 && !l.foes[0].low);
  assert(l.foes[0].spawn == 1593020001 && l.foes[0].index == 2 && l.foes[1].spawn == 0);
  assert(l.foes[1].guid == 51 && l.foes[1].low && l.foes[2].guid == 52 && l.foes[2].low);
  // EVE's list with the frost second. Another actor's frost is not hers.
  m.put(eve + fight::kEffects, kList), m.put(eve + fight::kEffectCount, int32_t(2));
  m.put(kList, kList + 0x1000), m.put(kList + 8, kList + 0x2000);
  m.put(kList + 0x1000 + fight::kEffectId, int32_t(2002101)), m.put(kList + 0x2000 + fight::kEffectId, kFrostRow);
  assert(look(m).frost && !look(m, 77).frost);
  m.put(eve + fight::kEffectCount, int32_t(1));
  assert(!look(m).frost);
  m.put(eve + fight::kEffectCount, int32_t(fight::kMaxEffects + 1)); // A torn list.
  assert(!look(m).frost);
  // The line.
  l.foes[0].address = 0x1f4a2b3c1f00, l.foes[1].address = 0x20, l.foes.resize(2), l.frost = true;
  assert(status_line(spfoes::State::in, l) == "spfoes=in frost=1 1f4a2b3c1f00.50.985040102.0.1593020001.2 20.51.7.1.0.0");
  assert(status_line(spfoes::State::in, Look()) == "spfoes=in frost=0");
  assert(status_line(spfoes::State::idle, l) == "spfoes=idle" && status_line(spfoes::State::off, l) == "spfoes=off" &&
         status_line(spfoes::State::fault, l) == "spfoes=fault");
  // More than 64, with the allocation bits on the heap.
  Memory many;
  many.slots(200);
  many.put(kLogic + fight::kMapBitsHeap, kHeap);
  for (int i = 0; i < 200; ++i)
    many.used(i, kHeap), many.actor(i, 100 + uint32_t(i), i == 199 ? fight::kTypePc : fight::kTypeMonster, 9, 9);
  many.put(kActors + 199 * kStep + fight::kEffects, kList), many.put(kActors + 199 * kStep + fight::kEffectCount, 1);
  many.put(kList, kList + 0x1000), many.put(kList + 0x1000 + fight::kEffectId, kFrostRow);
  l = look(many, 299);
  assert(l.foes.size() == kMaxFoes && l.frost); // EVE is read past the cap too.
  // Broken maps: nothing is read from them.
  many.put(kLogic + fight::kMapBitsHeap, uint64_t(0));
  assert(!walk(many, kBase, kLogic, 299, l) && l.foes.empty()); // 200 slots do not fit the inline bits.
  m.put(kLogic + fight::kMapData, uint64_t(3));
  assert(!walk(m, kBase, kLogic, 1, l));
  m.slots(-1);
  assert(!walk(m, kBase, kLogic, 1, l) && !walk(m, kBase, 0, 1, l));
  std::puts("foes_test ok");
}
