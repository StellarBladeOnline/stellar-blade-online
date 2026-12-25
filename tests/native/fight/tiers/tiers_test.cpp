// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// World tiers' decisions on the build machine: the spawn row read from fake memory, the roll's odds over a fixed seed,
// who rolls and who is skipped, the boss swap, one raise per GUID, the line checks and reset, a new group moving each
// raise in place, a hurt enemy keeping the HP it lost, two games with other histories ending with the same tiers and
// stats, the kill watch, the kill ring and the deaths for the split. Neutral numbers.
#include "fight/tiers/tiers.h"

#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <limits>
#include <map>

using namespace sbo::fight::tiers;

namespace {

constexpr uint32_t kEve = 77;

// A fake spawn row block, optionally with one count set.
std::vector<uint8_t> row_block(size_t count_at = 0, int32_t count = 0) {
  std::vector<uint8_t> b(kRowRead, 0);
  if (count_at)
    std::memcpy(b.data() + count_at, &count, sizeof count);
  return b;
}

// x: its spawn place on one axis, in cm (logic actor +0x624).
Actor monster(uint32_t guid, float x = 0) {
  Actor a;
  a.guid = guid, a.life = 1, a.active = true, a.type = kTypeMonster, a.spawn_id = 1000 + guid, a.spawn_index = 2;
  a.row = row_of(row_block().data());
  a.spawned = true, a.spawn_at[0] = x;
  return a;
}

Actor boss(uint32_t guid, float x = 1e7f) { // far from every Monster by default
  Actor a = monster(guid, x);
  a.type = kTypeBoss;
  return a;
}

Line line(float hp, float atk, std::array<int32_t, 3> e = {}) {
  Line l;
  l.hp = hp, l.atk = atk, l.effects = e;
  return l;
}

Group armed_group(uint32_t seed = 0) {
  Group g;
  g.start(seed, false);
  g.add(1, line(0.5f, 0.25f, {11, 0, 12}));
  g.add(2, line(1, 0.5f));
  g.add(3, line(2, 1));
  g.add(7, line(1, 1, {13, 0, 0})); // boss tier 1
  return g;
}
// Tiers 1-6 at the same line: every roll above 0 is raised.
Group six(uint32_t seed, float hp = 1, float atk = 1) {
  Group g;
  g.start(seed, false);
  for (int n = 1; n <= 6; ++n)
    g.add(n, line(hp, atk));
  return g;
}

Tiers armed() {
  Tiers t;
  t.run(armed_group());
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

// A game's stats as SB holds them: ApplyStat adds each delta to the stat in float (0x141a64f60's ADDSS). A MaxHP rate
// change makes MaxHP again as (1 + rate) x MaxHPValue and holds HP at most it, cut to a whole number (SetStat
// 0x141a68770). An HP delta adds to HP up to MaxHP. census() hands it its deltas.
struct Game {
  std::map<uint32_t, Stats> at;
  std::map<uint32_t, float> hp;
  Stats base;
  Stats operator()(uint32_t guid) {
    if (!at.count(guid))
      at[guid] = base, hp[guid] = max_hp(guid);
    return at[guid];
  }
  float max_hp(uint32_t guid) { return std::trunc((1 + at[guid].max_hp_rate) * at[guid].max_hp_value); }
  void apply(const std::vector<Raise> &out) {
    for (const Raise &r : out)
      for (const Raise::Stat &x : r.stats) {
        (*this)(r.guid);
        Stats &s = at[r.guid];
        float &h = hp[r.guid];
        if (x.id == kStatMaxHpRate)
          s.max_hp_rate = s.max_hp_rate + x.delta, h = std::trunc(std::fmin(h, max_hp(r.guid)));
        else if (x.id == kStatAttackRate)
          s.attack_rate = s.attack_rate + x.delta;
        else if (x.id == kStatHp)
          h = std::trunc(std::fmin(h + std::trunc(x.delta), max_hp(r.guid)));
      }
  }
  // One census, its deltas made.
  std::vector<Raise> turn(Tiers &t, const std::vector<Actor> &actors) {
    const auto out = t.census(actors, true, [&](uint32_t g) { return (*this)(g); });
    apply(out);
    return out;
  }
};

bool same(const Stats &a, const Stats &b) {
  return a.max_hp_value == b.max_hp_value && a.max_hp_rate == b.max_hp_rate && a.attack_rate == b.attack_rate;
}

bool ends_with(const std::string &s, const std::string &end) {
  return s.size() >= end.size() && s.compare(s.size() - end.size(), end.size(), end) == 0;
}

} // namespace

int main() {
  { // row_read: a missing row, each count alone marks the row scripted; a count of 0 or below does not.
    assert(!row_of(nullptr).found);
    const auto plain = row_block();
    const Row r = row_of(plain.data());
    assert(r.found && !r.scripted);
    for (const size_t at : {size_t(0x78), size_t(0x88), size_t(0x98), size_t(0x140)}) {
      assert(row_of(row_block(at, 1).data()).scripted);
      assert(!row_of(row_block(at, 0).data()).scripted);
      assert(!row_of(row_block(at, -1).data()).scripted);
    }
  }
  { // roll_odds: each difficulty tier's chance and its odds over tiers 1-6, per mille, over a fixed seed. Row 0: none
    // known. The odds of a row are 1000 together.
    const int chance[7] = {250, 100, 150, 200, 250, 300, 400};
    const int want[7][6] = {{400, 250, 150, 100, 60, 40}, {700, 200, 70, 20, 8, 2},       {500, 270, 130, 65, 25, 10},
                            {350, 270, 200, 110, 50, 20}, {230, 240, 230, 170, 90, 40},   {150, 190, 220, 210, 150, 80},
                            {80, 130, 190, 230, 220, 150}};
    constexpr int kRolls = 1000000;
    for (uint8_t base = 0; base <= 6; ++base) {
      Rng rng;
      int n[7] = {}, sum = 0;
      for (int i = 0; i < kRolls; ++i)
        ++n[roll(rng, base)];
      const double hits = kRolls - n[0];
      assert(std::fabs(hits / kRolls - chance[base] / 1000.0) < 0.002);
      for (int t = 1; t <= 6; ++t) {
        sum += want[base][t - 1];
        assert(std::fabs(n[t] / hits - want[base][t - 1] / 1000.0) < 0.004);
        assert(n[t] > 0);
      }
      assert(sum == 1000);
    }
  }
  { // roll_rises: one spawn under one seed never gets a lower tier at a higher difficulty tier.
    for (uint32_t id = 1; id <= 4000; ++id)
      for (uint8_t base = 1; base < 6; ++base) {
        Rng low = spawn_rng(42, id, 2), high = spawn_rng(42, id, 2);
        assert(roll(low, base) <= roll(high, uint8_t(base + 1)));
      }
  }
  { // same_roll: one seed gives a spawn the same tier on every game, whatever each game rolled before: a game that
    // rolled the spawn under another seed first (a host who played solo, a guest who joins late) and a respawn on one
    // game only. Another seed rolls otherwise; over many spawns the odds hold.
    Tiers a, b;
    Group none;
    none.start(7, false);
    a.run(none);
    std::vector<Actor> before; // a's history under another seed, with no line yet: every actor seen, none kept
    for (uint32_t g = 1; g <= 4000; ++g)
      before.push_back(monster(g));
    assert(a.census(before, true, hp100).empty() && a.seen() == 4000);
    a.run(six(42)), b.run(six(42));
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
      a.forget_absent({}), b.forget_absent({}); // each spawn leaves the map
    }
    assert(hits > 900 && hits < 1100);
    Tiers c, d;
    c.run(six(43)), d.run(six(42));
    int differ = 0;
    for (uint32_t g = 1; g <= 400; ++g) {
      differ += int(c.census({monster(g)}, true, hp100).size() != d.census({monster(g)}, true, hp100).size());
      c.forget_absent({}), d.forget_absent({});
    }
    assert(differ > 0);
  }
  { // retier: a new seed rolls every actor again. A kept one's raise moves in place to its new line, or back to the
    // rates before the raise exactly when it rolls none. Each actor ends with the stats of a game that never rolled
    // under the old seed. The same group again, or nearby alone, changes nothing.
    Game f;
    f.base.max_hp_value = 120, f.base.max_hp_rate = 0.35f, f.base.attack_rate = 0.1f;
    Tiers t;
    t.run(six(1, 2, 0.65f));
    std::vector<Actor> v;
    for (uint32_t g = 1; g <= 60; ++g)
      v.push_back(monster(g));
    f.turn(t, v);
    const size_t kept = t.kept();
    assert(kept > 5 && t.seen() == 60);
    for (const Mark &m : t.view().marks)
      assert(f(m.guid).max_hp_rate > 0.35f && f(m.guid).attack_rate > 0.1f);
    t.run(six(1, 2, 0.65f));
    Group near = six(1, 2, 0.65f);
    near.nearby = true;
    t.run(near);
    assert(f.turn(t, v).empty() && t.kept() == kept && t.seen() == 60);
    t.run(six(2, 2, 0.65f));
    assert(t.seen() == 0 && t.needs_row(monster(1)));
    f.turn(t, v);
    Game fresh;
    fresh.base = f.base;
    Tiers u;
    u.run(six(2, 2, 0.65f));
    fresh.turn(u, v);
    assert(t.kept() == u.kept() && t.seen() == 60);
    for (uint32_t g = 1; g <= 60; ++g)
      assert(same(f(g), fresh(g)));
  }
  { // retier_lines: new lines (the host's after her own) move each raise in place to its new line, at the stats a
    // fresh raise gives. `tiers off` only stops the job: the same group taken again after it makes no raise again.
    Game f;
    f.base.max_hp_value = 100;
    Tiers t;
    t.run(six(3));
    std::vector<Actor> v;
    for (uint32_t g = 1; g <= 40; ++g)
      v.push_back(monster(g));
    f.turn(t, v);
    const size_t kept = t.kept();
    t.run(six(3, 0.5f, 0.25f));
    f.turn(t, v);
    assert(t.kept() == kept);
    for (const Mark &m : t.view().marks)
      assert(f(m.guid).max_hp_rate == 0.5f && f(m.guid).attack_rate == 0.25f);
    t.run(six(3, 0.5f, 0.25f));
    assert(f.turn(t, v).empty() && t.kept() == kept);
  }
  { // hurt: a hurt raised enemy keeps the HP it lost. On again after an off (the Night Operation shop, a race or an SP
    // trip sends off for a while) with the same group changes nothing. New lines move MaxHP in place: a higher one adds
    // only its gain to HP, a lower one holds HP at most it. A tier that goes away holds HP at most the plain MaxHP.
    Game f;
    f.base.max_hp_value = 1000;
    Tiers t;
    t.run(six(1, 4, 1));
    std::vector<Actor> v;
    for (uint32_t g = 1; g <= 40; ++g)
      v.push_back(monster(g));
    f.turn(t, v);
    const uint32_t g = t.view().marks.at(0).guid;
    assert(f.max_hp(g) == 5000 && f.hp[g] == 5000);
    f.hp[g] = 2000;
    t.run(six(1, 4, 1));
    assert(f.turn(t, v).empty() && f.max_hp(g) == 5000 && f.hp[g] == 2000);
    t.run(six(1, 5, 1));
    f.turn(t, v);
    assert(f.max_hp(g) == 6000 && f.hp[g] == 3000);
    t.run(six(1, 1.5f, 1));
    f.turn(t, v);
    assert(f.max_hp(g) == 2500 && f.hp[g] == 2500);
    f.hp[g] = 1200;
    t.run(six(1, 3, 1));
    f.turn(t, v);
    assert(f.max_hp(g) == 4000 && f.hp[g] == 2700);
    Group none;
    none.start(1, false);
    t.run(none);
    f.turn(t, v);
    assert(f.max_hp(g) == 1000 && f.hp[g] == 1000 && t.kept() == 0 && same(f(g), f.base));
  }
  { // dying: a kept actor in pending death when a new group comes keeps its raise and its tier. watch() then takes its
    // death and pays it at that tier.
    Game f;
    f.base.max_hp_value = 100;
    Tiers t;
    t.run(six(5));
    t.force(4);
    Actor a = monster(1);
    f.turn(t, {a});
    assert(t.kept() == 1);
    Group none;
    none.start(5, false);
    t.run(none);
    a.pending = true;
    assert(f.turn(t, {a}).empty() && t.kept() == 1 && t.seen() == 0);
    Map m;
    m.at[1] = {true, 3, kEve};
    t.watch(kEve, false, kNoPlace, m);
    assert(t.kills() == 1 && t.kept() == 0 && t.ring_words() == " tk=1.4.0.1001.2");
  }
  { // new_actor: after a new group, another FSBActor under a kept GUID is a new actor. Its kept entry ends with no
    // pay. It rolls from its own plain stats: the old raise moves nothing on it.
    Game f;
    f.base.max_hp_value = 100, f.base.max_hp_rate = 0.35f;
    Tiers t;
    t.run(six(8));
    t.force(6);
    Actor a = monster(1);
    a.fsb = 0x1000;
    f.turn(t, {a});
    assert(t.kept() == 1 && f(1).max_hp_rate > 0.35f);
    f.at.erase(1); // SB made another actor under GUID 1, at its plain stats
    a.fsb = 0x2000;
    Group none;
    none.start(8, false);
    t.run(none);
    assert(f.turn(t, {a}).empty() && t.kept() == 0 && same(f(1), f.base));
  }
  { // two_games: a guest who played solo under her own seed and lines (a force used, kills, a force left) joins the
    // host's group. Her game rolls again and moves every raise of her own in place: each spawn alive on both games
    // ends with the same tier and the same stats as on the host's game, which never had her history.
    Game fa, fb;
    fa.base.max_hp_value = fb.base.max_hp_value = 200;
    fa.base.max_hp_rate = fb.base.max_hp_rate = 0.35f; // fight.scaling's raise made before, on both games
    Tiers a, b;
    a.run(six(99, 3, 1));
    std::vector<Actor> va, vb;
    for (uint32_t g = 1; g <= 80; ++g) {
      va.push_back(monster(g));
      Actor y = monster(g + 100000); // the same spawn key on the host's game under another GUID
      y.spawn_id = va.back().spawn_id;
      vb.push_back(y);
    }
    a.force(6);
    fa.turn(a, va);
    Map m;
    std::map<uint32_t, bool> killed;
    for (const Mark &k : a.view().marks) {
      killed[k.guid] = k.guid % 3 == 0; // her kills leave the kept list
      m.at[k.guid] = {true, killed[k.guid] ? 3 : 1, kEve};
    }
    a.watch(kEve, false, kNoPlace, m);
    for (Actor &x : va)
      if (killed[x.guid])
        x.life = 3; // dead on her game only
    a.force(5);     // a solo force not used yet
    assert(a.kept() > 0 && a.kills() > 0);
    const Group host = armed_group(42);
    a.run(host), a.force(0); // what tiers.lua sends in a Coop session
    b.run(host), b.force(0);
    fa.turn(a, va);
    fb.turn(b, vb);
    std::map<uint32_t, Mark> ta, tb;
    for (const Mark &k : a.view().marks)
      ta[k.guid] = k;
    for (const Mark &k : b.view().marks)
      tb[k.guid - 100000] = k;
    assert(!ta.empty());
    for (uint32_t g = 1; g <= 80; ++g) {
      if (killed[g])
        continue;
      assert(ta.count(g) == tb.count(g));
      assert(!ta.count(g) || (ta[g].tier == tb[g].tier && ta[g].boss == tb[g].boss));
      assert(same(fa(g), fb(g + 100000)));
    }
  }
  { // steps: SB's float adds land a rate exactly on its target (a rate of 3.05 cannot reach 0.35 in one add), never
    // below it on the way, down or up. base_of: the rate before the raise while SB holds the raised value. With a
    // raise made after ours (fight.scaling's), only our factor comes out and the later raise stays. retier: no delta
    // for the same line, a rate that is not a number left as it is.
    const auto add = [](float r, const std::vector<float> &ds, float floor) {
      for (const float d : ds)
        r = r + d, assert(r >= floor);
      return r;
    };
    for (const float before : {0.f, 1e-9f, 0.1f, 0.35f, 1.7f, 3.3f})
      for (const float rate : {0.25f, 0.5f, 0.65f, 1.f, 2.f, 4.f, 10.f}) {
        const float now = before + (1 + before) * rate;
        const Moved m{true, before, now, rate};
        assert(base_of(now, m) == before);
        const auto down = steps(now, before), up = steps(before, now);
        assert(!down.empty() && down.size() <= 4 && add(now, down, before) == before);
        assert(!up.empty() && up.size() <= 4 && add(before, up, now) == now);
        const float later = now + (1 + now) * 0.35f; // scaling's 1.35 after ours
        const float want = (1 + later) / (1 + rate) - 1;
        assert(base_of(later, m) == want && std::fabs(want - ((1 + before) * 1.35f - 1)) < 1e-5f);
        assert(add(later, steps(later, want), want) == want);
      }
    assert(steps(0.2f, 0.2f).empty() && base_of(0.7f, Moved{}) == 0.7f);
    Moved hp{true, 0, 2, 2}, atk{true, 0, 1, 1};
    Stats s;
    s.max_hp_value = 100, s.max_hp_rate = 2, s.attack_rate = std::numeric_limits<float>::quiet_NaN();
    const Line l = line(2, 1);
    assert(retier(&l, s, true, hp, atk).stats.empty() && hp.on && hp.after == 2 && atk.on && atk.after == 1);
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
    const Raise r = raise_of(line(1, 0.5f), s, true);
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
  { // raise_of: rate, HP by the MaxHP gained, attack rate, effects without id 0; hp off leaves the first two out.
    const Raise r = raise_of(line(0.5f, 0.25f, {11, 0, 12}), hp_of(200), true);
    assert(r.stats.size() == 3);
    assert(r.stats[0].id == kStatMaxHpRate && r.stats[0].delta == 0.5f);
    assert(r.stats[1].id == kStatHp && r.stats[1].delta == 100);
    assert(r.stats[2].id == kStatAttackRate && r.stats[2].delta == 0.25f);
    assert((r.effects == std::vector<int32_t>{11, 12}));
    const Raise b = raise_of(line(0.5f, 0.25f), hp_of(200), false);
    assert(b.stats.size() == 1 && b.stats[0].id == kStatAttackRate && b.effects.empty());
    assert(raise_of(line(0, 0), hp_of(200), true).stats.empty());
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
  { // forced: force 2 gives the next eligible Monster tier 2 once; the ones after roll about 25 % (the old 128 cap
    // held this count under 128).
    Tiers t;
    t.run(armed_group(1));
    t.force(2);
    auto out = t.census({monster(1)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 1 && out[0].tier == 2 && !out[0].boss);
    assert(out[0].stats[1].delta == 100);
    assert(t.raised() == 1 && t.kept() == 1 && t.seen() == 1);
    t.force(9); // out of range: none
    int raised = 0;
    for (uint32_t g = 2; g < 2002; ++g)
      raised += int(t.census({monster(g)}, true, hp100).size());
    assert(raised > 400 && raised < 600);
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
    a = monster(6), a.row = row_of(row_block(0x140, 2).data()), v.push_back(a);
    a = monster(7), a.type = 2, v.push_back(a);
    assert(t.census(v, true, hp100).empty());
    assert(t.seen() == 7 && t.raised() == 0);
    const auto out = t.census({monster(8)}, true, hp100);
    assert(out.size() == 1 && out[0].tier == 1);
  }
  { // boss_alive: a live boss keeps the Monsters within 50 m of it from rolling; one farther still rolls, whatever
    // spawn zone they share (the open world's zones span whole areas: Zone_WLA_10 holds 209 Monster rows).
    Tiers t;
    t.set(1, line(1, 1));
    t.force(1);
    assert(t.census({boss(1, 0), monster(2, 4999)}, true, hp100).empty()); // no boss line: no swap
    t.force(1);
    const auto out = t.census({boss(1, 0), monster(3, 100), monster(4, 30000)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 4);
    Actor dead = boss(5, 0); // a dead boss holds no arena
    dead.life = 3;
    t.force(1);
    assert(t.census({dead, monster(6, 100)}, true, hp100).size() == 1);
    Actor lost = monster(7, 100); // a Monster with no spawn place is not near the boss
    lost.spawned = false;
    t.force(1);
    assert(t.census({boss(1, 0), lost}, true, hp100).size() == 1);
  }
  { // spawn_place: the hold-back reads spawn places (logic actor +0x624), which every game reads alike for one spawn
    // key, so a boss that walked or an add that ran on one game holds back the same adds there. SB's constructor and
    // resets leave (0, 0, FLT_MAX) there: no place, so such a boss holds back nothing.
    const float unset[3] = {0, 0, std::numeric_limits<float>::max()};
    const float nan[3] = {0, std::numeric_limits<float>::quiet_NaN(), 0};
    const float zero[3] = {0, 0, 0}, here[3] = {120.5f, -3000, 87};
    assert(!spawn_set(unset) && !spawn_set(nan) && spawn_set(zero) && spawn_set(here));
    const auto held = [](const std::vector<Actor> &v) { // the add (GUID 2) forced to tier 1: empty while held
      Tiers t;
      t.set(1, line(1, 1));
      t.force(1);
      return t.census(v, true, hp100).empty();
    };
    Actor b = boss(1, 0), add = monster(2, 4900); // the add spawned 49 m from the boss's spawn place
    assert(held({b, add}));
    add.spawn_at[1] = 1500; // 51.2 m: it rolls
    assert(!held({b, add}));
    b.spawn_at[1] = 1500; // the boss spawned 15 m on: 49 m again
    assert(held({b, add}));
    std::copy(unset, unset + 3, b.spawn_at);
    b.spawned = spawn_set(b.spawn_at);
    assert(!held({b, add}));
  }
  { // An extra of fight.density has no spawn row: it gets the difficulty tier's line, never a tier of its own.
    const auto extra = [](uint32_t guid, uint32_t slot) {
      Actor a = monster(guid);
      a.spawn_id = 0xE0000000u | guid << 8 | slot, a.spawn_index = slot, a.row = Row{};
      return a;
    };
    std::vector<Actor> all;
    for (uint32_t i = 1; i <= 200; ++i)
      all.push_back(extra(i, 4));
    all.push_back(extra(201, 1)); // The shared enemies' extras stay as they are.
    Tiers t;
    Group g = six(5);
    g.lines[2].hp = 3, g.base = 3;
    t.run(g);
    const auto out = t.census(all, true, hp100);
    assert(out.size() == 200);
    for (const Raise &r : out)
      assert(r.tier == 3 && !r.boss && r.guid != 201);
    t.watch(kEve, false, kNoPlace, [](uint32_t) {
      Seen s;
      s.present = true, s.life = 3, s.last_player = kEve;
      return s;
    });
    assert(t.view().elig == 0 && t.view().kills == 0);
    Tiers dawn;
    g.base = 1;
    dawn.run(g);
    assert(dawn.census(all, true, hp100).empty());
    t.run(g); // A forced tier goes to a spawn of the game, not to an extra.
    t.force(2);
    assert(t.census({extra(300, 4), monster(301)}, true, hp100).size() == 1);
  }
  { // elig: the seen actors that were eligible Monsters when taken: not a boss, a scripted row or an add near a boss.
    Tiers t;
    t.set(1, line(1, 1));
    Actor scripted = monster(3);
    scripted.row = row_of(row_block(0x78, 1).data());
    t.census({boss(1, 0), monster(2, 100), scripted, monster(4, 30000), monster(5, 40000)}, true, hp100);
    assert(t.seen() == 5 && t.view().elig == 2);
    t.forget_absent({monster(5, 40000)});
    assert(t.view().elig == 1);
  }
  { // tiered: the seen eligible Monsters that got a tier, over the same set as elig, so tiered/elig is the rate.
    // raised counts each raise of the launch: a boss and a pooled body back alive raised again. tiered does not.
    Tiers t;
    Group g7 = six(3);
    g7.add(7, line(1, 1)); // boss tier 1
    t.run(g7);
    std::vector<Actor> v;
    for (uint32_t g = 1; g <= 4000; ++g)
      v.push_back(monster(g, 1e5f));
    v.push_back(boss(9000, 0));
    t.census(v, true, hp100);
    const View w = t.view();
    assert(w.elig == 4000 && w.tiered > 920 && w.tiered < 1080 && w.raised == w.tiered + 1);
    Tiers p; // a pooled body: dead, then alive again under the same GUID and FSBActor
    p.run(six(3));
    p.force(2);
    p.census({monster(1)}, true, hp100);
    Actor dead = monster(1);
    dead.life = 3;
    p.census({dead}, true, hp100);
    Map m;
    m.at[1] = {true, 3, 0};
    p.watch(kEve, false, kNoPlace, m); // dead: no longer kept
    p.force(2);
    p.census({monster(1)}, true, hp100);
    assert(p.raised() == 2 && p.view().elig == 1 && p.view().tiered == 1);
  }
  { // parked: an inactive boss (FSBActor +0x26a8 0) is not raised and holds no zone. Its zone's Monsters roll. Once
    // SB activates it, it rolls at the next census: it was never taken as seen.
    Tiers t = armed();
    Actor parked = boss(1, 0);
    parked.active = false;
    t.force(1);
    auto out = t.census({parked, monster(2, 100)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 2 && !out[0].boss);
    assert(t.seen() == 1 && t.raised() == 1);
    Actor add = monster(3, 100); // an inactive Monster waits too
    add.active = false;
    t.force(1);
    assert(t.census({parked, add}, true, hp100).empty() && t.seen() == 1);
    out = t.census({boss(1, 0)}, true, hp100);
    assert(out.size() == 1 && out[0].guid == 1 && out[0].boss);
    add.active = true;
    t.force(1);
    assert(t.census({boss(1, 0), add}, true, hp100).empty()); // the active boss holds its arena again
  }
  { // boss_swap: the highest boss line set; with no difficulty tier no MaxHP raise, boss_hp or not; force boss on a
    // Monster.
    Tiers t = armed();
    auto out = t.census({boss(1)}, true, hp100);
    assert(out.size() == 1 && out[0].boss && out[0].tier == 1);
    assert(out[0].stats.size() == 1 && out[0].stats[0].id == kStatAttackRate);
    assert((out[0].effects == std::vector<int32_t>{13}));
    t.set(9, line(3, 3)); // boss tier 3
    assert(t.boss_hp);
    out = t.census({boss(2)}, true, hp100);
    assert(out.size() == 1 && out[0].tier == 3 && out[0].stats.size() == 1);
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
    assert(t.census({boss(1)}, true, hp100).size() == 1);
    Actor d = boss(1);
    d.life = 3;
    assert(t.census({d}, false, hp100).empty());
    Map m;
    m.at[1] = {true, 3, 0};
    t.watch(kEve, false, kNoPlace, m);
    assert(t.kept() == 0 && t.kills() == 0);
    assert(t.census({boss(1)}, true, hp100).size() == 1);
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
  { // new_lines: a group's lines replace the last ones whole; a boss gets the highest boss line of the new group.
    Tiers t = armed();
    t.set(9, line(3, 3)); // boss tier 3
    Group g;
    g.add(7, line(1, 1));
    t.run(g);
    const auto out = t.census({boss(1)}, true, hp100);
    assert(out.size() == 1 && out[0].boss && out[0].tier == 1);
    t.run(Group());
    assert(t.census({boss(2)}, true, hp100).empty());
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
    t.census({boss(9)}, true, hp100);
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
  { // no_cap: a game that already keeps 300 raised actors still raises the next spawn as a game that keeps none: how
    // many a game keeps never changes a roll. A map change (none of them in the first whole walk after it) clears seen
    // and kept.
    Tiers t = armed(), fresh = armed();
    for (uint32_t g = 1; g <= 300; ++g) {
      t.force(1);
      t.census({monster(g)}, true, hp100);
    }
    assert(t.kept() == 300 && t.raised() == 300);
    std::vector<Actor> more;
    for (uint32_t g = 301; g <= 700; ++g)
      more.push_back(monster(g));
    const auto ra = t.census(more, true, hp100), rb = fresh.census(more, true, hp100);
    assert(ra.size() == rb.size() && ra.size() > 60);
    for (size_t i = 0; i < ra.size(); ++i)
      assert(ra[i].guid == rb[i].guid && ra[i].tier == rb[i].tier);
    assert(t.kept() == 300 + ra.size());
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
  { // needs_row: a new actor; one seen alive no more, a boss too; one seen dead again (pooled).
    Tiers t = armed();
    assert(t.needs_row(monster(1)) && t.needs_row(boss(2)));
    t.census({monster(1), boss(2)}, true, hp100);
    assert(!t.needs_row(monster(1)) && !t.needs_row(boss(2)));
    Actor dead = monster(1);
    dead.life = 3;
    t.census({dead}, true, hp100);
    assert(t.needs_row(monster(1)));
  }
  { // The status line: the state, why, the run, the counts and the ring as tiers.lua parses them.
    Tiers t = armed();
    assert(status_line("off", "none", 5, t.view(), {}, {}, {}) ==
           "tiers=off why=none run=5 seen=0 elig=0 tiered=0 raised=0 kept=0 tk=- tw=- tc=- td=- tb=-");
    t.force(2);
    t.census({monster(1)}, true, hp100);
    Map m;
    m.at[1] = {true, 3, kEve};
    t.watch(kEve, false, kNoPlace, m);
    assert(status_line("held", hold_word(Hold::zone), 9, t.view(), {{2, false, 0xab}}, {{1, 0xcd}}, {{7, 0xcd}}) ==
           "tiers=held why=zone run=9 seen=1 elig=1 tiered=1 raised=1 kept=0 tk=1.2.0.1001.2 tw=- tc=2.0.ab td=1.cd tb=cd");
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
  { // deaths: every kept actor watch() sees dead (life 3) counts, paid or not. A despawn, a destroy or an actor gone
    // from the map does not. The view numbers them and holds the newest kRingSize GUIDs.
    Tiers t = armed();
    std::vector<Actor> v;
    for (uint32_t g = 1; g <= 5; ++g) {
      t.force(1);
      v.push_back(monster(g));
      t.census(v, true, hp100);
    }
    assert(t.kept() == 5 && t.view().deaths == 0);
    Map m;
    m.at[1] = {true, 3, kEve}; // our kill
    m.at[2] = {true, 3, 0};    // died, no player
    m.at[3] = {true, 4, kEve}; // despawn
    m.at[4] = {true, 5, kEve}; // destroy
    t.watch(kEve, false, kNoPlace, m); // 5 is gone from the map
    const View w = t.view();
    assert(t.kept() == 0 && t.kills() == 1 && w.deaths == 2 && w.dead[0] == 1 && w.dead[1] == 2);
    Tiers r = armed();
    for (uint32_t g = 1; g <= 20; ++g) {
      r.force(1);
      r.census({monster(g)}, true, hp100);
      Map d;
      d.at[g] = {true, 3, 0};
      r.watch(kEve, false, kNoPlace, d);
    }
    assert(r.view().deaths == 20 && r.view().dead[19 % kRingSize] == 20 && r.view().dead[4 % kRingSize] == 5);
  }
  { // td=: a death gets the character the look before found for its actor, once. One no look found is left out (Lua
    // has no colour record of it). The newest kRingSize stay, oldest first.
    Deaths d;
    std::array<uint32_t, kRingSize> dead{};
    d.look(0, dead, {{1, 4, false}, {2, 4, false}, {3, 1, false}}, {{4, false, 0xa1}, {4, false, 0}, {1, false, 0xc3}});
    assert(dead_words(d.list()) == " td=-");
    dead[0] = 1, dead[1] = 2, dead[2] = 9;
    d.look(3, dead, {{3, 1, false}}, {{1, false, 0xc3}});
    assert(dead_words(d.list()) == " td=1.a1"); // 2 had no character, 9 was never found
    d.look(3, dead, {{3, 1, false}}, {{1, false, 0xc3}});
    assert(dead_words(d.list()) == " td=1.a1");
    dead[3] = 3;
    d.look(4, dead, {}, {});
    assert(dead_words(d.list()) == " td=1.a1;4.c3");
    // tb=: a dead actor's body stays listed while its GUID gives the same character, then goes. A load clears them.
    assert(body_words(d.bodies()) == " tb=a1;c3");
    uint64_t lying = 0xa1;
    int32_t life = 3;
    const auto look_up = [&](uint32_t guid) {
      return guid == 1 ? std::pair(lying, life) : std::pair(uint64_t(0xc3), int32_t(3));
    };
    for (const int32_t dead_life : {3, 4, 5}) { // Dead, Despawn, Destroy: still dead
      life = dead_life;
      d.keep_bodies(look_up);
      assert(body_words(d.bodies()) == " tb=a1;c3");
    }
    for (const int32_t alive_life : {1, 6}) { // Spawn, Spawning: SB gave the body back alive under the same GUID
      Deaths back = d;
      life = alive_life;
      back.keep_bodies(look_up);
      assert(body_words(back.bodies()) == " tb=c3");
    }
    life = 3, lying = 0xe5; // the GUID's character is another one now
    d.keep_bodies(look_up);
    assert(body_words(d.bodies()) == " tb=c3" && dead_words(d.list()) == " td=1.a1;4.c3");
    d.clear_bodies();
    assert(body_words(d.bodies()) == " tb=-");
    Deaths ring;
    for (uint32_t q = 1; q <= 20; ++q) {
      dead[(q - 1) % kRingSize] = q;
      ring.look(q - 1, dead, {{q, 4, false}}, {{4, false, 0x100 + q}});
      ring.look(q, dead, {}, {});
    }
    const std::string w = dead_words(ring.list());
    assert(ring.list().size() == kRingSize && w.rfind(" td=5.105;", 0) == 0 && ends_with(w, ";20.114"));
  }
  { // base: a difficulty tier of 3 (`tiers base 3`). One that rolls nothing gets the line of tier 3 and is plain: it is
    // in no list and pays nothing. One that rolls keeps its own tier for its look and its pay, below the base too. Its
    // HP and attack are the higher line of the two.
    const auto with_base = [](uint8_t base, bool only) {
      Group g;
      g.start(42, true);
      g.base = base, g.only = only;
      for (int n = 1; n <= 6; ++n)
        g.add(n, line(float(n), float(n) / 10));
      return g;
    };
    const auto rolls = [](uint32_t guid, uint8_t base) {
      const Actor a = monster(guid);
      Rng r = spawn_rng(42, a.spawn_id, a.spawn_index);
      return roll(r, base);
    };
    Tiers t, alone;
    t.run(with_base(3, false)), alone.run(with_base(3, true));
    std::vector<Actor> all;
    for (uint32_t g = 1; g <= 400; ++g)
      all.push_back(monster(g));
    Actor scripted = monster(401), summon = monster(402), add = monster(403, 2e7f + 100), big = boss(404, 2e7f);
    scripted.row.scripted = true, summon.spawn_id = 0;
    for (const Actor &a : {scripted, summon, add, big}) // no boss line here: the boss stays as it is too
      all.push_back(a);
    size_t shown = 0, low = 0;
    const auto out = t.census(all, true, hp100);
    assert(out.size() == 400 && t.kept() == 400);
    for (const Raise &r : out) {
      const uint8_t own = rolls(r.guid, 3);
      assert(r.guid <= 400 && r.tier == (own ? own : 3) && r.effects.empty());
      assert(r.stats.size() == 3 && r.stats[0].delta == float(std::max<uint8_t>(own, 3)));
      assert(r.stats[2].delta == float(std::max<uint8_t>(own, 3)) / 10);
      shown += own != 0, low += own == 1 || own == 2;
    }
    assert(shown > low && low > 0);
    const View v = t.view();
    assert(v.kept == 400 && v.raised == 400 && v.tiered == shown && v.elig == 400 && v.marks.size() == shown);
    for (const Mark &m : v.marks)
      assert(rolls(m.guid, 3) == m.tier);
    // the kill watch: every one dies beside EVE by her hand. Only those that rolled a tier are deaths and kills, each at
    // the tier it rolled.
    Map near_map, dead_map;
    for (uint32_t g = 1; g <= 400; ++g)
      near_map.at[g] = {true, 1, kEve, true, {}}, dead_map.at[g] = {true, 3, kEve, true, {}};
    t.watch(kEve, true, kNoPlace, near_map);
    assert(t.view().spots.size() == shown);
    t.watch(kEve, true, kNoPlace, dead_map);
    assert(t.kept() == 0 && t.kills() == shown && t.view().deaths == shown && shown > kRingSize);
    for (const Kill &k : t.view().ring)
      assert(k.tier == rolls(k.spawn_id - 1000, 3));
    // only: the save's world tiers are off, so no enemy rolls. Each one is at the base and plain.
    const auto plain = alone.census(all, true, hp100);
    assert(plain.size() == 400);
    for (const Raise &r : plain)
      assert(r.tier == 3 && r.stats[0].delta == 3);
    alone.watch(kEve, true, kNoPlace, near_map);
    assert(alone.view().marks.empty() && alone.view().spots.empty() && alone.view().tiered == 0);
    alone.watch(kEve, true, kNoPlace, dead_map);
    assert(alone.kills() == 0 && alone.view().deaths == 0 && ring_words(alone.view()) == " tk=-");
    // Dawn (base 1): the enemies that roll are raised at their own line. The others and the bosses keep the game's own
    // stats, also with a boss line set. With only, nothing is raised.
    Group dawn = with_base(1, false);
    dawn.add(7, line(1, 1));
    Tiers d;
    d.run(dawn);
    size_t rolled = 0;
    for (uint32_t g = 1; g <= 400; ++g)
      rolled += rolls(g, 1) != 0;
    const auto first = d.census(all, true, hp100);
    assert(rolled > 0 && first.size() == rolled && d.kept() == rolled && d.view().marks.size() == rolled);
    for (const Raise &r : first)
      assert(!r.boss && r.tier == rolls(r.guid, 1) && r.stats[0].delta == float(r.tier));
    dawn.only = true;
    Tiers off;
    off.run(dawn);
    assert(off.census(all, true, hp100).empty() && off.kept() == 0);
  }
  { // base_boss: from Dusk (2) on a boss takes the highest boss line, which Lua sends up to the base: plain, with its
    // MaxHP raise. On Dawn a new boss gets none. A boss whose MaxHP was raised keeps its raise while it lives (a lower
    // MaxHP would hold it at its old floor). Base 0: the boss shows and pays. A forced tier keeps its look below the base
    // too, with the base's line.
    Group g;
    g.start(1, false);
    g.add(1, line(1, 1)), g.add(2, line(2, 2)), g.add(7, line(1, 0.5f)), g.add(8, line(1, 0.75f));
    g.base = 2;
    Tiers t;
    Game game;
    game.base.max_hp_value = 100;
    t.run(g);
    const auto out = game.turn(t, {boss(1)});
    assert(out.size() == 1 && out[0].boss && out[0].tier == 2 && out[0].stats.size() == 3);
    assert(out[0].stats[0].id == kStatMaxHpRate && out[0].stats[0].delta == 1);
    assert(out[0].stats[1].id == kStatHp && out[0].stats[1].delta == 100 && out[0].stats[2].delta == 0.75f);
    assert(t.kept() == 1 && t.view().marks.empty());
    const Stats raised = game(1);
    assert(game.hp[1] == 200 && game.max_hp(1) == 200);
    t.force(1);
    const auto forced = game.turn(t, {boss(1), monster(2)});
    assert(forced.size() == 1 && forced[0].tier == 1 && forced[0].stats[0].delta == 2);
    assert(t.view().marks.size() == 1 && t.view().marks[0].guid == 2 && t.view().marks[0].tier == 1);
    g.base = 1;
    t.run(g);
    assert(game.turn(t, {boss(1)}).empty() && same(game(1), raised) && game.hp[1] == 200);
    assert(game.turn(t, {boss(3)}).empty()); // a new boss on Dawn: the game's own stats
    g.base = 0;
    Tiers z;
    z.run(g);
    z.census({boss(1)}, true, hp100);
    assert(z.view().marks.size() == 1 && z.view().marks[0].boss);
  }
  { // base_line: a base SP has no line for falls to the highest line below it, as a roll does.
    Group g;
    g.start(1, false);
    g.base = 5, g.only = true;
    g.add(1, line(1, 1)), g.add(2, line(2, 2));
    Tiers t;
    t.run(g);
    const auto out = t.census({monster(1)}, true, hp100);
    assert(out.size() == 1 && out[0].tier == 2);
  }
  { // base_moves: another base, the rolls coming back and the base gone are each a new group. Each raise moves in place
    // to the stats of a fresh raise and shows its tier. What was plain shows once it rolled its tier. With no base it
    // gets its rates back. So a guest with a history of her own ends as the host's game does. The boss keeps the raise
    // it woke with, its MaxHP raise among it, while it lives.
    const auto g = [](uint8_t base, bool only) {
      Group r = six(42);
      for (int n = 1; n <= 6; ++n)
        r.add(n, line(float(n), float(n) / 8));
      r.base = base, r.only = only;
      r.add(7, line(1, 0.5f));
      return r;
    };
    std::vector<Actor> all{boss(101)};
    for (uint32_t i = 1; i <= 100; ++i)
      all.push_back(monster(i));
    Game game;
    game.base.max_hp_value = 100;
    Tiers t;
    for (const Group &step : {g(2, true), g(2, true), g(3, true), g(3, false), g(0, false), g(1, false), g(6, false),
                              g(4, false), g(1, true)}) {
      t.run(step);
      game.turn(t, all);
      assert(game.turn(t, all).empty()); // the same group again raises no one twice
      Tiers fresh;
      fresh.run(step);
      Game clean;
      clean.base.max_hp_value = 100;
      clean.turn(fresh, all);
      for (const Actor &a : all)
        assert(a.guid == 101 || same(game(a.guid), clean(a.guid)));
      assert(game(101).max_hp_rate == 1 && game(101).attack_rate == 0.5f); // g(2, true)'s boss line 7
      const auto marks = [](const Tiers &x) {
        std::map<uint32_t, uint8_t> m;
        for (const Mark &k : x.view().marks)
          if (k.guid != 101)
            m[k.guid] = k.tier;
        return m;
      };
      // The boss stays kept, also on Dawn (base 1), where a fresh game raises no boss.
      assert(t.kept() == fresh.kept() + (step.base == 1 ? 1 : 0) && marks(t) == marks(fresh));
      assert(step.only ? t.view().marks.empty() : !t.view().marks.empty());
    }
  }
  { // boss_layer: from Dusk on a story boss's raise moves its MaxHP. Not with boss_hp off, not in the prologue zone
    // (EventSpawnId 1710xxxxxx, the Beholder 1710024053 among them) and not when the MaxHPRate would reach 50.
    const auto dusk = [](float hp) {
      Group g;
      g.start(1, false);
      g.base = 2;
      g.add(7, line(hp, 0.5f)), g.add(8, line(hp, 0.5f));
      return g;
    };
    const auto hp_moved = [](const std::vector<Raise> &out) {
      return out.size() == 1 && std::any_of(out[0].stats.begin(), out[0].stats.end(),
                                            [](const Raise::Stat &x) { return x.id == kStatMaxHpRate; });
    };
    Tiers t;
    t.run(dusk(1));
    assert(hp_moved(t.census({boss(1)}, true, hp100)));
    Actor beholder = boss(2);
    beholder.spawn_id = 1710024053;
    auto out = t.census({beholder}, true, hp100);
    assert(out.size() == 1 && !hp_moved(out) && out[0].stats[0].id == kStatAttackRate);
    Actor next_zone = boss(3);
    next_zone.spawn_id = 1711024053; // another zone's row: raised
    assert(hp_moved(t.census({next_zone}, true, hp100)));
    const auto rate = [](float r) {
      return [r](uint32_t) {
        Stats s;
        s.max_hp_value = 100, s.max_hp_rate = r;
        return s;
      };
    };
    assert(!hp_moved(t.census({boss(4)}, true, rate(24.5f)))); // 24.5 + 25.5 = 50: at the cap
    Tiers big;
    big.run(dusk(10));
    assert(hp_moved(big.census({boss(5)}, true, rate(3)))); // 3 + 4 x 10 = 43: below it
    Tiers off;
    off.boss_hp = false;
    off.run(dusk(1));
    out = off.census({boss(6)}, true, hp100);
    assert(out.size() == 1 && !hp_moved(out));
    // A new group with a lower boss line leaves a live raised boss as it is. One raised with attack only moves.
    Game game;
    game.base.max_hp_value = 100;
    Tiers m;
    m.run(dusk(2));
    game.turn(m, {boss(7)});
    m.boss_hp = false;
    game.turn(m, {boss(8)}); // attack only
    const Stats seven = game(7);
    Group low = dusk(0.5f);
    low.add(8, line(0.5f, 0.25f));
    m.run(low);
    const auto moved = game.turn(m, {boss(7), boss(8)});
    assert(moved.size() == 1 && moved[0].guid == 8 && same(game(7), seven) && game(8).attack_rate == 0.25f);
    assert(game(8).max_hp_rate == 0);
  }
  { // floors: a kept boss whose MaxHP its raise moved has its floor row put on again once after the raise and at each
    // change of its MaxHP. Not a Monster, not a boss raised with attack only, not one not found, not one gone.
    Group g;
    g.start(1, false);
    g.base = 2;
    g.add(2, line(1, 1)), g.add(8, line(1.5f, 0.5f));
    Tiers t;
    t.run(g);
    t.force(2);
    t.census({boss(1), monster(2)}, true, hp100);
    t.boss_hp = false;
    t.census({boss(3)}, true, hp100);
    assert(t.kept() == 3);
    std::map<uint32_t, float> max_hp{{1, 250}, {2, 200}, {3, 100}};
    std::vector<uint32_t> asked, put;
    const auto turn = [&]() {
      asked.clear(), put.clear();
      t.floors(
          [&](uint32_t guid) {
            asked.push_back(guid);
            return max_hp.count(guid) ? max_hp[guid] : std::numeric_limits<float>::quiet_NaN();
          },
          [&](uint32_t guid) { put.push_back(guid); });
    };
    turn();
    assert((asked == std::vector<uint32_t>{1}) && (put == std::vector<uint32_t>{1}));
    turn();
    assert(put.empty()); // the same MaxHP: no put
    max_hp[1] = 500; // fight.scaling's raise after ours
    turn();
    assert((put == std::vector<uint32_t>{1}));
    max_hp.erase(1); // not found this turn: nothing. Its last MaxHP stays
    turn();
    assert(put.empty());
    max_hp[1] = 500;
    turn();
    assert(put.empty());
    std::map<uint32_t, Seen> dead;
    dead[1] = {true, 3, kEve};
    t.watch(kEve, true, kNoPlace, [&](uint32_t guid) { return dead.count(guid) ? dead[guid] : Seen{true, 1}; });
    turn();
    assert(asked.empty() && put.empty());
  }
  { // base_group: a new group starts with no base.
    Group g;
    g.base = 4, g.only = true;
    g.start(1, false);
    assert(g.base == 0 && !g.only);
  }
  std::puts("tiers_test ok");
  return 0;
}
