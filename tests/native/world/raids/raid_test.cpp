// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Raid bosses' native decisions on the build machine: the request parse and its bounds, the spawn guards in order, the
// states, the death rule, the killer match, EVE's death and the map change, drop, sbo off, the fault latch, the
// despawn asked once, the job's last run and the status line. Neutral numbers.
#include "world/raids/raid.h"

#include <algorithm>
#include <cassert>
#include <cstdio>
#include <string>
#include <vector>

using namespace sbo::raids;

namespace {

constexpr uint32_t kEve = 77, kWorld = 5, kBoss = 900;

// The turn's reads with every guard passing.
Env env() {
  Env e;
  e.world = kWorld, e.zone_type = kZonePublic, e.respawn = 1, e.eve = kEve;
  return e;
}

Spawn spawn_of(const std::string &line) {
  Spawn s;
  const bool ok = parse_spawn(line, s);
  assert(ok);
  return s;
}

// A raid with tier 2 up: asked in world kWorld, spawned as kBoss.
Raid up() {
  Raid r;
  assert(r.ask_spawn(spawn_of("2 4100 0 0 10.5 -20 300 90 1.5 0.25"), kWorld));
  assert(r.turn(env()) == Do::spawn);
  r.spawned(kBoss);
  return r;
}

Seen alive() {
  Seen s;
  s.found = true, s.life = 1, s.hp = 5000;
  return s;
}

bool has(const std::string &s, const std::string &part) { return s.find(part) != std::string::npos; }

} // namespace

int main() {
  { // parse_spawn: the ten fields, the eleventh (a pair's second row), then each bound refused.
    Spawn s;
    assert(parse_spawn("3 4100 7 2 10.5 -20 300 90 1.5 0.25 4101", s) && s.char2 == 4101);
    assert(parse_spawn("3 4100 7 2 10.5 -20 300 90 1.5 0.25", s));
    assert(s.tier == 3 && s.char_id == 4100 && s.char2 == 0 && s.spawn_id == 7 && s.spawn_index == 2);
    assert(s.x == 10.5f && s.y == -20 && s.z == 300 && s.yaw == 90 && s.hp == 1.5f && s.atk == 0.25f);
    const char *bad[] = {
        "",                                       // nothing
        "3 4100 7 2 10.5 -20 300 90 1.5",         // nine fields
        "3 4100 7 2 10.5 -20 300 90 1.5 0.25 9 9", // twelve
        "3 4100 7 2 10.5 -20 300 90 1.5 0.25 -9", // negative second char
        "3 4100 7 2 10.5 -20 300 90 1.5 0.25 9x", // trailing text in the second char
        "0 4100 7 2 0 0 0 0 0 0",                 // tier 0
        "7 4100 7 2 0 0 0 0 0 0",                 // tier 7
        "3 -1 7 2 0 0 0 0 0 0",                   // negative char
        "3 4100 -7 2 0 0 0 0 0 0",                // negative spawn id
        "3 4100 7 2 nan 0 0 0 0 0",               // NaN place
        "3 4100 7 2 0 0 inf 0 0 0",               // infinite place
        "3 4100 7 2 0 0 0 0 51 0",                // hp rate over 50
        "3 4100 7 2 0 0 0 0 0 -1",                // negative atk rate
        "3 4100 7 2 0 0 0 0 0 x",                 // not a number
        "3x 4100 7 2 0 0 0 0 0 0",                // trailing text in a field
    };
    for (const char *b : bad)
      assert(!parse_spawn(b, s));
    assert(parse_spawn("1 0 0 0 0 0 0 0 0 50", s) && s.char_id == 0); // char 0 goes on: NewActor's null is nospawn
  }

  { // A fresh raid is idle, asks nothing of the job and prints its line.
    Raid r;
    assert(r.state() == State::idle && r.turn(env()) == Do::none && r.take_despawn() == 0);
    assert(r.status_line() == "raid=idle why=none tier=0 guid=0 hp=0 killer=0 by=0 world=0 guid2=0 asks=0");
  }

  { // The guards, in order: theater, photo, EVE respawning, another world, a zone not Public.
    struct Case {
      void (*bend)(Env &);
      const char *why;
    } cases[] = {
        {[](Env &e) { e.theater = true, e.photo = true; }, "theater"},
        {[](Env &e) { e.photo = true, e.zone_type = 5; }, "photo"},
        {[](Env &e) { e.respawn = 2, e.world = 6; }, "eve"},
        {[](Env &e) { e.world = 6, e.zone_type = 5; }, "world"},
        {[](Env &e) { e.zone_type = 5; }, "zone"},
        {[](Env &e) { e.zone_type = 0; }, "zone"},
    };
    for (const Case &c : cases) {
      Raid r;
      assert(r.ask_spawn(spawn_of("1 4100 0 0 0 0 0 0 0 0"), kWorld));
      assert(r.state() == State::asked);
      Env e = env();
      c.bend(e);
      assert(r.turn(e) == Do::none);
      assert(r.state() == State::refused && std::string(why_word(r.why())) == c.why);
      assert(r.turn(env()) == Do::none); // a refusal is not retried
    }
  }

  { // The same spawn refused twice for the same reason gives two lines: Lua tells the second answer from the first.
    Raid r;
    Env e = env();
    e.zone_type = 5;
    std::string line[2];
    for (std::string &l : line) {
      assert(r.ask_spawn(spawn_of("1 4100 0 0 0 0 0 0 0 0"), kWorld) && r.turn(e) == Do::none);
      l = r.status_line();
    }
    assert(has(line[0], "raid=refused why=zone") && has(line[1], "raid=refused why=zone") && line[0] != line[1]);
  }

  { // The looks at a boss: the first once per GUID, the ground check once 3 s later, both again for the next GUID.
    static_assert(kDrawCm > 10000, "a boss is drawn past the zones' 100 m leash");
    Look l;
    assert(!l.first(0, 100) && !l.ground(0, 9000));
    assert(l.first(kBoss, 1000) && !l.first(kBoss, 1250));
    assert(!l.ground(kBoss, 1000 + kGroundMs - 1) && l.ground(kBoss, 1000 + kGroundMs) && !l.ground(kBoss, 9000));
    assert(l.first(901, 10000) && !l.ground(901, 10250) && l.ground(901, 10000 + kGroundMs));
    // Its draw distance: once, at the first look with no warp, else kArriveMs after the warp began.
    Look d;
    assert(!d.draw(kBoss, 1000));
    assert(d.first(kBoss, 1000) && !d.draw(0, 1000) && !d.draw(901, 1000));
    assert(d.draw(kBoss, 1000) && !d.draw(kBoss, 9000));
    assert(d.first(901, 2000));
    d.arrive(2000);
    assert(!d.draw(901, 2000) && !d.draw(901, 2000 + kArriveMs - 1) && d.draw(901, 2000 + kArriveMs));
    assert(!d.draw(901, 9000) && d.ground(901, 2000 + kGroundMs));
    assert(d.first(kBoss, 10000) && d.draw(kBoss, 10000)); // no warp for the next one: the wait is not its own
    l = Look{}; // the boss went: the same GUID counted again after a map load is a new boss
    assert(l.first(901, 20000));
  }

  { // A null NewActor: refused why=nospawn, no GUID kept.
    Raid r;
    assert(r.ask_spawn(spawn_of("1 0 0 0 0 0 0 0 0 0"), kWorld));
    assert(r.turn(env()) == Do::spawn);
    r.spawned(0);
    assert(r.state() == State::refused && r.why() == Why::nospawn && r.guid() == 0);
    assert(has(r.status_line(), "raid=refused why=nospawn tier=1 guid=0"));
  }

  { // Up: the job watches the GUID each turn and the line carries the boss's HP and world.
    Raid r = up();
    assert(r.state() == State::up && r.guid() == kBoss);
    assert(r.turn(env()) == Do::watch);
    r.watch(alive(), env());
    assert(r.state() == State::up);
    assert(r.status_line() == "raid=up why=none tier=2 guid=900 hp=5000 killer=0 by=0 world=5 guid2=0 asks=1");
    // A second spawn while ours is alive is refused and leaves the watch on.
    assert(!r.ask_spawn(spawn_of("3 4100 0 0 0 0 0 0 0 0"), kWorld));
    assert(r.state() == State::up && r.guid() == kBoss && r.turn(env()) == Do::watch);
  }

  { // The death rule: only life 3 (Dead) is a death. 4 (Despawn) and 5 (Destroy) also end a plain despawn.
    assert(dead(3));
    for (const int32_t life : {0, 1, 2, 4, 5, 6})
      assert(!dead(life));
  }

  { // A dead body's timer: Tachy's 134.5 s comes down to 1.8 s, to 0.6 s after a fault of her cover. A shorter one of
    // hers stays. The other raid bosses' (1 to 10 s) stay, a longer one comes down to 10 s. A negative one stays (SB
    // leaves that body).
    assert(body_time(134.5f, kTachy, true) == 1.8f && body_time(134.5f, kTachy, false) == 0.6f);
    assert(body_time(0.2f, kTachy, true) == 0.2f && body_time(-1, kTachy, true) == -1);
    for (const bool covers : {true, false}) {
      assert(body_time(134.5f, 4100, covers) == 10 && body_time(10.5f, 4100, covers) == 10);
      for (const float t : {10.0f, 6.5f, 1.0f, 0.0f, -1.0f})
        assert(body_time(t, 4100, covers) == t);
    }
  }

  { // A death with EVE's GUID at +0x638: killed killer=1.
    Raid r = up();
    Seen s = alive();
    s.life = 3, s.hp = 0, s.last_player = kEve;
    r.watch(s, env());
    assert(r.state() == State::killed && r.killer());
    assert(r.status_line() == "raid=killed why=none tier=2 guid=900 hp=0 killer=1 by=77 world=5 guid2=0 asks=1");
    assert(r.turn(env()) == Do::none && r.take_despawn() == 0); // the body stays; SB's timer removes it
  }

  { // A death with another GUID, or with 0 for both: killed killer=0.
    for (const uint32_t by : {uint32_t(12), uint32_t(0)}) {
      Raid r = up();
      Seen s = alive();
      s.life = 3, s.last_player = by;
      Env e = env();
      e.eve = by == 0 ? 0 : kEve;
      r.watch(s, e);
      assert(r.state() == State::killed && !r.killer());
      assert(has(r.status_line(), "killer=0 by=" + std::to_string(by)));
    }
  }

  { // Life 4 or 5 is a despawn, not a kill: the watch goes on until FindActor gives null.
    for (const int32_t life : {4, 5}) {
      Raid r = up();
      Seen s = alive();
      s.life = life;
      r.watch(s, env());
      assert(r.state() == State::up);
    }
  }

  { // FindActor null: gone why=lost, nothing to despawn.
    Raid r = up();
    r.watch(Seen{}, env());
    assert(r.state() == State::gone && r.why() == Why::lost && r.take_despawn() == 0);
  }

  { // EVE's death or reload while up: gone why=eve, the despawn asked once.
    Raid r = up();
    Env e = env();
    e.respawn = 2;
    r.watch(alive(), e);
    assert(r.state() == State::gone && r.why() == Why::eve);
    assert(r.take_despawn() == kBoss && r.take_despawn() == 0);
  }

  { // A despawn owed keeps the job running (raid_game.inc) until the job took it, also after the state left up.
    Raid r = up();
    assert(!r.owes());
    r.drop();
    assert(r.state() == State::gone && r.owes());
    assert(r.take_despawn() == kBoss && !r.owes());
  }

  { // A new world while up: gone why=world, the despawn asked once.
    Raid r = up();
    Env e = env();
    e.world = 6;
    r.watch(alive(), e);
    assert(r.state() == State::gone && r.why() == Why::world);
    assert(r.take_despawn() == kBoss && r.take_despawn() == 0);
  }

  { // A cutscene or photo mode while up: the watch goes on, reads only.
    Raid r = up();
    Env e = env();
    e.theater = true, e.photo = true;
    assert(r.turn(e) == Do::watch);
    r.watch(alive(), e);
    assert(r.state() == State::up);
  }

  { // raid drop: up gives gone why=drop and one despawn; asked gives gone with none; idle stays idle.
    Raid r = up();
    r.drop();
    assert(r.state() == State::gone && r.why() == Why::drop && r.take_despawn() == kBoss && r.take_despawn() == 0);
    Raid a;
    assert(a.ask_spawn(spawn_of("1 4100 0 0 0 0 0 0 0 0"), kWorld));
    a.drop();
    assert(a.state() == State::gone && a.why() == Why::drop && a.take_despawn() == 0 && a.turn(env()) == Do::none);
    Raid i;
    i.drop();
    assert(i.state() == State::idle);
  }

  { // A drop after the kill keeps killed, so Lua still pays it.
    Raid r = up();
    Seen s = alive();
    s.life = 3, s.last_player = kEve;
    r.watch(s, env());
    r.drop();
    assert(r.state() == State::killed && r.take_despawn() == 0);
  }

  { // A new spawn after the end of the last one is taken.
    Raid r = up();
    r.drop();
    (void)r.take_despawn();
    assert(r.ask_spawn(spawn_of("4 4100 0 0 0 0 0 0 0 0"), kWorld));
    assert(r.state() == State::asked && r.guid() == 0 && r.turn(env()) == Do::spawn);
  }

  { // sbo off: despawn once, then raid=off; a spawn is refused until coop on.
    Raid r = up();
    r.set_off(true);
    assert(r.state() == State::off && r.take_despawn() == kBoss && r.take_despawn() == 0);
    assert(r.status_line() == "raid=off why=none tier=0 guid=0 hp=0 killer=0 by=0 world=0 guid2=0 asks=0");
    assert(!r.ask_spawn(spawn_of("1 4100 0 0 0 0 0 0 0 0"), kWorld) && r.turn(env()) == Do::none);
    r.set_off(false);
    assert(r.state() == State::idle && r.ask_spawn(spawn_of("1 4100 0 0 0 0 0 0 0 0"), kWorld));
  }

  { // A fault: latched, despawn once, raid=fault for good.
    Raid r = up();
    r.fault();
    assert(r.state() == State::fault && r.take_despawn() == kBoss && r.take_despawn() == 0);
    r.set_off(false);
    r.drop();
    assert(!r.ask_spawn(spawn_of("1 4100 0 0 0 0 0 0 0 0"), kWorld));
    assert(r.state() == State::fault && r.turn(env()) == Do::none);
    assert(has(r.status_line(), "raid=fault"));
  }

  { // The job's last run after sbo off or a latch: each live boss despawns in that run, a pair's two at once, and
    // the core ends off or faulted. A boss already dead is not sent; a second finish sends nothing.
    constexpr uint32_t kSecond = 901;
    for (const bool off : {true, false}) {
      Raid r;
      assert(r.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && r.turn(env()) == Do::spawn);
      r.spawned(kBoss, kSecond);
      std::vector<uint32_t> sent;
      r.finish(off, [&](uint32_t g) { sent.push_back(g); });
      assert((sent == std::vector<uint32_t>{kBoss, kSecond}) && !r.owes());
      assert(r.state() == (off ? State::off : State::fault));
      r.finish(off, [&](uint32_t g) { sent.push_back(g); });
      assert(sent.size() == 2);
    }
    Raid w = up(); // The worker's set_off came first: the job's finish still sends what it owes.
    w.set_off(true);
    std::vector<uint32_t> sent;
    w.finish(true, [&](uint32_t g) { sent.push_back(g); });
    assert((sent == std::vector<uint32_t>{kBoss}));
    Raid d;
    assert(d.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && d.turn(env()) == Do::spawn);
    d.spawned(kBoss, kSecond);
    Seen one_dead[2] = {alive(), alive()};
    one_dead[0].life = kLifeDead;
    d.watch(one_dead, env());
    sent.clear();
    d.finish(false, [&](uint32_t g) { sent.push_back(g); });
    assert((sent == std::vector<uint32_t>{kSecond}));
    Raid a; // Asked, not spawned: nothing to send.
    assert(a.ask_spawn(spawn_of("1 4100 0 0 0 0 0 0 0 0"), kWorld));
    sent.clear();
    a.finish(true, [&](uint32_t g) { sent.push_back(g); });
    assert(sent.empty() && a.state() == State::off);
  }

  { // refuse: an asked spawn refused before any read keeps the asked tier; a raid not asked is left alone.
    Raid r;
    assert(r.ask_spawn(spawn_of("2 5004001 41 0 1 2 3 90 1.5 0.5"), kWorld));
    r.refuse(Why::nospot);
    assert(r.state() == State::refused && std::string(why_word(r.why())) == "nospot" &&
           r.status_line().rfind("raid=refused why=nospot tier=2 ", 0) == 0);
    Raid idle;
    idle.refuse(Why::nospot);
    assert(idle.state() == State::idle);
    // The spawn index is a byte (logic actor +0x620): 255 passes, 256 does not.
    Spawn s;
    assert(parse_spawn("2 5004001 41 255 1 2 3 90 1.5 0.5", s) && !parse_spawn("2 5004001 41 256 1 2 3 90 1.5 0.5", s));
  }
  { // A pair: both up, the raid killed only once both are dead, killer when EVE killed one; lost or drop despawns
    // the boss still alive only; the second's null leaves one boss; the first's null despawns a second made anyway.
    constexpr uint32_t kSecond = 901;
    Raid r;
    assert(r.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && r.spawn().char2 == 4101);
    assert(r.turn(env()) == Do::spawn);
    r.spawned(kBoss, kSecond);
    assert(r.state() == State::up && r.guid(0) == kBoss && r.guid(1) == kSecond);
    assert(has(r.status_line(), " guid=900 ") && has(r.status_line(), " guid2=901"));
    Seen both[2] = {alive(), alive()};
    r.watch(both, env());
    assert(r.state() == State::up && has(r.status_line(), " hp=10000 "));
    both[0].life = kLifeDead, both[0].last_player = kEve;
    r.watch(both, env());
    assert(r.state() == State::up && r.down(0) && !r.down(1) && has(r.status_line(), " hp=5000 "));
    both[0] = Seen{}; // the first's body is gone after its death: not read
    r.watch(both, env());
    assert(r.state() == State::up);
    both[1].life = kLifeDead, both[1].last_player = 12;
    r.watch(both, env());
    assert(r.state() == State::killed && r.killer() && r.take_despawn() == 0);

    Raid d;
    assert(d.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && d.turn(env()) == Do::spawn);
    d.spawned(kBoss, kSecond);
    Seen one_dead[2] = {alive(), alive()};
    one_dead[0].life = kLifeDead;
    d.watch(one_dead, env());
    d.drop();
    assert(d.state() == State::gone && d.why() == Why::drop && d.take_despawn() == kSecond && d.take_despawn() == 0);

    Raid l;
    assert(l.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && l.turn(env()) == Do::spawn);
    l.spawned(kBoss, kSecond);
    Seen lost[2] = {Seen{}, alive()};
    l.watch(lost, env());
    assert(l.state() == State::gone && l.why() == Why::lost && l.take_despawn() == kSecond && !l.owes());

    Raid o;
    assert(o.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && o.turn(env()) == Do::spawn);
    o.spawned(kBoss, kSecond);
    o.set_off(true);
    assert(o.take_despawn() == kBoss && o.take_despawn() == kSecond && o.take_despawn() == 0);

    Raid h;
    assert(h.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && h.turn(env()) == Do::spawn);
    h.spawned(kBoss, 0);
    assert(h.state() == State::up && h.guid(1) == 0);
    h.watch(alive(), env());
    assert(h.state() == State::up);

    Raid n;
    assert(n.ask_spawn(spawn_of("2 4100 0 0 0 0 0 0 1 0 4101"), kWorld) && n.turn(env()) == Do::spawn);
    n.spawned(0, kSecond);
    assert(n.state() == State::refused && n.why() == Why::nospawn && n.take_despawn() == kSecond);
  }

  { // raid warm: 1 to kMaxWarm object paths, or off for none
    std::vector<std::string> p;
    const std::string one =
        "/Game/Art/Character/Monster/CH_M_NA_21/BluePrints/CH_M_NA_21_Blueprint.CH_M_NA_21_Blueprint_C";
    assert(parse_warm(one, p) && p.size() == 1 && p[0] == one);
    assert(parse_warm(one + " /Game/A/B.B", p) && p.size() == 2 && p[1] == "/Game/A/B.B");
    assert(parse_warm("off", p) && p.empty());
    assert(!parse_warm("", p) && !parse_warm("off /Game/A/B.B", p) && !parse_warm("/Game/A/B", p));
    std::string many;
    for (int i = 0; i < kMaxWarm; ++i)
      many += " /Game/A/B.B";
    assert(parse_warm(many, p) && int(p.size()) == kMaxWarm);
    assert(!parse_warm(many + " /Game/A/B.B", p));
    assert(warm_line(Warm::ready, {one}) == "raid_warm=ready " + one);
    assert(warm_line(Warm::failed, {one, "/Game/A/B.B"}) == "raid_warm=failed " + one + " /Game/A/B.B");
    assert(warm_line(Warm::none, {}) == "raid_warm=none -");
  }
  { // the frame gaps told: over 50 ms, in a frame that began at most 10 s after the spawn
    Gaps g;
    assert(g.frame(1000, 0) == 0 && g.frame(1200, 0) == 0);      // no spawn yet
    assert(g.frame(1210, 1205) == 0 && g.frame(1260, 1205) == 0); // 10 and 50 ms
    assert(g.frame(1311, 1205) == 51);
    assert(g.frame(1400, 1390) == 89);                            // the spawn came inside the frame
    g.stop();                                                     // a map load: its frames are not told
    assert(g.frame(9000, 1390) == 0);
    assert(g.frame(11390, 1390) == 2390 && g.frame(11500, 1390) == 110 && g.frame(11600, 1390) == 0);
  }
  { // the cover of Tachy's death: she goes down, kFallMs later the warp, kCoverMs later her hide, each once per body
    using C = Cover;
    assert(covered(kTachy) && !covered(985040106));
    C c;
    assert(c.step(0, 100) == C::none && c.step(7, 1000) == C::fall);
    assert(c.step(7, 1001) == C::fall); // not made yet (a logic task in flight): asked again
    c.made(true, 1010);
    assert(c.step(7, 1010 + kFallMs - 1) == C::none && c.step(7, 1010 + kFallMs) == C::warp);
    c.made(true, 3000);
    assert(c.step(7, 3000 + kCoverMs - 1) == C::none && c.step(7, 3000 + kCoverMs) == C::hide);
    c.made(true, 3200);
    assert(c.step(7, 9000) == C::none && c.step(0, 9001) == C::none);
    // She cannot go down: the warp in that frame. No warp: hidden in that frame, so she never stands there.
    assert(c.step(8, 10000) == C::fall);
    c.made(false, 10000);
    assert(c.step(8, 10000) == C::warp);
    c.made(false, 10000);
    assert(c.step(8, 10000) == C::hide);
    c.made(true, 10000);
    assert(c.step(8, 10000) == C::none);
    // Her fall is not on her body kFallSeenMs after it began, or goes from it later: the warp then, not at kFallMs.
    C f;
    assert(f.step(5, 1000) == C::fall);
    f.made(true, 1000);
    assert(!f.lost(false, 1000 + kFallSeenMs - 1) && !f.lost(true, 1000 + kFallSeenMs));
    assert(f.step(5, 1000 + kFallSeenMs) == C::none);
    assert(f.lost(false, 1500) && f.step(5, 1500) == C::warp && !f.lost(false, 1500)); // told once
    f.made(true, 1500);
    assert(!f.lost(false, 1500 + kCoverMs - 1) && f.step(5, 1500 + kCoverMs - 1) == C::none); // the warp's time stays
    assert(f.step(5, 1500 + kCoverMs) == C::hide);
    // Dropped in the middle (a map load): no late step. The next body starts with its fall.
    assert(c.step(9, 11000) == C::fall);
    c.made(true, 11000);
    assert(c.step(0, 11001) == C::none && c.step(0, 11000 + kFallMs) == C::none);
    assert(c.step(9, 20000) == C::fall);
    // Hidden before SB removes her. Her body goes before the fall's show (2 s) lets go of its last pose.
    assert(kFallMs + kCoverMs < uint64_t(kTachyBody * 1000) && kTachyBody < 2);
    for (const char *p : kCoverAssets)
      assert(sbo::keep::path_ok(p));
    for (const char *p : kFallAssets)
      assert(sbo::keep::path_ok(p));
  }
  { // the cover's clock stands still while the world does
    Clock k;
    assert(k.at(1000, false) == 1000 && k.at(1016, false) == 1016);
    assert(k.at(1032, true) == 1016 && k.at(61032, true) == 1016); // a minute in photo mode
    assert(k.at(61048, false) == 1032);
    Clock p;
    assert(p.at(5000, true) == 5000 && p.at(5016, true) == 5000); // its first frame in a pause
  }
  { // bosses held at a floor that only the story ends (numbers read in game)
    std::vector<int32_t> on;
    const auto row = [&](int32_t id, float hp, float floor, float max) {
      return phase_row(id, hp, floor, max, [&](int32_t r) { return std::find(on.begin(), on.end(), r) != on.end(); });
    };
    constexpr int32_t providence = 985040120, raven = 985040119, scarlet = 985040122, mann = 205901000;
    const float max = 6264855;
    assert(row(providence, 1879456, 1879456, max) == kFloorDispel);
    assert(row(providence, 1000000, 1879456, max) == kFloorDispel); // the floor again in its last phase
    assert(!row(providence, 1942105, 1942105, max)); // 31 %: SB's own explosion ends that one
    assert(!row(providence, 4385398, 4385398, max)); // 70 %: its phase 2
    assert(!row(providence, 2000000, 1879456, max)); // not down to it yet
    assert(!row(providence, 1879456, 0, max) && !row(providence, 0, 1879456, max) && !row(providence, 0, 0, 0));
    assert(!row(kTachy, 1879456, 1879456, max));
    assert(row(raven, 247967, 247968, 1239840) == 5053001); // M_Raven_PhaseChange
    assert(row(mann, 328410, 328410, 1313640) == 5901018);  // M_Mann_PhaseChange
    assert(row(scarlet, 203687, 203688, 1018440) == 5961992); // M_Scarlet_PhaseChangeStart
    on = {5053001, 5901018, 5961992}; // each runs already
    assert(!row(raven, 247967, 247968, 1239840) && !row(mann, 328410, 328410, 1313640) &&
           !row(scarlet, 203687, 203688, 1018440));
    on = {5961001}; // Scarlet in phase 2, at that phase's floor
    assert(row(scarlet, 50921, 50922, 1018440) == kFloorDispel);
    assert(!row(scarlet, 203687, 203688, 1018440)); // phase 2 begun, the floor before it not gone yet
    on = {};
    assert(row(scarlet, 50921, 50922, 1018440) == 5961992); // she never got to phase 2
    constexpr int32_t unidentified = 985040118;
    on = {5042001}; // the Unidentified Naytiba in phase 2, at that phase's floor
    assert(row(unidentified, 462671, 462672, 1156680) == 5042002);
    assert(!row(unidentified, 781269, 462672, 1156680));
    on = {5042003}; // in its flight: the floor is 41 %
    assert(!row(unidentified, 474238, 474239, 1156680));
    on = {5042001, 5042002};
    assert(!row(unidentified, 462671, 462672, 1156680));
    on = {kImmortal, 5901018};
    assert(row(mann, 1, 0, 1313640) == kImmortalEnd && row(45050001, 1, 0, 900000) == kImmortalEnd);
    assert(!row(mann, 2, 0, 1313640) && !row(mann, 0, 0, 1313640));
    on = {5901018};
    assert(!row(mann, 1, 0, 1313640)); // not immortal: the next hit kills
    assert(floor_row(1001300) && floor_row(1001322) && !floor_row(kFloorDispel) && !floor_row(1001299));
  }
  { // the RavenBeast's orbs fly to the place it fired them at: put back far from it, it waits for them for good
    Orbs o;
    const float arena[2] = {-10351, 12922}, near[2] = {-10351, 12022}, spot[2] = {14249, 12922};
    assert(!o.missed(false, arena) && !o.missed(false, spot)); // no orbs out: it may go where it wants
    assert(!o.missed(true, arena) && !o.missed(true, arena) && !o.missed(true, near));
    assert(o.missed(true, spot) && o.missed(true, spot)); // again each turn until the row ends
    assert(!o.missed(false, spot) && !o.missed(true, spot)); // the next time, fired at the spot itself
  }
  { // a fight's two log lines: the numbers at the raise, then the last ones with the seconds
    Fight f;
    assert(f.over("killed", 500) == ""); // no first line: no last one
    assert(f.up(7, 3, 5500.4f, 320, 0, 1000) ==
           "raid boss 7 up: raid tier 3, MaxHP 5500, attack 320 (stat 26), EVE's MaxHP unread");
    assert(f.up(7, 3, 5500, 320, 4200, 1016) == "" && f.up(7, 3, 5500, 400, 0, 1032) == "");
    assert(f.over("killed", 85999) ==
           "raid boss 7 killed after 84 s: MaxHP 5500, attack 400 (stat 26), EVE's MaxHP 4200");
    assert(f.over("killed", 86000) == ""); // once
    assert(f.up(8, 1, 10, 1, 0, 90000).find("raid boss 8 up: raid tier 1, ") == 0); // the next boss: EVE read anew
    assert(f.over("gone (drop)", 90500) ==
           "raid boss 8 gone (drop) after 0 s: MaxHP 10, attack 1 (stat 26), EVE's MaxHP unread");
  }

  std::puts("raid_test: ok");
  return 0;
}
