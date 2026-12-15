// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// World tiers' enemy remixes on the build machine: the eligibility of a spawn row read from fake memory, the choice
// (the same body for one seed and spawn key, none on Dawn, the rate of each tier, one body per area and rank, rank and
// strength kept), the boss hold-back, the patched block and the patch state. Neutral numbers.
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
  // The same seed and key give the same body; the rate of each tier is about its chance once a guest fits. Wasteland's
  // HedgeBoarB (Normal2, 12750 HP) fits a later Normal2 guest for these seeds only when it is stronger.
  uint32_t fits = 0;
  for (uint32_t seed = 1; seed <= 400; ++seed) {
    const int g = guest_of(seed, 2, 2);
    if (g < 0 || kGuests[size_t(g)].body.hp <= 12750)
      continue;
    ++fits;
    for (uint8_t tier = kFromTier; tier <= 6; ++tier) {
      const uint32_t n = 4000, got = swaps(seed, tier, kHedgeBoarB, n);
      const double want = kChance[tier] / 1000.0, rate = double(got) / n;
      assert(rate > want - 0.03 && rate < want + 0.03);
    }
    assert(choose(seed, 4, kHedgeBoarB, 1234, 1) == choose(seed, 4, kHedgeBoarB, 1234, 1));
  }
  assert(fits > 0);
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

void test_guests() {
  // One body per area and rank for one seed, of that rank, from a later area. Every remix is stronger than its
  // original and has another appearance.
  for (uint32_t seed = 1; seed < 300; ++seed)
    for (const Body &o : kOriginals) {
      const int g = guest_of(seed, o.area, o.rank);
      if (g >= 0) {
        assert(kGuests[size_t(g)].body.rank == o.rank && kGuests[size_t(g)].body.area > o.area);
        assert(g == guest_of(seed, o.area, o.rank));
      }
      for (uint32_t id = 1; id < 40; ++id) {
        const int c = choose(seed, 6, o.id, 5000 + id, 0);
        if (c < 0)
          continue;
        assert(c == g);
        assert(kGuests[size_t(c)].body.hp > o.hp && std::strcmp(kGuests[size_t(c)].body.model, o.model) != 0);
      }
    }
  // Over many seeds each area and rank sees more than one body, so the seed changes the remix.
  std::set<int> seen;
  for (uint32_t seed = 1; seed < 200; ++seed)
    seen.insert(guest_of(seed, 0, 2));
  assert(seen.size() > 3);
  // No later area: none.
  assert(guest_of(1, 6, 2) < 0 && guest_of(1, 7, 1) < 0);
  // Every list entry is sound: ranks 1 to 3, an object path for the async load, no character twice.
  std::set<uint32_t> ids;
  for (const Body &o : kOriginals)
    assert(o.rank >= 1 && o.rank <= 3 && ids.insert(o.id).second);
  for (const Guest &g : kGuests) {
    const std::string p = g.path;
    const size_t dot = p.rfind('.'), slash = p.rfind('/');
    assert(p.rfind("/Game/", 0) == 0 && dot > slash && p.substr(slash + 1, dot - slash - 1) + "_C" == p.substr(dot + 1));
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
  assert(wants_of(77, 4, &hit, 1) == 1u << g);
  assert(wants_of(77, 1, &hit, 1) == 0 && wants_of(77, 4, nullptr, 0) == 0);
  // A key that draws nothing adds nothing; two keys of the same guest give one bit.
  uint32_t quiet = 1;
  while (choose(77, 4, kHunchbackA, quiet, 0) >= 0)
    ++quiet;
  const Seen two[2] = {hit, {kHunchbackA, quiet, 0}};
  assert(wants_of(77, 4, two + 1, 1) == 0 && wants_of(77, 4, two, 2) == 1u << g);
  const Seen same[2] = {hit, hit};
  assert(wants_of(77, 4, same, 2) == 1u << g);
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
  test_boss();
  test_patch();
  test_coverage();
  std::puts("remix_test ok");
  return 0;
}
