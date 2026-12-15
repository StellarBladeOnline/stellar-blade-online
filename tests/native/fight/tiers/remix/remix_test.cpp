// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// World tiers' enemy remixes on the build machine: the eligibility of a spawn row read from fake memory, the choice
// (the same body for one seed and spawn key, none on Dawn, the rate of each tier, the slot bodies per area and rank
// with their cap and their ramp by tier, rank, strength and another family kept), the boss hold-back, the patched block and the patch state. Neutral numbers.
#include "fight/tiers/remix/remix.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <set>
#include <vector>

using namespace sbo::fight::tiers::remix;

namespace {

constexpr uint32_t kNone = 7; // a stand-in for SB's None index

// A row block that passes every rule.
std::vector<uint8_t> good_row() {
  std::vector<uint8_t> b(kRowRead, 0);
  b[kSpawnType] = kEnterZone;
  b[kSpawnToActive] = 1;
  std::memcpy(b.data() + kTag, &kNone, 4);
  std::memcpy(b.data() + kAiGroup, &kNone, 4);
  return b;
}
void put(std::vector<uint8_t> &b, size_t at, int32_t v) { std::memcpy(b.data() + at, &v, 4); }

constexpr uint32_t kHedgeBoarB = 45044101; // WLA_M_HedgeBoarB_01, Wasteland Normal2

void test_row() {
  assert(row_ok(good_row().data(), kNone));
  assert(!row_ok(nullptr, kNone));
  const size_t counts[] = {0x78, 0x88, 0x98, 0x140, kOnSpawning, kEffectCount}; // scripted, events, effects
  for (const size_t at : counts) {
    auto b = good_row();
    put(b, at, 1);
    assert(!row_ok(b.data(), kNone));
  }
  auto show = good_row();
  put(show, kShowCount, 1); // an FString of the terminator alone is empty
  assert(row_ok(show.data(), kNone));
  put(show, kShowCount, 2);
  assert(!row_ok(show.data(), kNone));
  for (const uint8_t type : {uint8_t(1), uint8_t(2)}) { // ZoneEvent, QuestEvent
    auto b = good_row();
    b[kSpawnType] = type;
    assert(!row_ok(b.data(), kNone));
  }
  auto parked = good_row();
  parked[kSpawnToActive] = 0;
  assert(!row_ok(parked.data(), kNone));
  for (const size_t at : {kTag, kAiGroup}) {
    auto b = good_row();
    put(b, at, 8); // another name
    assert(!row_ok(b.data(), kNone));
    b = good_row();
    put(b, at + 4, 1); // None with a number is a name
    assert(!row_ok(b.data(), kNone));
  }
}

// How many of n spawn keys of one character become a remix.
uint32_t swaps(uint32_t seed, uint8_t tier, uint32_t character, uint32_t n) {
  uint32_t got = 0;
  for (uint32_t id = 1; id <= n; ++id)
    got += choose(seed, tier, character, 1000000 + id, id % 3) >= 0;
  return got;
}

void test_choice() {
  // Dawn, no tier and a tier above 6 never remix.
  for (const uint8_t tier : {uint8_t(0), uint8_t(1), uint8_t(7)})
    assert(swaps(5, tier, kHedgeBoarB, 4000) == 0);
  // A character off the list, a spawn of id 0 and a denied row never remix.
  for (uint32_t id = 1; id < 2000; ++id) {
    assert(choose(id, 6, 15003001, 1000 + id, 0) < 0); // DED_M_ClriketA_01 (class B)
    assert(choose(id, 6, kHedgeBoarB, 0, 0) < 0);
    for (const uint32_t d : kDenied)
      assert(choose(id, 6, 15040201, d, 0) < 0);
  }
  // The same seed and key give the same body; the rate of each tier is its chance for every seed. Wasteland's
  // HedgeBoarB (Normal2, 12750 HP) always has a stronger first slot.
  for (uint32_t seed = 1; seed <= 400; ++seed) {
    for (uint8_t tier = kFromTier; tier <= 6; ++tier) {
      const uint32_t n = 4000, got = swaps(seed, tier, kHedgeBoarB, n);
      const double want = kChance[tier] / 1000.0, rate = double(got) / n;
      assert(rate > want - 0.03 && rate < want + 0.03);
    }
    assert(choose(seed, 4, kHedgeBoarB, 1234, 1) == choose(seed, 4, kHedgeBoarB, 1234, 1));
  }
  // A higher tier never takes a remix away from a spawn: the roll is one draw against a rising chance.
  for (uint32_t id = 1; id < 3000; ++id)
    for (uint8_t tier = kFromTier; tier < 6; ++tier)
      assert(choose(9, tier, 45035001, id, 0) < 0 || choose(9, uint8_t(tier + 1), 45035001, id, 0) >= 0);
  // The remix draw is not the tier roll: the same seed and key give another draw.
  uint32_t same = 0;
  for (uint32_t id = 1; id <= 1000; ++id) {
    sbo::fight::tiers::Rng a = sbo::fight::tiers::spawn_rng(3, id, 0),
                           b = sbo::fight::tiers::spawn_rng(3 ^ kRollSalt, id, 0);
    same += a.below(1000) == b.below(1000);
  }
  assert(same < 20);
}

// The guests one spawn of o may get at tier: the slots of its rank and, from the elite tiers on, of the next rank.
std::set<int> allowed(uint32_t seed, uint8_t tier, const Body &o) {
  std::set<int> out;
  for (const uint8_t r : {o.rank, uint8_t(o.rank + 1)}) {
    if (r != o.rank && kElite[tier] == 0)
      continue;
    const Slots s = slots(seed, o.area, r, tier);
    out.insert(s.g, s.g + s.n);
  }
  return out;
}

void test_guests() {
  // A remix is a slot body of the same rank (or the next rank for an elite) from a later area, the same for the same
  // key. Every remix is stronger than its original and of a blueprint family the original's area does not have.
  for (uint32_t seed = 1; seed < 300; ++seed)
    for (const Body &o : kOriginals) {
      const std::set<int> ok = allowed(seed, 6, o);
      for (const int g : ok)
        assert(kGuests[size_t(g)].body.area > o.area);
      for (uint32_t id = 1; id < 40; ++id) {
        const int c = choose(seed, 6, o.id, 5000 + id, 0);
        if (c < 0)
          continue;
        const Body &b = kGuests[size_t(c)].body;
        assert(ok.count(c) && c == choose(seed, 6, o.id, 5000 + id, 0));
        assert(b.rank == o.rank || b.rank == o.rank + 1);
        assert(b.hp > o.hp && std::strcmp(b.model, o.model) != 0);
        assert(!(local_families(o.area) >> family_of(b.model) & 1));
      }
    }
  // Over many seeds each area and rank sees more than one body and more than one first slot, so the seed changes the
  // remix.
  std::set<int> seen, first;
  for (uint32_t seed = 1; seed < 200; ++seed) {
    const Slots s = slots(seed, 0, 2, 6);
    seen.insert(s.g, s.g + s.n);
    first.insert(s.g[0]);
  }
  assert(seen.size() > 3 && first.size() > 1);
  // No later area: none.
  assert(slots(1, 6, 2, 6).n == 0 && slots(1, 7, 1, 6).n == 0);
  // Every list entry is sound: ranks 1 to 3, an object path for the async load, no character twice.
  std::set<uint32_t> ids;
  for (const Body &o : kOriginals)
    assert(o.rank >= 1 && o.rank <= 3 && ids.insert(o.id).second);
  for (const Guest &g : kGuests) {
    const std::string p = g.path;
    const size_t dot = p.rfind('.'), slash = p.rfind('/');
    assert(p.rfind("/Game/", 0) == 0 && dot > slash && p.substr(slash + 1, dot - slash - 1) + "_C" == p.substr(dot + 1));
    // The family is the CH_M_NA_<nn> of the guest's class path.
    const size_t na = p.find("CH_M_NA_");
    assert(na != std::string::npos && family_of(g.body.model) == std::stoi(p.substr(na + 8, 2)));
  }
  for (const Body &o : kOriginals)
    assert(family_of(o.model) != 0);
}

// 15 December, Zone_WLA_10 at Abyss (seed 486492558): every remix was SE_M_LumpWhite_01 for WLA_M_LumpB_01, the same
// family (CH_M_NA_30), so the player saw nothing. A guest's family is never one of its area's own.
void test_distinct() {
  constexpr uint32_t kSeed = 486492558, kLumpB = 45030201;
  uint32_t made = 0;
  for (uint32_t id = 1; id <= 4000; ++id) {
    const int g = choose(kSeed, 4, kLumpB, 1410020000 + id, uint8_t(id % 3));
    if (g < 0)
      continue;
    ++made;
    assert(std::strcmp(kGuests[size_t(g)].body.name, "SE_M_LumpWhite_01") != 0);
    assert(family_of(kGuests[size_t(g)].body.model) != 30);
  }
  assert(made > 0);
  assert(local_families(2) >> 30 & 1 && local_families(2) >> 44 & 1 && !(local_families(2) >> 45 & 1));
}

// The tier ramps everything: the share, the guest types, the body cap and the elite share.
void test_ramp() {
  assert(kChance[kFromTier] >= 250 && kChance[1] == 0 && kChance[0] == 0);
  for (uint8_t t = kFromTier; t < 6; ++t)
    assert(kChance[t + 1] > kChance[t] && kTypes[t + 1] >= kTypes[t] && kBodyCap[t + 1] > kBodyCap[t] &&
           kElite[t + 1] >= kElite[t]);
  assert(kTypes[kFromTier] >= 2 && kElite[6] > kElite[kFromTier]);
  // Wasteland Normal2 (LumpB, HedgeBoarA): at least 2 kinds at Dusk, 3 at Abyss, never fewer at a higher tier.
  for (const uint32_t seed : {486492558u, 1u, 77u, 9001u}) {
    size_t last = 0;
    for (uint8_t t = kFromTier; t <= 6; ++t) {
      std::set<int> kinds;
      for (uint32_t id = 1; id <= 4000; ++id)
        for (const uint32_t chr : {45030201u, 45044001u}) {
          const int g = choose(seed, t, chr, 1410020000 + id, uint8_t(id % 3));
          if (g >= 0)
            kinds.insert(g);
        }
      assert(kinds.size() >= last && kinds.size() >= (t >= 4 ? 3u : 2u));
      last = kinds.size();
    }
  }
}

// Every seed and tier from Dusk: HedgeBoarB (the strongest Wasteland Normal2) gets remixes.
void test_hedgeboarb_fits() {
  for (uint32_t seed = 1; seed <= 2000; ++seed)
    for (uint8_t t = kFromTier; t <= 6; ++t)
      assert(swaps(seed, t, kHedgeBoarB, 200) > 0);
}

// The bodies of one area stay under the tier's cap, and a higher tier only adds slots.
void test_cap() {
  for (uint32_t seed = 1; seed <= 300; ++seed)
    for (uint8_t area = 0; area < 8; ++area)
      for (uint8_t t = 0; t <= 6; ++t) {
        uint32_t all = 0;
        for (uint8_t r = 1; r <= 3; ++r) {
          const Slots s = slots(seed, area, r, t);
          assert(s.n <= kTypes[t]);
          for (uint32_t i = 0; i < s.n; ++i)
            all |= 1u << s.g[i];
          if (t < 6) { // prefix
            const Slots up = slots(seed, area, r, uint8_t(t + 1));
            assert(up.n >= s.n);
            for (uint32_t i = 0; i < s.n; ++i)
              assert(up.g[i] == s.g[i]);
          }
        }
        assert(bits(all) <= kBodyCap[t]);
        for (uint8_t r = 1; r <= 3; ++r)
          assert((area_wants(seed, t, area, r) & ~all) == 0);
      }
  assert(slots(5, 2, 2, 1).n == 0 && area_wants(5, 1, 2, 2) == 0);
  for (const Body &o : kOriginals)
    assert(o.area < kAreas);
  // The warm's cap: room under it; at it, first let go of a body the map does not want, else wait.
  assert(room(0, 0, 4) == kMayAsk && room(0xf, 0xff, 4) == kMayAsk);              // 4 asked, cap 5
  assert(room(0x1f, 0xff, 4) == -1 && room(0x1f, 0xfb, 4) == 2);                   // 5 asked: wait, or let 2 go
  assert(room(0, 1, 1) == -1 && room(0, 1, 9) == -1 && room(0x7f, 0xff, 6) == kMayAsk); // Dawn and a bad tier: none; 7 of 8
  static_assert(kGapMs == 50);
  // At a map load the bodies the last map did not use are let go, and so is a body that failed to load: it is asked
  // again on the new map and holds no place under the cap.
  assert(let_go_of(0x7, 0x3, 0) == 0x4 && let_go_of(0x7, 0x7, 0x2) == 0x2 && let_go_of(0x1, 0x0, 0x2) == 0x1);
}

// From Abyss on a share of the remixes is a guest one rank higher; never two ranks higher.
void test_elite() {
  for (uint8_t t = kFromTier; t <= 6; ++t) {
    uint32_t made = 0, elite = 0;
    for (uint32_t seed = 1; seed <= 20; ++seed)
      for (uint32_t id = 1; id <= 2000; ++id) {
        const int g = choose(seed, t, kHedgeBoarB, 1000000 + id, uint8_t(id % 3));
        if (g < 0)
          continue;
        ++made;
        const uint8_t r = kGuests[size_t(g)].body.rank;
        assert(r == 2 || r == 3);
        elite += r == 3;
      }
    const double share = double(elite) / made, want = kElite[t] / 1000.0;
    assert(share > want - 0.03 && share < want + 0.03);
    if (t < 4)
      assert(elite == 0);
  }
  // A Normal3 original has no rank above: its remixes stay Normal3.
  for (uint32_t id = 1; id <= 2000; ++id) {
    const int g = choose(3, 6, 45037101, 1000000 + id, 0); // WLA_M_HunchbackB_01
    assert(g < 0 || kGuests[size_t(g)].body.rank == 3);
  }
}

void test_boss() {
  const float at[3] = {0, 0, 0};
  Boss far{true, {6000, 0, 0}}, near{true, {0, 4999, 0}}, lost{false, {}};
  assert(!near_boss(at, nullptr, 0));
  assert(!near_boss(at, &far, 1) && near_boss(at, &near, 1));
  // A boss whose point SB has not registered holds nothing back, its own zone's too: Raven's two points in
  // Zone_WLA_10 were never registered at the Hidden Path camp, which held every remix of that zone (15 December).
  assert(!near_boss(at, &lost, 1));
  const Boss two[2] = {far, near};
  assert(near_boss(at, two, 2));
}

void test_patch() {
  static_assert(kBlock == 0x141c11e60 && kCallAt == 6 && kPad == 0x141c11821);
  uint8_t b[16];
  block_of(b, false);
  assert(std::memcmp(b, kOldBlock, 16) == 0 && b[kCallAt] == 0xe8);
  block_of(b, true);
  const uint8_t call[5] = {0xe8, 0xb6, 0xf9, 0xff, 0xff}; // call 0x141c11821 from 0x141c11e66
  assert(std::memcmp(b + kCallAt, call, 5) == 0);
  assert(std::memcmp(b, kOldBlock, kCallAt + 1) == 0 && std::memcmp(b + 11, kOldBlock + 11, 5) == 0);
  int32_t rel = 0;
  std::memcpy(&rel, b + kCallAt + 1, 4);
  assert(kCall + kCallSize + int64_t(rel) == kPad && kPad + kFarJump <= kPad + kPadFree);
  uint8_t jmp[kFarJump], pad[kFarJump];
  jump(jmp, 0x1122334455667788ull);
  assert(jmp[0] == 0x48 && jmp[1] == 0xb8 && jmp[2] == 0x88 && jmp[9] == 0x11 && jmp[10] == 0xff && jmp[11] == 0xe0);
  std::memset(pad, 0xcc, sizeof pad);
  assert(pad_ready(pad, jmp));
  std::memcpy(pad, jmp, sizeof pad);
  assert(pad_ready(pad, jmp));
  pad[3] ^= 1; // another mod's jump
  assert(!pad_ready(pad, jmp));
  assert(patch(true, false, false, false, false) == Patch::write);
  assert(patch(true, false, false, false, true) == Patch::keep);
  assert(patch(false, false, false, false, true) == Patch::restore);
  assert(patch(true, true, false, false, true) == Patch::restore);  // sbo off
  assert(patch(true, false, true, false, true) == Patch::restore);  // a fault
  assert(patch(true, false, false, true, false) == Patch::keep);    // refused for the run
  using sbo::fight::tiers::Hold;
  assert(!held(Hold::none, false, false, false) && !held(Hold::load, false, false, false) &&
         !held(Hold::zone, false, false, false));
  assert(held(Hold::net, false, false, false) && held(Hold::theater, false, false, false) &&
         held(Hold::photo, false, false, false));
  assert(held(Hold::zone, true, false, false) && held(Hold::zone, false, true, false)); // cutscene or photo, other zone
  assert(held(Hold::load, true, false, false));                                         // a cutscene during a load
  // A camp rest's chair theater does not hold: its zone reset respawns the camp (15 December, Zone_WLA_10 at Abyss).
  assert(!held(Hold::theater, true, false, true) && !held(Hold::zone, true, false, true));
  assert(held(Hold::net, false, false, true) && held(Hold::photo, false, true, true) &&
         held(Hold::theater, true, true, true)); // net mode and photo mode still hold during a camp rest
  CampRest rest;
  rest.step(1, 0, true); // the camp arrival (type 0) clears its flag in the same call: never a rest
  assert(!rest.on);
  rest.step(1, 1, true); // InteractWithResetZone under Interaction_Camp_Chair
  assert(rest.on);
  rest.step(0, 1, true); // the process ended (state 0xe), Interaction_Camp_Chair_End still plays the respawn
  assert(rest.on);
  rest.step(0, 1, false); // the theater is gone
  assert(!rest.on);
  rest.step(1, 2, false); // OnlyResetZone
  assert(rest.on);
  rest.step(0, 1, false);
  rest.step(0, 1, true); // a later theater without a camp request is a cutscene
  assert(!rest.on);
  assert(status_words("on", 3, 12, 2, 3, 4) == " rx=on rt=3 rs=12 rc=2 rr=3/4");
  const uint32_t gates[kGateCount] = {160, 9, 2, 1, 5, 7};
  assert(gate_words(gates) == " rg=160/9/2/1/5/7");
  assert(bits(0) == 0 && bits(1) == 1 && bits(0x80000001u) == 2 && bits(0xffffffffu) == 32);
}

// 15 December, Zone_WLA_10 at tier 4: the hook counted 36 spawns of 162 because the patch went in only with the tiers
// group, about 5.5 s after the save loaded. The patch now goes in before the group and records the spawns that pass the
// seed-independent gates. The first fix of the tier after the load draws them and asks for their bodies.
void test_coverage() {
  constexpr uint32_t kHunchbackA = 45037001; // WLA_M_HunchbackA_01, Wasteland Normal2
  // Only the originals on the list, with a spawn id that is not denied, are recorded.
  assert(may_remix(kHunchbackA, 1000) && !may_remix(kHunchbackA, 0) && !may_remix(15003001, 1000));
  for (const uint32_t d : kDenied)
    assert(!may_remix(15040201, d));
  // A spawn key that draws a remix at tier 4: its guest's bit; at tier 1 and from an empty ring: none.
  Seen hit{};
  int g = -1;
  for (uint32_t id = 1; id < 5000 && g < 0; ++id) {
    g = choose(77, 4, kHunchbackA, 1400000 + id, uint8_t(id % 3));
    hit = {kHunchbackA, 1400000 + id, uint8_t(id % 3)};
  }
  assert(g >= 0);
  assert(wants_of(77, 4, &hit, 1) >> g & 1);
  assert(wants_of(77, 1, &hit, 1) == 0 && wants_of(77, 4, nullptr, 0) == 0);
  // A key that draws nothing asks for the same bodies of its area and rank; two keys give no more.
  uint32_t quiet = 1;
  while (choose(77, 4, kHunchbackA, quiet, 0) >= 0)
    ++quiet;
  const Seen two[2] = {hit, {kHunchbackA, quiet, 0}};
  assert(wants_of(77, 4, two + 1, 1) == wants_of(77, 4, &hit, 1) && wants_of(77, 4, two, 2) == wants_of(77, 4, &hit, 1));
  const Seen same[2] = {hit, hit};
  assert(wants_of(77, 4, same, 2) == area_wants(77, 4, 2, 2));
  // The first fix asks for every slot body of the recorded areas and ranks, also when no recorded spawn rolled
  // (15 December: 20 Zone_WLA_10 spawns recorded, 1 body asked).
  Seen wla[20];
  uint32_t k = 0;
  for (uint32_t id = 1; k < 20; ++id)
    if (choose(486492558, 4, 45044001, 1410020000 + id, 0) < 0)
      wla[k++] = {45044001, 1410020000 + id, 0};
  const uint32_t w = wants_of(486492558, 4, wla, 20);
  assert(w == area_wants(486492558, 4, 2, 2) && bits(w) >= 3 && bits(w) <= kBodyCap[4]);
  // The patch: in before the tier while the module talks and the switch is on; after the fix only from Dusk on.
  assert(wanted(true, true, false, false, 0));          // a load, the group not yet back
  assert(!wanted(false, true, false, false, 0));        // the module never talked
  assert(!wanted(true, false, false, false, 0));        // the remix switch off
  assert(!wanted(true, true, false, true, 4));          // the group went off in the middle of a map
  assert(wanted(true, true, true, true, 4) && !wanted(true, true, true, true, 1));
  // The hook's word: live with seed and tier, or recording alone.
  assert(word_of(true, false, 5, 4) == (5ull | 4ull << 32 | 1ull << kLiveBit));
  assert(word_of(false, true, 5, 4) == 1ull << kRecordBit && word_of(false, false, 5, 4) == 0);
  // The logic actors in the map: the set bits of the first slots.
  const uint32_t words[2] = {0xffffffffu, 0x5u};
  assert(present(words, 0) == 0 && present(words, 32) == 32 && present(words, 34) == 33 && present(words, 64) == 34);
}

} // namespace

int main() {
  test_row();
  test_choice();
  test_guests();
  test_distinct();
  test_ramp();
  test_hedgeboarb_fits();
  test_cap();
  test_elite();
  test_boss();
  test_patch();
  test_coverage();
  std::puts("remix_test ok");
  return 0;
}
