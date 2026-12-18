// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/acts/acts.h on fake slots (DESIGN 6.4 to 6.6, 16): a new play is one record, a torn read none, the stop
// and the jumps their fixed ids, the loop and hold bits, an unknown name counted and logged once, the newest record
// within a presence, same-frame pairs, a show replacing its clip's record, a second key of a recorded show, the age
// saturated, aseq wrapping, the last five records kept for the presence (wire 6); the anim byte's priority and the
// native state bits; the lean and roll bytes; the float property walk on fake memory; the sword's real place for the
// probe (#240).
#include "online/mmo/acts/acts.h"

#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <string_view>
#include <vector>

using namespace sbo::mmo::acts;

namespace {
// FName index n names kNames[n].
constexpr const char *kNames[] = {"", "A", "B", "Loop", "Zed"};
bool fake_name(int32_t index, int32_t, char *out, size_t cap, size_t &len) {
  if (index <= 0 || index >= 5 || std::strlen(kNames[index]) >= cap)
    return false;
  len = std::strlen(kNames[index]);
  std::memcpy(out, kNames[index], len);
  return true;
}
uint16_t fake_clip(std::string_view name) {
  return name == "A" ? 100 : name == "B" ? 200 : name == "Loop" ? 300 : 0;
}
// Show 600 starts with clip 100; show 601 with clip 200.
const sbo::mmo::bodies::ShowRow kRows[] = {{"ShowA", 600, 0, 0, 100}, {"ShowB", 601, 0, 0, 200}};
const sbo::mmo::bodies::ShowRow *fake_row(uint16_t id) {
  return id == 600 ? &kRows[0] : id == 601 ? &kRows[1] : nullptr;
}
Watch make() { return Watch(fake_name, fake_clip, fake_row); }
// Fake game memory for float_offset: 0x1000 bytes from 0x10000, every read outside refused.
struct FakeMem {
  std::vector<uint8_t> bytes = std::vector<uint8_t>(0x1000);
  template <class T> void put(uint64_t a, T v) { std::memcpy(&bytes[a - 0x10000], &v, sizeof v); }
  bool read(uint64_t a, void *out, size_t n) const {
    if (a < 0x10000 || a + n > 0x11000)
      return false;
    std::memcpy(out, &bytes[a - 0x10000], n);
    return true;
  }
  // A field at f: its field class fc, next field, name index (number 0) and offset.
  void field(uint64_t f, uint64_t fc, uint64_t next, uint32_t name, int32_t offset) {
    put(f + 0x08, fc), put(f + 0x20, next), put(f + 0x28, name), put<uint32_t>(f + 0x2c, 0), put(f + 0x4c, offset);
  }
};
// The show names of the gun filter's case: index 7 SB's NIKKE shot show, 8 another show; the reads counted.
int gun_reads = 0;
bool gun_name(int32_t index, int32_t, char *out, size_t cap, size_t &len) {
  ++gun_reads;
  const char *n = index == 7 ? "P_Eve_GunNikke_ShootSlug1" : index == 8 ? "P_Eve_Sword_Normal_Attack1" : nullptr;
  if (!n || std::strlen(n) >= cap)
    return false;
  len = std::strlen(n);
  std::memcpy(out, n, len);
  return true;
}
// The sword's socket names of the probe's case: index 20 the hand socket as the pak writes it (`Weapon`), 21 the hair
// socket, 22 another one; the reads counted.
int socket_reads = 0;
bool socket_name(int32_t index, int32_t, char *out, size_t cap, size_t &len) {
  ++socket_reads;
  const char *n = index == 20 ? "Weapon" : index == 21 ? "SC_SwordingPoint" : index == 22 ? "Bip001-Head" : nullptr;
  if (!n || std::strlen(n) >= cap)
    return false;
  len = std::strlen(n);
  std::memcpy(out, n, len);
  return true;
}
Slot play(uint8_t guid, int32_t name) {
  Slot s;
  s.playing = true;
  s.guid_a[0] = s.guid_b[0] = guid;
  s.name_index = name;
  s.weight = 1;
  return s;
}
FrameIn at(uint64_t us, uint8_t count = 1) {
  FrameIn f;
  f.now_us = us;
  f.count = count;
  return f;
}
} // namespace

int main() {
  { // new_guid_one_record
    Watch w = make();
    FrameIn f = at(1000, 3);
    f.slots[2] = play(7, 1);
    w.frame(f);
    Act a = w.newest(1000);
    assert(a.aseq == 1 && a.action == 100 && (a.arg & kArgSlot) == 2 && w.counters().records == 1);
    f.now_us = 20000; // The same play the next frame: nothing new.
    w.frame(f);
    assert(w.counters().records == 1);
  }
  { // torn_read_none
    Watch w = make();
    FrameIn f = at(1000);
    f.slots[0] = play(7, 1);
    f.slots[0].guid_b[0] = 8;
    w.frame(f);
    assert(w.counters().records == 0 && w.counters().tears == 1);
    f.slots[0].guid_b[0] = 7; // Read whole the next frame: its record now.
    f.now_us = 20000;
    w.frame(f);
    assert(w.counters().records == 1);
  }
  { // stop_gives_zero
    Watch w = make();
    FrameIn f = at(1000);
    f.slots[0] = play(7, 1);
    w.frame(f);
    f.slots[0].playing = false;
    f.now_us = 50000;
    w.frame(f);
    Act a = w.newest(50000);
    assert(a.aseq == 2 && a.action == 0 && w.counters().records == 2);
    f.now_us = 90000; // Still stopped: no second zero.
    w.frame(f);
    assert(w.counters().records == 2);
    // Weight 0 while the byte stays set: back to locomotion after 100 ms only.
    Watch v = make();
    FrameIn g = at(1000);
    g.slots[0] = play(9, 2);
    v.frame(g);
    g.slots[0].weight = 0;
    g.now_us = 20000;
    v.frame(g);
    g.now_us = 110000;
    v.frame(g);
    assert(v.counters().records == 1);
    g.now_us = 121000;
    v.frame(g);
    assert(v.counters().records == 2 && v.newest(121000).action == 0);
  }
  { // stopped_slot_forgets_weight_zero: a slot that blended out to weight 0, then stopped, starts its next play at
    // weight 0; that play is not a stop until its own 100 ms at weight 0.
    Watch w = make();
    FrameIn f = at(1000);
    f.slots[0] = play(7, 1);
    w.frame(f);
    f.slots[0].weight = 0, f.now_us = 20000;
    w.frame(f);
    f.slots[0].playing = false, f.now_us = 40000; // Stopped: the zero record.
    w.frame(f);
    assert(w.counters().records == 2);
    f.slots[0] = play(8, 2), f.slots[0].weight = 0, f.now_us = 1000000;
    w.frame(f);
    f.now_us = 1016000;
    w.frame(f);
    assert(w.counters().records == 3 && w.newest(1016000).action == 200);
    f.now_us = 1101000;
    w.frame(f);
    assert(w.counters().records == 4 && w.newest(1101000).action == 0);
  }
  { // jump_counts
    Watch w = make();
    FrameIn f = at(1000);
    w.frame(f);
    f.jumps = 1, f.now_us = 200000;
    w.frame(f);
    assert(w.newest(200000).action == kJump && w.counters().records == 1);
    f.jumps = 2, f.now_us = 400000;
    w.frame(f);
    assert(w.newest(400000).action == kDoubleJump && w.counters().records == 2);
    f.jumps = 0, f.now_us = 600000; // Landing: no record.
    w.frame(f);
    assert(w.counters().records == 2);
  }
  { // loop_and_hold_bits
    Watch w = make();
    FrameIn f = at(1000, 2);
    f.slots[0] = play(1, 3);
    f.slots[0].marker = -1.0f;
    w.frame(f);
    assert((w.newest(1000).arg & (kArgLoop | kArgHold)) == kArgLoop);
    f.slots[1] = play(2, 1);
    f.slots[1].marker = -1.0f, f.slots[1].hold = true, f.now_us = 300000;
    w.frame(f);
    assert((w.newest(300000).arg & (kArgLoop | kArgHold)) == kArgHold && (w.newest(300000).arg & kArgSlot) == 1);
  }
  { // unknown_name_counter
    Watch w = make();
    FrameIn f = at(1000);
    f.slots[0] = play(1, 4);
    w.frame(f);
    int32_t index = 0, number = 0;
    assert(w.counters().records == 0 && w.counters().unknown == 1 && w.take_unknown(index, number) && index == 4);
    f.slots[0] = play(2, 4), f.now_us = 300000; // A second play of the same name: counted, not logged again.
    w.frame(f);
    assert(w.counters().unknown == 2 && !w.take_unknown(index, number));
  }
  { // newest_within_presence
    Watch w = make();
    FrameIn f = at(1000, 2);
    f.slots[0] = play(1, 1);
    w.frame(f);
    f.slots[1] = play(2, 2), f.now_us = 41000;
    w.frame(f);
    assert(w.newest(41000).action == 200 && w.counters().superseded == 1 && w.counters().same_frame_pairs == 0);
  }
  { // recent_five (wire 6, #233): after 7 records the last 5, newest first, with the times they were made; a show
    // paired to its clip rewrites the newest only.
    Watch w = make();
    FrameIn f = at(0);
    for (int i = 1; i <= 7; ++i) {
      f.slots[0] = play(uint8_t(i), 1), f.now_us = uint64_t(i) * 200000;
      w.frame(f);
    }
    for (size_t i = 0; i < kPrevActs + 1; ++i)
      assert(w.recent()[i].aseq == 7 - i && w.recent()[i].action == 100 && w.recent_us()[i] == (7 - i) * 200000);
    w.show(1'450'000, 600, 0); // Show 600 starts with clip 100, 50 ms after its record.
    assert(w.recent()[0].aseq == 7 && w.recent()[0].action == 600 && (w.recent()[0].arg & kArgShow));
    assert(w.recent()[1].action == 100 && !(w.recent()[1].arg & kArgShow) && w.newest(1'450'000).action == 600);
    // Fewer than five: the others stay none (seen 0).
    Watch v = make();
    FrameIn g = at(5000);
    g.slots[0] = play(1, 2);
    v.frame(g);
    assert(v.recent()[0].aseq == 1 && v.recent()[0].action == 200 && v.recent_us()[0] == 5000);
    assert(v.recent_us()[1] == 0 && v.recent()[1].action == 0);
  }
  { // lean_byte (#234): her wall slide value x 127, 0 within SB's 0.01 of 0 or when not finite, clamped to +-127.
    assert(lean_byte(0.2f) == 25 && lean_byte(-0.2f) == -25 && lean_byte(0.009f) == 0 && lean_byte(-0.01f) == 0);
    assert(lean_byte(0.011f) == 1 && lean_byte(-1.5f) == -127 && lean_byte(1.0f) == 127);
    assert(lean_byte(std::nanf("")) == 0 && lean_byte(INFINITY) == 0 && lean_byte(-INFINITY) == 0);
  }
  { // roll_byte (#234): her MoveInputDirectionAngle x 4 rounded, clamped to +-120 (the Roll space's -30..30), 0 when
    // not finite.
    assert(roll_byte(30.f) == 120 && roll_byte(-7.3f) == -29 && roll_byte(45.f) == 120 && roll_byte(-30.f) == -120);
    assert(roll_byte(0.1f) == 0 && roll_byte(1e30f) == 120 && roll_byte(-1e30f) == -120 && roll_byte(0.f) == 0);
    assert(roll_byte(std::nanf("")) == 0 && roll_byte(INFINITY) == 0 && roll_byte(-INFINITY) == 0);
  }
  { // float_offset: the class's own fields in order, the first float field of that name gives its offset. An int
    // field of the name, a float field of another name, a missing name, a broken chain and a looping chain give 0.
    FakeMem m;
    const uint64_t cls = 0x10000, int_class = 0x10800, float_class = 0x10840;
    m.put<uint64_t>(int_class + 0x10, 0x1008081), m.put<uint64_t>(float_class + 0x10, 0x1008101 | 0x8000);
    m.put<uint64_t>(cls + 0x50, 0x10100);
    m.field(0x10100, int_class, 0x10200, 3, 0x300);   // int "Loop".
    m.field(0x10200, float_class, 0x10300, 2, 0x304); // float "B".
    m.field(0x10300, float_class, 0, 3, 0x2f8);       // float "Loop".
    const auto read = [&m](uint64_t a, void *out, size_t n) { return m.read(a, out, n); };
    assert(float_offset(read, fake_name, cls, "Loop") == 0x2f8 && float_offset(read, fake_name, cls, "B") == 0x304);
    assert(float_offset(read, fake_name, cls, "A") == 0 && float_offset(read, fake_name, cls, "Zed") == 0);
    m.put<uint64_t>(0x10200 + 0x20, 0x20000); // The chain leaves the readable memory: 0.
    assert(float_offset(read, fake_name, cls, "Loop") == 0 && float_offset(read, fake_name, cls, "B") == 0x304);
    m.put<uint64_t>(0x10200 + 0x20, 0x10100); // A loop: the walk stops after kMaxFields fields.
    assert(float_offset(read, fake_name, cls, "Loop") == 0);
    assert(float_offset(read, fake_name, 0x20000, "B") == 0); // No class.
  }
  { // same_frame_pair_counted
    Watch w = make();
    FrameIn f = at(1000, 2);
    f.slots[0] = play(1, 1), f.slots[1] = play(2, 2);
    w.frame(f);
    assert(w.counters().records == 2 && w.counters().same_frame_pairs == 1 && w.newest(1000).action == 200);
  }
  { // show_replaces_clip: the show before the frame, then after it.
    Watch w = make();
    w.show(1000, 600, 0);
    FrameIn f = at(1000);
    f.slots[0] = play(1, 1);
    w.frame(f);
    Act a = w.newest(1000);
    assert(w.counters().records == 1 && a.action == 600 && (a.arg & kArgShow) && w.counters().shows == 1);
    Watch v = make();
    FrameIn g = at(1000);
    g.slots[0] = play(1, 2);
    v.frame(g);
    v.show(1000, 601, 0);
    a = v.newest(1000);
    assert(v.counters().records == 1 && a.aseq == 1 && a.action == 601 && (a.arg & kArgShow));
    // A show whose clip never comes: its own record once 100 ms passed.
    Watch u = make();
    u.show(1000, 601, 3);
    FrameIn h = at(1000);
    u.frame(h);
    assert(u.counters().records == 0);
    h.now_us = 102000;
    u.frame(h);
    assert(u.counters().records == 1 && u.newest(102000).action == 601 && (u.newest(102000).arg & kArgShow));
  }
  { // same_show_second_key_not_new
    Watch w = make();
    w.show(1000, 600, 0);
    FrameIn f = at(1000);
    f.slots[0] = play(1, 1);
    w.frame(f);
    w.show(150000, 600, 1); // A second anim key of the same show.
    f.now_us = 300000;
    w.frame(f);
    assert(w.counters().records == 1 && w.counters().shows == 1);
  }
  { // ago_saturates
    Watch w = make();
    FrameIn f = at(1000);
    f.slots[0] = play(1, 1);
    w.frame(f);
    assert(w.newest(1000 + 250000).ago_ms == 250 && w.newest(1000 + 70'000'000).ago_ms == 65535);
  }
  { // aseq_wraps
    Watch w = make();
    FrameIn f = at(0);
    for (int i = 1; i <= 256; ++i) {
      f.slots[0] = play(uint8_t(i % 2 ? 1 : 2), 1); // A new GUID each frame.
      f.now_us = uint64_t(i) * 200000;
      w.frame(f);
    }
    assert(w.counters().records == 256 && w.newest(f.now_us).aseq == 0);
  }
  { // anim_byte_priority
    const auto only = [](int which) {
      Flags f{};
      bool *b[] = {&f.interaction, &f.glide, &f.swim, &f.climb, &f.air, &f.aim, &f.lock_on};
      for (int i = which; i < 7; ++i) // Every flag of a lower priority is set too.
        *b[i] = true;
      return f;
    };
    assert(anim_byte(only(0)) == kModeInteraction && anim_byte(only(1)) == kModeGlide &&
           anim_byte(only(2)) == kModeSwim && anim_byte(only(3)) == kModeClimb && anim_byte(only(4)) == kModeAir &&
           anim_byte(only(5)) == kModeAim && anim_byte(only(6)) == kModeLockOn && anim_byte(Flags{}) == kModeGround);
    Flags s{};
    s.sprint = true;
    assert(anim_byte(s) == 0x10);
    s.rifle = true, s.aim = true;
    assert(anim_byte(s) == (0x30 | kModeAim));
  }
  { // state_bits_native
    assert(state_bits(Flags{}, false, false, false) == 0);
    assert(state_bits(Flags{}, true, false, false) == 1 && state_bits(Flags{}, false, true, false) == 2 &&
           state_bits(Flags{}, false, false, true) == 0x10 && state_bits(Flags{}, true, true, true) == 0x13);
  }
  { // gun_stance_drops_shoot_show: with the stance on, SB's NIKKE shot show is dropped (the gunshot record sends it),
    // by its FName pair once learnt; another show, another number or the stance off pass.
    GunShowFilter g(gun_name);
    assert(!g.drops(false, 7, 0) && gun_reads == 0); // Stance off: no name read, nothing dropped.
    assert(!g.drops(true, 8, 0));
    assert(g.drops(true, 7, 0));
    const int reads = gun_reads;
    assert(g.drops(true, 7, 0) && gun_reads == reads); // Learnt: a pair compare, no name read.
    assert(!g.drops(true, 7, 1) && !g.drops(true, 8, 0) && gun_reads == reads);
    assert(!g.drops(false, 7, 0));
  }
  { // sword_in_hand: the sword component on her Mesh at the hand socket; another socket, another number, another
    // parent or no component (parent 0) is not in hand.
    const uint64_t mesh = 0x7000;
    const NamePair weapon{20, 0}, hair{21, 0};
    assert(sword_in_hand(mesh, mesh, weapon, weapon));
    assert(!sword_in_hand(mesh, mesh, hair, weapon));
    assert(!sword_in_hand(mesh, mesh, NamePair{20, 1}, weapon));
    assert(!sword_in_hand(0x8000, mesh, weapon, weapon));
    assert(!sword_in_hand(0, mesh, weapon, weapon));
    assert(!sword_in_hand(0, 0, weapon, weapon)); // Detached while her Mesh reads 0: not in hand either.
    assert(!sword_in_hand(0, 0, NamePair{}, NamePair{})); // Nothing read, nothing learnt.
    assert(!sword_in_hand(mesh, mesh, NamePair{}, NamePair{})); // On her Mesh with no socket (None) before learning.
  }
  { // sword_probe_lines: a line at the first frame, then at each change of the sword's place or of battle mode; the
    // two socket names learnt from their text without case (measured `weapon`, pak `Weapon`), each pair read once.
    SwordProbe p(socket_name);
    const uint64_t mesh = 0x7000;
    // On her Mesh with no socket (None) before any pair is learnt: neither hand nor hair. None's text is not read.
    SwordProbe none(socket_name);
    const int none_reads = socket_reads;
    assert(none.frame(mesh, mesh, NamePair{}, false) && none.at() == SwordAt::other && socket_reads == none_reads);
    assert(p.frame(mesh, mesh, NamePair{21, 0}, false) && p.at() == SwordAt::hair && !p.battle());
    assert(!p.frame(mesh, mesh, NamePair{21, 0}, false)); // No change: no line.
    const int reads = socket_reads;
    assert(p.frame(mesh, mesh, NamePair{21, 0}, true) && p.at() == SwordAt::hair && p.battle()); // Battle mode alone.
    assert(p.frame(mesh, mesh, NamePair{20, 0}, true) && p.at() == SwordAt::hand);
    assert(!p.frame(mesh, mesh, NamePair{20, 0}, true));
    assert(p.frame(mesh, mesh, NamePair{21, 0}, false) && p.at() == SwordAt::hair);
    assert(p.frame(mesh, mesh, NamePair{22, 0}, false) && p.at() == SwordAt::other); // Another socket.
    assert(!p.frame(mesh, mesh, NamePair{22, 0}, false));
    assert(p.frame(mesh, mesh, NamePair{20, 0}, false) && p.at() == SwordAt::hand); // In hand out of battle mode.
    assert(p.frame(mesh, mesh, NamePair{22, 0}, false) && p.at() == SwordAt::other); // Back on the other socket.
    assert(socket_reads == reads + 2); // `Weapon` and the other socket's text read once each.
    assert(p.frame(mesh, mesh, NamePair{20, 0}, false) && p.at() == SwordAt::hand);
    assert(p.frame(0x8000, mesh, NamePair{20, 0}, false) && p.at() == SwordAt::other); // Another parent.
    assert(p.frame(mesh, mesh, NamePair{21, 0}, false) && p.at() == SwordAt::hair);
    assert(p.frame(0x8000, mesh, NamePair{21, 0}, false) && p.at() == SwordAt::other); // Another parent's hair socket.
    assert(p.frame(mesh, mesh, NamePair{21, 0}, false) && p.at() == SwordAt::hair);
    assert(p.frame(0, mesh, NamePair{}, false) && p.at() == SwordAt::other); // No component.
    assert(!p.frame(0, mesh, NamePair{}, false));
    p.forget(); // The probe went off: its next frame says the place again.
    assert(p.frame(0, mesh, NamePair{}, false));
    assert(std::string_view(sword_word(SwordAt::hand)) == "hand" &&
           std::string_view(sword_word(SwordAt::hair)) == "hair" &&
           std::string_view(sword_word(SwordAt::other)) == "other");
  }
  std::puts("mmo_acts_test ok");
}
