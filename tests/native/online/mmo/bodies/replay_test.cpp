// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/bodies/replay.h on fake tables: an early move waits, a late one starts inside its clip, a clip started
// past its length is skipped unless it loops or holds, 16 plays a frame, an unresolved id asked of Lua, the newest aseq
// rule with its wrap, a rebuild that keeps the aseq, saturated and future times, a dropped slot, a show's anim keys at
// their times and id 0 back to locomotion; wire 6's history (#233): a waiting play is never cancelled by a newer
// record, the older records a jump skipped play oldest first at their own times, plays of one frame leave in aseq
// order, a newer record cuts only a show's later keys that start after it, a record never starts before the slot's
// last one, a show with keys but no anim key gets one keys play in that order. The realm AnimBP's side: a sender slot
// listed upper goes to UpperSlot, a jump sets JumpKind for a pulse and plays no montage, a stop blends out in 150 ms, a
// loop plays until the next record, the AnimBP's variables from a body slot, a body counted once in abp_set and
// abp_wait.
#include "online/mmo/bodies/replay.h"

#include <cassert>
#include <cstdio>

using namespace sbo::mmo::bodies;
using sbo::mmo::acts::Act;

namespace {
constexpr uint16_t kClip = 100, kLong = 101, kShow = 200, kKeysShow = 201, kEmpty = 202;
uint32_t fake_len(uint16_t id) { return id == kClip ? 500 : id == kLong ? 10000 : 0; }
const ShowKey kKeys[] = {
    {1, 0, 0, 0, kClip, 0, 0, 0, 0, 1, 1, 1, {0, 0, 0}, {0, 0, 0}},
    {2, 100, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, {0, 0, 0}, {0, 0, 0}}, // A sound key: no play.
    {1, 300, 0, 0, kLong, 0, 0, 0, 0, 1, 1, 1, {0, 0, 0}, {0, 0, 0}},
    {2, 50, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, {0, 0, 0}, {0, 0, 0}}, // kKeysShow's only key, a sound.
};
const ShowRow kRow = {"Fake_Show", kShow, 0, 3, kClip};
const ShowRow kKeysRow = {"Fake_Keys", kKeysShow, 3, 1, 0}; // Keys but no anim key (as Eve_FoldSword).
const ShowRow kEmptyRow = {"Fake_Empty", kEmpty, 0, 0, 0};  // No key at all (as shows 325 and 401).
const ShowRow *fake_show(uint16_t id) {
  return id == kShow ? &kRow : id == kKeysShow ? &kKeysRow : id == kEmpty ? &kEmptyRow : nullptr;
}
Replay fresh() {
  Replay r(ReplayTables{fake_len, fake_show, kKeys});
  r.resolve(kClip, true);
  r.resolve(kLong, true);
  return r;
}
Act act(uint8_t aseq, uint16_t action, uint16_t ago_ms, uint8_t arg = 0) {
  Act a;
  a.aseq = aseq, a.action = action, a.ago_ms = ago_ms, a.arg = arg;
  return a;
}
constexpr uint64_t T = 10'000'000; // now
constexpr uint32_t D = 120'000;
} // namespace

int main() {
  Play out[32];
  { // wait_when_early: e 40, D 120: due at +80 ms, start 0
    Replay r = fresh();
    r.on_record(1, act(1, kClip, 40), T, 0, 0, T, D);
    assert(r.due(T + 79'000, out, 32) == 0);
    assert(r.due(T + 80'000, out, 32) == 1 && out[0].start_ms == 0 && out[0].action == kClip && out[0].slot == 1);
  }
  { // late_starts_inside: e 200, D 120: start 80
    Replay r = fresh();
    r.on_record(1, act(1, kLong, 200), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 1 && out[0].start_ms == 80 && r.late_ms() == 80);
  }
  { // e counts the age ticks, the half rtt and the wait since arrival: 10 + 4 x 5 + 30 + 60 = 120
    Replay r = fresh();
    r.on_record(1, act(1, kLong, 10), T - 60'000, 5, 30, T, D);
    assert(r.due(T, out, 32) == 1 && out[0].start_ms == 0);
  }
  { // skip_past_length: clip 500 ms, start 400
    Replay r = fresh();
    r.on_record(1, act(1, kClip, 520), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 0 && r.skipped() == 1);
  }
  { // loop_and_hold_never_skipped
    Replay r = fresh();
    r.on_record(1, act(1, kClip, 520, sbo::mmo::acts::kArgLoop), T, 0, 0, T, D);
    r.on_record(2, act(1, kClip, 520, sbo::mmo::acts::kArgHold), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 2 && r.skipped() == 0);
  }
  { // sixteen_a_frame: 20 due, 16 then 4 the next frame with start grown
    Replay r = fresh();
    for (uint8_t s = 0; s < 20; ++s)
      r.on_record(s, act(1, kLong, 120), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 16);
    assert(r.due(T + 33'000, out, 32) == 4 && out[0].start_ms == 33);
  }
  { // unresolved_asks
    Replay r = fresh();
    r.on_record(1, act(1, 300, 120), T, 0, 0, T, D);
    assert(r.needs(300));
    assert(r.due(T, out, 32) == 0 && r.needs(300)); // Stays on locomotion.
    uint16_t ids[16];
    assert(r.need(ids, 16) == 1 && ids[0] == 300);
    r.resolve(300, true);
    assert(!r.needs(300));
  }
  { // older_aseq_ignored
    Replay r = fresh();
    assert(r.on_record(1, act(10, kLong, 120), T, 0, 0, T, D));
    assert(r.due(T, out, 32) == 1);
    assert(!r.on_record(1, act(10, kLong, 120), T, 0, 0, T, D)); // The same one again (each frame's table copy).
    assert(!r.on_record(1, act(9, kLong, 120), T, 0, 0, T, D));
    assert(!r.on_record(1, act(140, kLong, 120), T, 0, 0, T, D)); // 130 ahead: behind.
    assert(r.due(T, out, 32) == 0);
  }
  { // wrap_newer: aseq 250 then 3 is newer, the jump of 9 counted as a gap of 8
    Replay r = fresh();
    r.on_record(1, act(250, kLong, 120), T, 0, 0, T, D);
    r.due(T, out, 32);
    r.on_record(1, act(3, kLong, 120), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 1 && r.gaps() == 8);
  }
  { // rebuild_keeps_aseq: no drop on a look change, the same aseq again plays nothing
    Replay r = fresh();
    r.on_record(1, act(5, kLong, 120), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 1);
    r.on_record(1, act(5, kLong, 120), T, 0, 0, T + 500'000, D);
    assert(r.due(T + 500'000, out, 32) == 0);
    r.drop(1); // Another player in the slot: the same aseq is new again.
    r.on_record(1, act(5, kLong, 120), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 1);
  }
  { // saturated_elapsed_skips: ago 65535, age 255, no overflow
    Replay r = fresh();
    r.on_record(1, act(1, kLong, 65535), T, 255, 65535, T, D);
    assert(r.due(T, out, 32) == 0 && r.skipped() == 1);
    r.on_record(2, act(1, kLong, 65535, sbo::mmo::acts::kArgLoop), T, 255, 65535, T, D);
    assert(r.due(T, out, 32) == 1 && out[0].start_ms == 65535 + 1020 + 65535 - 120);
  }
  { // negative_never_scheduled: arrival in the future after a clock step
    Replay r = fresh();
    r.on_record(1, act(1, kLong, 0), T + 5'000'000, 0, 0, T, D);
    assert(r.due(T + 119'000, out, 32) == 0);
    assert(r.due(T + 120'000, out, 32) == 1 && out[0].at_us >= T && out[0].start_ms == 0);
  }
  { // dead_body_drops_pending
    Replay r = fresh();
    r.on_record(1, act(1, kClip, 0), T, 0, 0, T, D);
    r.on_record(2, act(1, kClip, 0), T, 0, 0, T, D);
    r.drop(1);
    assert(r.due(T + D, out, 32) == 1 && out[0].slot == 2);
  }
  { // show_plays_anim_keys_at_times: anim keys at 0 and 300 ms, the sound key between gives none
    Replay r = fresh();
    r.on_record(1, act(1, kShow, 120, sbo::mmo::acts::kArgShow), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 1 && out[0].action == kClip && out[0].start_ms == 0);
    assert(out[0].show == kShow); // The first anim key's play carries the show: its keys start with it.
    assert(r.due(T + 299'000, out, 32) == 0);
    assert(r.due(T + 300'000, out, 32) == 1 && out[0].action == kLong && out[0].start_ms == 0 && out[0].show == 0);
    r.on_record(2, act(1, kClip, 120), T, 0, 0, T, D); // A clip record carries no show.
    assert(r.due(T, out, 32) == 1 && out[0].show == 0);
  }
  { // lead_us: D - e, below 0 when the move started before now
    assert(Replay::lead_us(act(1, kClip, 40), T, 0, 0, T, D) == 80'000);
    assert(Replay::lead_us(act(1, kClip, 200), T, 0, 0, T, D) == -80'000);
  }
  { // a newer record drops the slot's waiting keys
    Replay r = fresh();
    r.on_record(1, act(1, kShow, 120, sbo::mmo::acts::kArgShow), T, 0, 0, T, D);
    r.due(T, out, 32);
    r.on_record(1, act(2, kClip, 120), T + 100'000, 0, 0, T + 100'000, D);
    assert(r.due(T + 100'000, out, 32) == 1 && out[0].action == kClip);
    assert(r.due(T + 400'000, out, 32) == 0);
  }
  { // a newer record keeps a show's later key that started before it
    Replay r = fresh();
    r.on_record(1, act(1, kShow, 120, sbo::mmo::acts::kArgShow), T, 0, 0, T, D);
    r.due(T, out, 32);
    r.on_record(1, act(2, kClip, 120), T + 400'000, 0, 0, T + 400'000, D); // It starts at +400, the key at +300.
    assert(r.due(T + 300'000, out, 32) == 1 && out[0].action == kLong && out[0].aseq == 1);
    assert(r.due(T + 400'000, out, 32) == 1 && out[0].action == kClip && out[0].aseq == 2);
  }
  { // 2026-12-16: clip A waits 100 ms; 50 ms later clip B arrives, starting 150 ms after A's arrival. Both play, A
    // first (a newer record used to drop A).
    Replay r = fresh();
    assert(r.on_record(1, act(1, kClip, 20), T, 0, 0, T, D) == 1);
    assert(r.on_record(1, act(2, kLong, 20), T + 50'000, 0, 0, T + 50'000, D) == 1);
    assert(r.due(T + 99'000, out, 32) == 0);
    assert(r.due(T + 100'000, out, 32) == 1 && out[0].action == kClip && out[0].aseq == 1 && out[0].start_ms == 0);
    assert(r.due(T + 149'000, out, 32) == 0);
    assert(r.due(T + 150'000, out, 32) == 1 && out[0].action == kLong && out[0].aseq == 2 && out[0].start_ms == 0);
  }
  { // Jitter between two presences (#233 review): A (a loop clip, ago 20) arrives at T, B (ago 60) at T + 30 ms. B's
    // own start (+90) comes before A's (+100): B starts with A, after it, so the body ends on B.
    Replay r = fresh();
    r.on_record(1, act(1, kClip, 20, sbo::mmo::acts::kArgLoop), T, 0, 0, T, D);
    r.on_record(1, act(2, kLong, 60), T + 30'000, 0, 0, T + 30'000, D);
    assert(r.due(T + 99'000, out, 32) == 0);
    assert(r.due(T + 100'000, out, 32) == 2 && out[0].aseq == 1 && out[1].aseq == 2 && out[1].start_ms == 0);
  }
  { // The same when both are late: A started at T - 20 ms. B's own start T - 30 ms moves to T - 20 ms (start 50, not
    // 60).
    Replay r = fresh();
    r.on_record(1, act(1, kLong, 140), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 1 && out[0].aseq == 1 && out[0].start_ms == 20);
    r.on_record(1, act(2, kLong, 180), T + 30'000, 0, 0, T + 30'000, D);
    assert(r.due(T + 30'000, out, 32) == 1 && out[0].aseq == 2 && out[0].start_ms == 50);
    r.drop(1); // A new player in the slot: no floor from the last one.
    r.on_record(1, act(9, kLong, 180), T + 30'000, 0, 0, T + 30'000, D);
    assert(r.due(T + 30'000, out, 32) == 1 && out[0].aseq == 9 && out[0].start_ms == 60);
  }
  { // A show with keys but no anim key (#233 review): one play that starts its keys only (no move, not counted), at its
    // record's start and in aseq order with the slot's other plays. An older show's first clip never starts its keys
    // after a newer show's. A show with no key at all leaves no play.
    Replay r = fresh();
    r.on_record(1, act(1, kShow, 40, sbo::mmo::acts::kArgShow), T, 0, 0, T, D);                       // At +80.
    r.on_record(1, act(2, kKeysShow, 20, sbo::mmo::acts::kArgShow), T + 10'000, 0, 0, T + 10'000, D); // At +110.
    r.on_record(2, act(1, kEmpty, 20, sbo::mmo::acts::kArgShow), T, 0, 0, T, D);
    assert(r.due(T + 80'000, out, 32) == 1 && out[0].show == kShow && !out[0].keys && out[0].action == kClip);
    assert(r.due(T + 109'000, out, 32) == 0);
    assert(r.due(T + 110'000, out, 32) == 1 && out[0].keys && out[0].show == kKeysShow && out[0].aseq == 2);
    assert(r.due(T + 400'000, out, 32) == 0 && r.plays() == 1); // kShow's anim key at +380 started after it: cut.
  }
  { // history: last aseq 2, newest 5 with 4 and 3 older: three plays oldest first at their own times, no gap.
    Replay r = fresh();
    r.on_record(1, act(2, kClip, 120), T, 0, 0, T, D);
    r.due(T, out, 32);
    const Act prev[] = {act(4, kLong, 60), act(3, kClip, 80)};
    assert(r.on_record(1, act(5, kLong, 20), T, 0, 0, T, D, prev, 2) == 3 && r.gaps() == 0);
    assert(r.due(T + 40'000, out, 32) == 1 && out[0].aseq == 3 && out[0].action == kClip);
    assert(r.due(T + 60'000, out, 32) == 1 && out[0].aseq == 4 && out[0].action == kLong);
    assert(r.due(T + 100'000, out, 32) == 1 && out[0].aseq == 5 && out[0].action == kLong);
    // The same newest again with its history (each frame's table copy): nothing.
    assert(r.on_record(1, act(5, kLong, 20), T, 0, 0, T, D, prev, 2) == 0);
  }
  { // A history shorter than the jump: last 2, newest 10 with 9 to 6: five plays, 5 to 3 never seen (3 gaps).
    Replay r = fresh();
    r.on_record(1, act(2, kClip, 120), T, 0, 0, T, D);
    r.due(T, out, 32);
    const Act prev[] = {act(9, kLong, 30), act(8, kLong, 40), act(7, kLong, 50), act(6, kLong, 60)};
    assert(r.on_record(1, act(10, kLong, 20), T, 0, 0, T, D, prev, 4) == 5 && r.gaps() == 3);
    assert(r.due(T + 100'000, out, 32) == 5 && out[0].aseq == 6 && out[4].aseq == 10);
    // Only the records ahead of the slot's: last 10, newest 12 with 11, 10 and 9: one older taken.
    const Act more[] = {act(11, kLong, 30), act(10, kLong, 40), act(9, kLong, 50)};
    assert(r.on_record(1, act(12, kLong, 20), T, 0, 0, T, D, more, 3) == 2 && r.gaps() == 3);
  }
  { // No aseq yet (a first record, after a drop): the newest alone, even with a history.
    Replay r = fresh();
    const Act prev[] = {act(4, kLong, 60), act(3, kLong, 80)};
    assert(r.on_record(1, act(5, kLong, 20), T, 0, 0, T, D, prev, 2) == 1);
    assert(r.due(T + 200'000, out, 32) == 1 && out[0].aseq == 5 && r.gaps() == 0);
  }
  { // Late records due in the same frame leave in aseq order: the newest montage call of a frame is the last one.
    Replay r = fresh();
    r.on_record(1, act(1, kClip, 320), T, 0, 0, T, D); // Made before the three below.
    r.due(T, out, 32);
    const Act prev[] = {act(3, kLong, 250), act(2, kLong, 300)};
    assert(r.on_record(1, act(4, kLong, 200), T, 0, 0, T, D, prev, 2) == 3);
    assert(r.due(T, out, 32) == 3 && out[0].aseq == 2 && out[1].aseq == 3 && out[2].aseq == 4);
    assert(out[0].start_ms == 180 && out[1].start_ms == 130 && out[2].start_ms == 80);
  }
  { // stop_returns_to_locomotion: id 0 is a play of action 0
    Replay r = fresh();
    r.on_record(1, act(1, 0, 120), T, 0, 0, T, D);
    assert(r.due(T, out, 32) == 1 && out[0].action == 0);
  }
  { // slot_map_upper: sender slots 2 and 5 listed upper go to UpperSlot (1), the others to DefaultSlot (0).
    constexpr uint16_t upper = (1u << 2) | (1u << 5);
    assert(montage_slot(2, upper) == 1 && montage_slot(5, upper) == 1);
    assert(montage_slot(0, upper) == 0 && montage_slot(3, upper) == 0 && montage_slot(15, upper) == 0);
    Play p;
    p.action = kClip, p.arg = 5;
    const MontageCall m = montage_for(p, upper);
    assert(m.kind == MontageCall::play && m.slot == 1);
  }
  { // jump_sets_kind: action 1 gives JumpKind 1 and no montage, action 2 JumpKind 2; the pulse ends after 250 ms.
    Play p;
    p.action = 1;
    MontageCall m = montage_for(p);
    assert(m.kind == MontageCall::jump && m.jump_kind == 1);
    p.action = 2;
    m = montage_for(p);
    assert(m.kind == MontageCall::jump && m.jump_kind == 2);
    JumpPulse pulse;
    assert(pulse.at(T) == 0);
    pulse.set(2, T);
    assert(pulse.at(T + 249'000) == 2 && pulse.at(T + 250'000) == 0 && pulse.at(T + 251'000) == 0);
  }
  { // stop_blends_150: action 0 stops every montage with 150 ms of blend.
    Play p;
    p.action = 0;
    const MontageCall m = montage_for(p);
    assert(m.kind == MontageCall::stop && m.blend_out == 0.15f);
  }
  { // A clip: blend in 100 ms, out 150 ms, rate 1, one loop from its start; the loop bit plays until the next record.
    Play p;
    p.action = kClip, p.start_ms = 80, p.arg = 3;
    MontageCall m = montage_for(p);
    assert(m.kind == MontageCall::play && m.slot == 0 && m.blend_in == 0.1f && m.blend_out == 0.15f && m.rate == 1.f);
    assert(m.loops == 1 && m.start_s == 0.08f);
    p.arg = sbo::mmo::acts::kArgLoop;
    m = montage_for(p);
    assert(m.loops == MontageCall::kForever);
    p.arg = sbo::mmo::acts::kArgHold;
    assert(montage_for(p).loops == 1);
  }
  { // vars_from_slot: speed from the ground velocity (capped at 800), direction the sender's lean (her wall slide
    // value, #234), roll the sender's roll / 4 in degrees clamped to -30..30, wallslide a lean other than 0 (SB's
    // IsWallslide), the anim byte's mode, sprint and rifle bits, lock-on for mode 7, battle from state bit 0.
    AnimVars v = anim_vars(300, 400, 0, -29, 0x0001, 0x10 | 1);
    assert(v.speed == 500.f && v.mode == 1 && v.sprint && !v.rifle && !v.lock_on && v.battle);
    assert(v.direction == 0.f && !v.wallslide); // Running sideways in the open: no lean (the velocity gave 0.8).
    assert(v.roll == -7.25f);                   // SB's -7.3 degrees sent as -29.
    v = anim_vars(900, 0, -127, 120, 0, 0x20 | 7);
    assert(v.speed == 800.f && v.mode == 7 && v.lock_on && v.rifle && !v.sprint && !v.battle);
    assert(v.direction == -1.f && v.wallslide && v.roll == 30.f);
    v = anim_vars(0, 500, 25, 0, 0, 0); // Along a wall on her right: SB's value 0.2 sent as 25.
    assert(v.direction == 25.f / 127.f && v.wallslide && v.roll == 0.f);
    v = anim_vars(3, 4, -128, -128, 0, 0); // -128 reads as -1; a roll past 120 stops at -30 degrees.
    assert(v.speed == 5.f && v.direction == -1.f && v.roll == -30.f);
    v = anim_vars(0, 0, 1, 127, 0, 0); // The smallest lean is a wall slide.
    assert(v.wallslide && v.roll == 30.f);
  }
  { // abp_seen_once: 600 frames, written two in three and waiting the third, count 1 in abp_set and 1 in abp_wait;
    // a rebuilt body (a new AbpSeen) counts again.
    AbpSeen seen;
    uint32_t set = 0, wait = 0;
    for (int frame = 0; frame < 600; ++frame) {
      if (frame % 3 && seen.first_set())
        ++set;
      if (frame % 3 == 0 && seen.first_wait())
        ++wait;
    }
    assert(set == 1 && wait == 1);
    seen = AbpSeen();
    assert(seen.first_wait() && !seen.first_wait() && seen.first_set() && !seen.first_set());
  }
  std::puts("online/mmo/bodies replay_test ok");
}
