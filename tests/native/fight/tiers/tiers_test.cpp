// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// World tiers' decisions on the build machine: the spawn row read from fake memory, the roll's odds over a fixed seed,
// who rolls and who is skipped, the boss swap, one raise per GUID, the line checks and reset, the kill watch and the
// kill ring. Neutral numbers.
#include "fight/tiers/tiers.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <limits>
#include <map>

using namespace sbo::fight::tiers;

namespace {

constexpr uint32_t kEve = 77;

// A fake spawn row block: the zone FName at +0x34, optionally one count set.
std::vector<uint8_t> row_block(uint64_t zone, size_t count_at = 0, int32_t count = 0) {
  std::vector<uint8_t> b(kRowRead, 0);
  std::memcpy(b.data() + 0x34, &zone, sizeof zone);
  if (count_at)
    std::memcpy(b.data() + count_at, &count, sizeof count);
  return b;
}

Actor monster(uint32_t guid, uint64_t zone = 1) {
  Actor a;
  a.guid = guid, a.life = 1, a.active = true, a.type = kTypeMonster, a.spawn_id = 1000 + guid, a.spawn_index = 2;
  a.row = row_of(row_block(zone).data());
  return a;
}

Actor boss(uint32_t guid, uint64_t zone) {
  Actor a = monster(guid, zone);
  a.type = kTypeBoss;
  return a;
}

Line line(float hp, float atk, std::array<int32_t, 3> e = {}) {
  Line l;
  l.hp = hp, l.atk = atk, l.effects = e;
  return l;
}

Tiers armed() {
  Tiers t;
  t.set(1, line(0.5f, 0.25f, {11, 0, 12}));
  t.set(2, line(1, 0.5f));
  t.set(3, line(2, 1));
  t.set(7, line(1, 1, {13, 0, 0})); // boss tier 1
  return t;
}

Stats hp100(uint32_t) {
  Stats s;
  s.max_hp_value = 100;
  return s;
}
Stats hp_of(float v) {
  Stats s;
  s.max_hp_value = v;
  return s;
}
const float kNoPlace[3] = {};

// The map as watch() sees it.
struct Map {
  std::map<uint32_t, Seen> at;
  Seen operator()(uint32_t guid) const {
    const auto i = at.find(guid);
    return i == at.end() ? Seen{} : i->second;
  }
};

bool ends_with(const std::string &s, const std::string &end) {
  return s.size() >= end.size() && s.compare(s.size() - end.size(), end.size(), end) == 0;
}

} // namespace

int main() {
  { // row_read: a missing row, the zone, each count alone marks the row scripted; a count of 0 or below does not.
    assert(!row_of(nullptr).found);
    const auto plain = row_block(0x1122334455667788ull);
    const Row r = row_of(plain.data());
    assert(r.found && !r.scripted && r.zone == 0x1122334455667788ull);
    for (const size_t at : {size_t(0x78), size_t(0x88), size_t(0x98), size_t(0x140)}) {
      assert(row_of(row_block(1, at, 1).data()).scripted);
      assert(!row_of(row_block(1, at, 0).data()).scripted);
      assert(!row_of(row_block(1, at, -1).data()).scripted);
    }
  }
  { // roll_odds: about 25 % hit, then about 40/25/15/10/6/4 over tiers 1-6, over a fixed seed.
    Rng rng;
    int n[7] = {};
    for (int i = 0; i < 400000; ++i)
      ++n[roll(rng)];
    const int hits = 400000 - n[0];
    assert(hits > 96000 && hits < 104000);
    const int want[7] = {0, 400, 250, 150, 100, 60, 40}; // per mille of the hits
    for (int t = 1; t <= 6; ++t)
      assert(n[t] * 1000 > hits * (want[t] - want[t] / 10) && n[t] * 1000 < hits * (want[t] + want[t] / 10));
  }
  { // same_roll: one seed gives a spawn the same tier on every game, whatever each game rolled before: a game that
    // rolled the spawn under another seed first (a host who played solo, a guest who joins late), and a respawn on one
    // game only. Another seed rolls otherwise; over many spawns the odds hold.
    Tiers a, b;
    a.seed(7);
    std::vector<Actor> before; // a's history under another seed, with no line yet: every actor seen, none kept
    for (uint32_t g = 1; g <= 4000; ++g)
      before.push_back(monster(g));
    assert(a.census(before, true, hp100).empty() && a.seen() == 4000);
    for (int n = 1; n <= 6; ++n)
      a.set(n, line(1, 1)), b.set(n, line(1, 1));
    a.seed(42), b.seed(42);
    int hits = 0;
    for (uint32_t g = 1; g <= 4000; ++g) {
      Actor x = monster(g); // the same spawn key on both games under other GUIDs
      Actor y = monster(g + 100000);
      y.spawn_id = x.spawn_id;
      if (g % 2) { // a respawn on a's game only: rolled, died and left the kept list, back alive
        Actor dead = x;
        dead.life = 3;
        a.census({x}, true, hp100), a.census({dead}, true, hp100);
        Map m;
        m.at[g] = {true, 3, 0};
        a.watch(kEve, false, kNoPlace, m);
      }
      const auto ra = a.census({x}, true, hp100), rb = b.census({y}, true, hp100);
      assert(ra.size() == rb.size() && (ra.empty() || ra[0].tier == rb[0].tier));
      hits += int(rb.size());
      a.forget_absent({}), b.forget_absent({}); // under kMaxKept
    }
    assert(hits > 900 && hits < 1100);
    Tiers c = armed(), d = armed();
    for (uint8_t t = 4; t <= 6; ++t)
      c.set(t, line(1, 1)), d.set(t, line(1, 1));
    c.seed(43), d.seed(42);
    int differ = 0;
    for (uint32_t g = 1; g <= 400; ++g) {
      differ += int(c.census({monster(g)}, true, hp100).size() != d.census({monster(g)}, true, hp100).size());
      c.forget_absent({}), d.forget_absent({});
    }
    assert(differ > 0);
  }
  { // reseed: a new seed forgets the actors seen and not kept, so they roll again under it; a kept one keeps its tier.
    Tiers t = armed();
    t.seed(1);
    t.force(2);
    assert(t.census({monster(1), monster(2)}, true, hp100).size() == 1 && t.seen() == 2 && t.kept() == 1);
    t.seed(1);
    assert(t.seen() == 2);
    t.seed(2);
    assert(t.seen() == 1 && t.kept() == 1 && t.needs_row(monster(2)) && !t.needs_row(monster(1)));
  }
  { // fallback: a tier with no line comes out at the highest line below it (an older SP sends tiers 1-3 only).
    Tiers t = armed();
    t.force(6);
    auto out = t.census({monster(1)}, true, hp100);
    assert(out.size() == 1 && out[0].tier == 3);
    t.set(5, line(1, 1));
    t.force(6);
    out = t.census({monster(2)}, true, hp100);
    assert(out.size() == 1 && out[0].tier == 5);
  }
  { // multiplies: a tier raise grows each rate by (1 + its rate now), so a player-count raise already made counts.
    Stats s;
    s.max_hp_value = 200, s.max_hp_rate = 0.35f, s.attack_rate = 0.1f;
    const Raise r = raise_of(line(1, 0.5f), s);
    assert(r.stats[0].delta == 1.35f && r.stats[1].delta == 270 && r.stats[2].delta == 0.55f);
  }
  { // near_kill: with nearby on (the pair is linked), a kept actor that dies within 50 m of our EVE pays her though
    // another player landed the last hit; farther, or with EVE's place unread, it leaves with no pay.
    const float eve[3] = {0, 0, 0};
    Tiers t = armed();
    t.nearby(true);
    t.force(1);
    t.census({monster(1)}, true, hp100);
    t.force(1);
    t.census({monster(2)}, true, hp100);
    Map m;
    m.at[1] = {true, 3, 99, true, {4900, 0, 0}};
    m.at[2] = {true, 3, 99, true, {5100, 0, 0}};
    t.watch(kEve, true, eve, m);
    assert(t.kills() == 1 && t.kept() == 0);
    t.force(1);
    t.census({monster(3)}, true, hp100);
    m.at[3] = {true, 3, 99, true, {10, 0, 0}};
    t.watch(kEve, false, eve, m);
    assert(t.kills() == 1);
  }
  { // solo_kill: nearby off (solo), a kept actor that dies 1 m from our EVE with another last player (an ally, another
    // enemy, a fall) leaves with no pay; one with our EVE as the last player pays.
    const float eve[3] = {0, 0, 0};
    Tiers t = armed();
    t.force(1);
    t.census({monster(1)}, true, hp100);
    t.force(1);
    t.census({monster(2)}, true, hp100);
    Map m;
    m.at[1] = {true, 3, 99, true, {100, 0, 0}};
    m.at[2] = {true, 3, kEve, true, {100, 0, 0}};
    t.watch(kEve, true, eve, m);
    assert(t.kills() == 1 && t.kept() == 0);
  }
  { // raise_of: rate, HP by the MaxHP gained, attack rate, effects without id 0; a line of 0 HP and 0 attack none.
    const Raise r = raise_of(line(0.5f, 0.25f, {11, 0, 12}), hp_of(200));
    assert(r.stats.size() == 3);
    assert(r.stats[0].id == kStatMaxHpRate && r.stats[0].delta == 0.5f);
    assert(r.stats[1].id == kStatHp && r.stats[1].delta == 100);
    assert(r.stats[2].id == kStatAttackRate && r.stats[2].delta == 0.25f);
    assert((r.effects == std::vector<int32_t>{11, 12}));
    const Raise a = raise_of(line(0, 0.25f), hp_of(200));
    assert(a.stats.size() == 1 && a.stats[0].id == kStatAttackRate && a.effects.empty());
    assert(raise_of(line(0, 0), hp_of(200)).stats.empty());
  }
  { // once_per_actor_life: after a load only the actors that left the map are forgotten (a kept one with no pay). One
    // still there (a warp, a camp rest, a respawn that kept it) keeps its tier and is never raised twice; another
    // FSBActor under a GUID seen before is a new actor: its row is read again, the old kept entry ends, it rolls.
    Tiers t = armed();
    Actor a = monster(1), b = monster(2);
    a.fsb = 0x1000, b.fsb = 0x2000;
    t.force(1);
    assert(t.census({a}, true, hp100).size() == 1);
    t.force(1);
    assert(t.census({a, b}, true, hp100).size() == 1 && t.kept() == 2 && t.seen() == 2);
    t.forget_absent({a});
    assert(t.seen() == 1 && t.kept() == 1 && t.view().marks[0].guid == 1);
    t.force(1);
    assert(t.census({a}, true, hp100).empty() && !t.needs_row(a));
    Actor c = a;
    c.fsb = 0x3000;
    assert(t.needs_row(c));
    const auto out = t.census({c}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 1 && t.kept() == 1 && t.raised() == 3);
  }
  { // forced: force 2 gives the next eligible Monster tier 2 once; the ones after roll about 5 %.
    Tiers t = armed();
    t.seed(1);
    t.force(2);
    auto out = t.census({monster(1)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 1 && out[0].tier == 2 && !out[0].boss);
    assert(out[0].stats[1].delta == 100);
    assert(t.raised() == 1 && t.kept() == 1 && t.seen() == 1);
    t.force(9); // out of range: none
    int raised = 0;
    for (uint32_t g = 2; g < 2002; ++g)
      raised += int(t.census({monster(g)}, true, hp100).size());
    assert(raised > 50 && raised < 150);
  }
  { // once_per_guid: a raised actor is never raised again while it lives, even forced.
    Tiers t = armed();
    t.force(1);
    assert(t.census({monster(5)}, true, hp100).size() == 1);
    t.force(1);
    assert(t.census({monster(5)}, true, hp100).empty());
    assert(t.raised() == 1 && t.seen() == 1);
  }
  { // skips: players, pending death, EventSpawnId 0, no row, scripted rows, other types. The force waits for the
    // next eligible Monster.
    Tiers t = armed();
    t.force(1);
    std::vector<Actor> v;
    Actor a = monster(1);
    a.controlled = true, v.push_back(a);
    a = monster(2), a.player = true, v.push_back(a);
    a = monster(3), a.pending = true, v.push_back(a);
    a = monster(4), a.spawn_id = 0, v.push_back(a);
    a = monster(5), a.row = Row{}, v.push_back(a);
    a = monster(6), a.row = row_of(row_block(1, 0x140, 2).data()), v.push_back(a);
    a = monster(7), a.type = 2, v.push_back(a);
    assert(t.census(v, true, hp100).empty());
    assert(t.seen() == 7 && t.raised() == 0);
    const auto out = t.census({monster(8)}, true, hp100);
    assert(out.size() == 1 && out[0].tier == 1);
  }
  { // boss_alive: a live boss's zone keeps its adds from rolling; a Monster in another zone still rolls.
    Tiers t;
    t.set(1, line(1, 1));
    t.force(1);
    assert(t.census({boss(1, 9), monster(2, 9)}, true, hp100).empty()); // no boss line: no swap
    t.force(1);
    const auto out = t.census({boss(1, 9), monster(3, 9), monster(4, 8)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 4);
    Actor dead = boss(5, 7); // a dead boss holds no zone
    dead.life = 3;
    t.force(1);
    assert(t.census({dead, monster(6, 7)}, true, hp100).size() == 1);
  }
  { // parked: an inactive boss (FSBActor +0x26a8 0) is not raised and holds no zone. Its zone's Monsters roll. Once
    // SB activates it, it rolls at the next census: it was never taken as seen.
    Tiers t = armed();
    Actor parked = boss(1, 9);
    parked.active = false;
    t.force(1);
    auto out = t.census({parked, monster(2, 9)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 2 && !out[0].boss);
    assert(t.seen() == 1 && t.raised() == 1);
    Actor add = monster(3, 9); // an inactive Monster waits too
    add.active = false;
    t.force(1);
    assert(t.census({parked, add}, true, hp100).empty() && t.seen() == 1);
    out = t.census({boss(1, 9)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 1 && out[0].boss);
    assert(t.census({add}, true, hp100).empty()); // the active boss holds zone 9 again
  }
  { // boss_swap: the highest boss line set, with its MaxHP raise (HP by the MaxHP gained) and its attack raise; force
    // boss on a Monster. SP's boss tiers 4 to 6: +100/125/150 % HP and +40/50/60 % attack.
    Tiers t = armed();
    auto out = t.census({boss(1, 9)}, true, hp100);
    assert(out.size() == 1 && out[0].boss && out[0].tier == 1);
    assert(out[0].stats.size() == 3 && out[0].stats[0].id == kStatMaxHpRate && out[0].stats[0].delta == 1 &&
           out[0].stats[1].id == kStatHp && out[0].stats[1].delta == 100 && out[0].stats[2].id == kStatAttackRate);
    assert((out[0].effects == std::vector<int32_t>{13}));
    t.set(9, line(3, 3)); // boss tier 3
    out = t.census({boss(2, 9)}, true, hp100);
    assert(out.size() == 1 && out[0].tier == 3 && out[0].stats.size() == 3 && out[0].stats[1].delta == 300);
    const float hp[3] = {1.0f, 1.25f, 1.5f}, atk[3] = {0.4f, 0.5f, 0.6f};
    for (int k = 0; k < 3; ++k) {
      Tiers b;
      b.set(10 + k, line(hp[k], atk[k])); // boss tier 4 + k
      const auto r = b.census({boss(20, 9)}, true, hp100);
      assert(r.size() == 1 && r[0].boss && r[0].tier == 4 + k && r[0].stats.size() == 3);
      assert(r[0].stats[0].delta == hp[k] && r[0].stats[1].delta == 100 * hp[k] && r[0].stats[2].delta == atk[k]);
    }
    t.force(kForceBoss);
    out = t.census({monster(3)}, true, hp100);
    assert(out.size() == 1 && out[0].boss && out[0].tier == 3);
  }
  { // held: rolling false takes nobody as seen; they roll when rolling comes back. Not-yet-made actors wait too.
    Tiers t = armed();
    t.force(1);
    assert(t.census({monster(1)}, false, hp100).empty() && t.seen() == 0);
    Actor unborn = monster(2);
    unborn.life = 0;
    assert(t.census({unborn}, true, hp100).empty() && t.seen() == 0);
    assert(t.census({monster(1)}, true, hp100).size() == 1);
  }
  { // pooled: a seen GUID that died and comes back alive rolls again, even when its death was seen while held.
    Tiers t = armed();
    assert(t.census({boss(1, 9)}, true, hp100).size() == 1);
    Actor d = boss(1, 9);
    d.life = 3;
    assert(t.census({d}, false, hp100).empty());
    Map m;
    m.at[1] = {true, 3, 0};
    t.watch(kEve, false, kNoPlace, m);
    assert(t.kept() == 0 && t.kills() == 0);
    assert(t.census({boss(1, 9)}, true, hp100).size() == 1);
    assert(t.seen() == 1 && t.raised() == 2);
  }
  { // pooled_dead_first: a GUID whose first census finds it dead rolls when it comes back alive.
    Tiers t = armed();
    Actor d = monster(1);
    d.life = 3;
    assert(t.census({d}, true, hp100).empty() && t.seen() == 1);
    t.force(1);
    assert(t.census({monster(1)}, true, hp100).size() == 1);
  }
  { // kept_once: a kept actor seen dead, then alive again before watch() runs, is not raised a second time.
    Tiers t = armed();
    t.force(1);
    assert(t.census({monster(1)}, true, hp100).size() == 1);
    Actor d = monster(1);
    d.life = 3;
    assert(t.census({d}, true, hp100).empty());
    t.force(1);
    assert(t.census({monster(1)}, true, hp100).empty());
    assert(t.kept() == 1 && t.raised() == 1);
  }
  { // reset_lines: dropped lines no longer count; a boss gets the highest boss line set after the reset.
    Tiers t = armed();
    t.set(9, line(3, 3)); // boss tier 3
    t.reset_lines();
    t.set(7, line(1, 1));
    const auto out = t.census({boss(1, 9)}, true, hp100);
    assert(out.size() == 1 && out[0].boss && out[0].tier == 1);
    t.reset_lines();
    assert(t.census({boss(2, 9)}, true, hp100).empty());
  }
  { // force_boss_waits: force boss with no boss line raises nothing and stays for the next Monster.
    Tiers t;
    t.set(1, line(1, 1));
    t.force(kForceBoss);
    assert(t.census({monster(1)}, true, hp100).empty());
    t.set(7, line(1, 1));
    const auto out = t.census({monster(2)}, true, hp100);
    assert(out.size() == 1 && out[0].boss && out[0].tier == 1);
  }
  { // watch: our kill counts; a death with no player or another player's, despawn, destroy and a vanished actor do
    // not.
    Tiers t = armed();
    std::vector<Actor> v;
    for (uint32_t g = 1; g <= 6; ++g) {
      t.force(uint8_t(g % 3 + 1));
      v.push_back(monster(g));
      assert(t.census(v, true, hp100).size() == 1);
    }
    t.census({boss(9, 4)}, true, hp100);
    assert(t.kept() == 7);
    Map m;
    m.at[1] = {true, 1, kEve}; // alive: stays
    m.at[2] = {true, 3, kEve}; // our kill
    m.at[3] = {true, 3, 0};    // died, no player: no pay
    m.at[4] = {true, 4, kEve}; // despawn
    m.at[5] = {true, 5, kEve}; // destroy
    m.at[9] = {true, 3, kEve}; // our boss kill
    t.watch(kEve, false, kNoPlace, m);          // 6 is gone from the map
    assert(t.kept() == 1 && t.kills() == 2);
    assert(t.ring_words() == " tk=1.3.0.1002.2;2.1.1.1009.2");
    m.at[1] = {true, 3, 5}; // another player
    t.watch(kEve, false, kNoPlace, m);
    assert(t.kept() == 0 && t.kills() == 2);
    assert(Tiers().ring_words() == " tk=-");
  }
  { // no_eve: with our EVE's GUID unread (0), a death with no player is no kill.
    Tiers t = armed();
    t.force(1);
    t.census({monster(1)}, true, hp100);
    Map m;
    m.at[1] = {true, 3, 0};
    t.watch(0, false, kNoPlace, m);
    assert(t.kept() == 0 && t.kills() == 0);
  }
  { // ring: only the newest 16 events, oldest first.
    Tiers t = armed();
    for (uint32_t g = 1; g <= 20; ++g) {
      t.force(1);
      t.census({monster(g)}, true, hp100);
      Map m;
      m.at[g] = {true, 3, kEve};
      t.watch(kEve, false, kNoPlace, m);
    }
    assert(t.kills() == 20);
    const std::string w = t.ring_words();
    assert(w.rfind(" tk=5.1.0.1005.2;", 0) == 0 && ends_with(w, ";20.1.0.1020.2"));
  }
  { // full: 128 kept actors refuse a new raise and count it; a map change (none of them in the first whole walk after
    // it) clears seen and kept.
    Tiers t = armed();
    for (uint32_t g = 1; g <= kMaxKept + 2; ++g) {
      t.force(1);
      t.census({monster(g)}, true, hp100);
    }
    assert(t.kept() == kMaxKept && t.full() == 2 && t.raised() == kMaxKept);
    t.forget_absent({});
    assert(t.kept() == 0 && t.seen() == 0);
  }
  { // group: seed starts a group with no line, a set adds one by Tiers::set()'s rule, a new start drops them.
    Group g;
    assert(g.add(1, line(1, 1)) && g.add(12, line(2, 1)) && !g.add(13, line(1, 1)) && !g.add(2, line(11, 1)));
    assert(g.lines[0].set && g.lines[11].set && g.lines[11].hp == 2 && !g.lines[1].set);
    g.start(9, true);
    assert(g.seed == 9 && g.nearby && !g.lines[0].set && !g.lines[11].set);
    g.start(9, false);
    assert(!g.nearby);
  }
  { // set: n outside 1-12 is refused.
    Tiers t;
    assert(!t.set(0, line(1, 1)) && !t.set(13, line(1, 1)) && t.set(12, line(1, 1)) && t.set(7, line(1, 1)));
    // rates outside 0-10, NaN or infinity and negative effect ids are refused; 0 and 10 pass.
    assert(t.set(1, line(0, 10)) && t.set(1, line(10, 0)));
    assert(!t.set(1, line(10.5f, 1)) && !t.set(1, line(1, -0.5f)));
    assert(!t.set(1, line(std::numeric_limits<float>::infinity(), 1)) && !t.set(1, line(1, std::numeric_limits<float>::quiet_NaN())));
    assert(!t.set(1, line(1, 1, {11, -1, 0})));
  }
  { // needs_row: a new actor and a boss each census; one seen alive no more; one seen dead again (pooled).
    Tiers t = armed();
    assert(t.needs_row(monster(1)) && t.needs_row(boss(2, 9)));
    t.census({monster(1)}, true, hp100);
    assert(!t.needs_row(monster(1)) && t.needs_row(boss(1, 9)));
    Actor dead = monster(1);
    dead.life = 3;
    t.census({dead}, true, hp100);
    assert(t.needs_row(monster(1)));
  }
  { // The status line: the state, why, the run, the counts and the ring as tiers.lua parses them.
    Tiers t = armed();
    assert(status_line("off", "none", 5, t.view(), {}) ==
           "tiers=off why=none run=5 seen=0 raised=0 kept=0 full=0 tk=- tw=- tc=-");
    t.force(2);
    t.census({monster(1)}, true, hp100);
    Map m;
    m.at[1] = {true, 3, kEve};
    t.watch(kEve, false, kNoPlace, m);
    assert(status_line("held", hold_word(Hold::zone), 9, t.view(), {{2, false, 0xab}}) ==
           "tiers=held why=zone run=9 seen=1 raised=1 kept=0 full=0 tk=1.2.0.1001.2 tw=- tc=2.0.ab");
    assert(std::string(hold_word(Hold::none)) == "none" && std::string(hold_word(Hold::photo)) == "photo");
  }
  { // line_of: millionths to rates, the ids as given; a line of 10 passes set(), above it does not.
    const Line l = line_of({1'500'000, 1}, {7, 0, 9});
    assert(l.hp == 1.5f && l.atk == 1e-6f && l.effects[0] == 7 && l.effects[2] == 9);
    Tiers t;
    assert(t.set(1, line_of({10'000'000, 0}, {})) && !t.set(1, line_of({10'000'001, 0}, {})));
  }
  { // way_to: metres in 3D, metres up and the clock hour from EVE's yaw (12 ahead, 3 right, 6 behind, 9 left).
    const float eve[3] = {0, 0, 0};
    const float ahead[3] = {4000, 0, 0}, right[3] = {0, 3000, 500}, behind[3] = {-1000, 0, -300};
    Way w = way_to(eve, 0, ahead);
    assert(w.metres == 40 && w.up == 0 && w.hour == 12);
    w = way_to(eve, 0, right);
    assert(w.metres == 30 && w.up == 5 && w.hour == 3);
    assert(way_to(eve, 0, behind).hour == 6 && way_to(eve, 90, ahead).hour == 9);
    assert(way_to(eve, -90, ahead).hour == 3 && way_to(eve, 450, ahead).hour == 9);
  }
  { // tw=: watch() keeps the place of a live kept actor; the nearest kSpots, nearest first; none without EVE's place,
    // a dead actor leaves, a non-finite place is left out.
    Tiers t = armed();
    t.force(1);
    t.census({monster(1)}, true, hp100);
    t.force(2);
    t.census({monster(1), monster(2)}, true, hp100);
    Map m;
    m.at[1] = {true, 1, 0, true, {5000, 0, 0}};
    m.at[2] = {true, 1, 0, true, {0, -2000, 0}};
    t.watch(kEve, false, kNoPlace, m);
    View v = t.view();
    assert(v.spots.size() == 2 && way_words(v) == " tw=-");
    v.eve_ok = true;
    assert(way_words(v) == " tw=2.0.20.0.9;1.0.50.0.12");
    m.at[2] = {true, 3, kEve};
    t.watch(kEve, false, kNoPlace, m);
    v = t.view();
    v.eve_ok = true;
    assert(way_words(v) == " tw=1.0.50.0.12");
    v.spots[0].at[0] = std::numeric_limits<float>::quiet_NaN();
    assert(way_words(v) == " tw=-");
    Tiers many = armed();
    std::vector<Actor> six;
    for (uint32_t g = 1; g <= 6; ++g) {
      many.force(1);
      six.push_back(monster(g));
      many.census(six, true, hp100);
    }
    Map far;
    for (uint32_t g = 1; g <= 6; ++g)
      far.at[g] = {true, 1, 0, true, {float(g) * 1000, 0, 0}};
    many.watch(kEve, false, kNoPlace, far);
    v = many.view();
    v.eve_ok = true;
    assert(way_words(v) == " tw=1.0.10.0.12;1.0.20.0.12;1.0.30.0.12;1.0.40.0.12");
  }
  { // marks: every kept actor, placed or not, with its tier and boss; one the watch erases leaves.
    Tiers t = armed();
    t.force(1);
    t.census({monster(1)}, true, hp100);
    t.force(kForceBoss);
    t.census({monster(1), monster(2)}, true, hp100);
    Map m;
    m.at[1] = {true, 1, 0, true, {5000, 0, 0}};
    m.at[2] = {true, 1, 0, false, {}};
    t.watch(kEve, false, kNoPlace, m);
    View v = t.view();
    assert(v.spots.size() == 1 && v.marks.size() == 2);
    assert(v.marks[0].guid == 1 && v.marks[0].tier == 1 && !v.marks[0].boss);
    assert(v.marks[1].guid == 2 && v.marks[1].tier == 1 && v.marks[1].boss);
    m.at[1] = {true, 3, kEve};
    t.watch(kEve, false, kNoPlace, m);
    v = t.view();
    assert(v.marks.size() == 1 && v.marks[0].guid == 2);
  }
  { // tc=: tier, boss and the character's hex address; an address of 0 is left out; none gives "-".
    assert(paint_words({{1, false, 0x1a2b3c}, {2, true, 0}}) == " tc=1.0.1a2b3c");
    assert(paint_words({{1, false, 0x1a2b3c}, {3, true, 0x7ff6aa00}}) == " tc=1.0.1a2b3c;3.1.7ff6aa00");
    assert(paint_words({}) == " tc=-" && paint_words({{2, true, 0}}) == " tc=-");
  }
  std::puts("tiers_test ok");
  return 0;
}
