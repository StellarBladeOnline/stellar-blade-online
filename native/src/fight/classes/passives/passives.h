// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// What the class passives need to know: the triggers' effects that start on EVE, her shield, our rows that run on her,
// the enemies near her and the bosses' HP. passives_worker.inc runs a pass on the worker, through read(address, out, n)
// (ReadProcessMemory, which fails instead of faulting). No game function is called and nothing is written. The offsets
// are game/types.h's and those below (Ghidra, build 26123051). tests/native/fight/classes/passives/passives_test.cpp
// checks this file over a made-up memory.
//
// SB ticks the effects on its logic thread while the worker reads. An effect that ends is taken out of the list and the
// rest moves up (0x141ba7560, 0x141ba9560). So the list is read again after its effects. If it changed, the pass counts
// for nothing. An ended effect goes back to a pool (0x141c83ff0) that clears its ID. The next one that takes its place
// starts at 0 s (0x141bc5160).
#pragma once

#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iterator>
#include <set>
#include <string>
#include <utility>
#include <vector>

#include "fight/classes/wheel/lock.h"
#include "game/types.h"

namespace sbo::class_passives {

// An effect object: the seconds it runs, counted up by its tick (0x141bc5780) once its start delay is over.
constexpr size_t kEffectSeconds = 0x110;
// FSBActor: 0 while SB leaves it out of every target search (0x141c73660), as a body taken off the stage.
constexpr size_t kActive = 0x26a8;

// The events of sbo_tool_burst after a Burst button's 1 to 4. fight/classes/passives/list.lua has the same numbers.
enum Event : int {
  kParry = 5, kDodge, kKill, kHit, kHurt, kBroken, kPotionUsed, kSip, kTumbler, kWind, kBossShare, kBossBroken, kElite
};
// The effects whose start is an event: SB's own (EffectTable) and ours (classes_rows.h).
struct Trigger {
  int32_t id;
  Event event;
};
constexpr Trigger kTriggers[] = {
    {4100071, kParry},      // P_Eve_JustParry
    {4100070, kDodge},      // P_Eve_JustEvade
    {8000056, kPotionUsed}, // Item_HP_Recovery
    {8000055, kSip},        // Item_HP_Recovery_Small
    {8000057, kTumbler},    // Item_HP_RPotion
    {9101003, kWind},       // SBOClass_SecondWindHeal
    {9101301, kKill},       // SBOClass_Killed
    {9101303, kHit},        // SBOClass_Struck
    {9101305, kHurt},       // SBOClass_Hurt
    {9101315, kElite},      // SBOClass_KilledElite
};
// The rows of ours the status line names, but for those that come and go: the markers and what a trigger gives.
constexpr int32_t kRowFirst = 9101000, kRowLast = 9101999;
constexpr int32_t kPassing[] = {9101301, 9101303, 9101305, 9101306, 9101307, 9101308, 9101309, 9101315};
inline bool shown_row(int32_t id) {
  return id >= kRowFirst && id <= kRowLast &&
         std::find(std::begin(kPassing), std::end(kPassing), id) == std::end(kPassing);
}

// The game's own rows on EVE that the status line names for fight/classes/tools/harm.lua: what stuns her, what throws
// her down until she stands again, what blocks her Beta and Burst skills and the grab that holds her.
constexpr int32_t kStates[] = {
    2003000, // HitStun
    2002500, // Getup
    3000300, // Down
    3000301, // DownFaceUp
    3000302, // DownFaceUp_E: she gets up, 3.3 s
    3000303, // DownFaceDown
    3000304, // DownFaceDown_E
    3000318, // KnockDownForwardTumblingReady_Eve
    3000319, // KnockDownForwardTumbling_Eve
    3000321, // KnockDownBackwardTumblingReady_Eve
    3000322, // KnockDownBackwardTumbling_Eve
    3000326, // KnockDownTumblingReady_Eve_EffectArea
    3000327, // KnockDownTumbling_Eve_EffectArea
    3000502, // HitAirForwardEnd_Eve: a throw of less than 1.5 s ends in it
    3000503, // HitAirForwardDown_Eve
    3000506, // HitAirBackwardEnd_Eve
    3000507, // HitAirBackwardDown_Eve
    5901088, // M_Mann_FinishAttack_DownFaceUp
    5901089, // M_Mann_FinishAttack_DownFaceUp_E
    4100001, // BlockEnergySkill
    2006001, // LinkState_PC
    10001,   // P_Eve_Stance_GunGorgon: the rail gun stage against the Demogorgon, 90 s
};
inline bool state_row(int32_t id) { return std::find(std::begin(kStates), std::end(kStates), id) != std::end(kStates); }

// The events on their way from the worker to the game thread, with no lock. The newest 32 stay. A word is the event's
// number of the row (from 0, 24 bits) and the event, so the reader sees a word that was written over meanwhile.
class Events {
public:
  void put(int event) { // The worker's.
    const uint32_t n = head_.load(std::memory_order_relaxed);
    words_[n % kEvents].store(n << 8 | uint32_t(event), std::memory_order_release);
    head_.store(n + 1, std::memory_order_release);
  }
  int take() { // The game thread's: the oldest event left, 0 for none.
    for (const uint32_t head = head_.load(std::memory_order_acquire); tail_ != head;) {
      if (head - tail_ > kEvents)
        tail_ = head - kEvents;
      const uint32_t n = tail_++, word = words_[n % kEvents].load(std::memory_order_acquire);
      if (word >> 8 == (n & 0xffffff))
        return int(word & 0xff);
    }
    return 0;
  }
  void clear() { tail_ = head_.load(std::memory_order_acquire); } // The game thread's.

private:
  static constexpr uint32_t kEvents = 32;
  std::array<std::atomic<uint32_t>, kEvents> words_{};
  std::atomic<uint32_t> head_{0};
  uint32_t tail_ = 0;
};

// One effect that runs on EVE. at: the effect object.
struct Running {
  uint64_t at = 0;
  int32_t id = 0;
  float seconds = 0;
};
// The effects on EVE from pass to pass.
class Instances {
public:
  // now: this pass's effects. follows: the last pass was of the same EVE a moment ago. If not, none counts as new.
  // started(id) for each effect that was not there, or whose place an ended one had.
  template <class F> void pass(const std::vector<Running> &now, bool follows, F &&started) {
    if (follows)
      for (const Running &e : now)
        if (std::none_of(last_.begin(), last_.end(), [&e](const Running &old) {
              return old.at == e.at && old.id == e.id && e.seconds >= old.seconds;
            }))
          started(e.id);
    last_ = now;
  }

private:
  std::vector<Running> last_;
};

// What a pass reads of an FSBActor. at: its place in cm, which its actor tick copies from its capsule.
struct Body {
  float hp = 0, hp_most = 0, shield = 0, shield_most = 0, radius = 0, other = 0, at[3] = {};
  uint8_t type = 0; // ESBActorType.
};
template <class Read> bool read_body(Read &&read, uint64_t fsb, Body &out) {
  constexpr size_t kFrom = fight::kStatBase + 4; // Stat 1.
  uint8_t b[fight::kLocation + 12 - kFrom];
  if (!read(fsb + kFrom, b, sizeof b))
    return false;
  const auto stat = [&b](size_t type) { return game::get<float>(b, 4 * (type - 1)); }; // ESBActorStatType.
  out.hp = stat(1), out.hp_most = stat(2), out.shield = stat(7), out.shield_most = stat(8);
  out.radius = game::get<float>(b, class_wheel::kRadius - kFrom);
  out.other = game::get<float>(b, class_wheel::kRadiusOther - kFrom);
  out.type = b[fight::kActorType - kFrom];
  for (size_t i = 0; i < 3; ++i)
    out.at[i] = game::get<float>(b, fight::kLocation - kFrom + 4 * i);
  return true;
}

// The bosses within class_wheel::kLockMetres of EVE. The hits of EVE's friends count too. A boss is its GUID and its
// FSBActor: SB counts its GUIDs from 1 again when a world starts and when it ends (0x141c486c0).
class Bosses {
public:
  // boss as this pass read it. event(kBossShare) once it lost 5 % of its max HP since the last time, at most once in
  // 10 s for all bosses: what one loses meanwhile counts then. event(kBossBroken) when its shield is gone.
  template <class F> void see(uint64_t now, uint32_t guid, uint64_t fsb, const Body &boss, F &&event) {
    One *one = nullptr;
    for (One &o : all_) {
      if (o.guid && now - o.seen > kForgetMs)
        o = One();
      if (o.guid == guid || (!o.guid && !one))
        one = &o;
    }
    if (!one)
      return;
    if (one->guid != guid || one->fsb != fsb)
      *one = {guid, fsb, boss.hp, 0, now};
    one->hp = std::max(one->hp, boss.hp);
    if (boss.hp_most > 0 && one->hp - boss.hp >= boss.hp_most * kShare && (!shared_ || now - shared_ >= kShareMs))
      one->hp = boss.hp, shared_ = now, event(kBossShare);
    if (one->shield > 0 && !(boss.shield > 0))
      event(kBossBroken);
    one->shield = boss.shield, one->seen = now;
  }

private:
  static constexpr float kShare = 0.05f;
  static constexpr uint64_t kShareMs = 10000, kForgetMs = 30000;
  struct One {
    uint32_t guid = 0;
    uint64_t fsb = 0;
    float hp = 0, shield = 0; // The HP the next share counts from, the shield as last seen.
    uint64_t seen = 0;
  };
  std::array<One, 8> all_;
  uint64_t shared_ = 0;
};

enum class State : uint8_t { off, idle, on }; // Off after sbo off, idle while Lua does not poll.

// The worker's passes.
class Reader {
public:
  // One pass at now (ms). base: the game image's. event(Event) for each thing that happened since the last pass.
  template <class Read, class F> void pass(uint64_t now, uint64_t base, Read &&read, F &&event) {
    const uint64_t eve = find_eve(base, read);
    if (eve != eve_)
      eve_ = eve, actor_ = 0, read_at_ = 0, next_ = 0; // Nothing of the last EVE is shown for this one.
    Body her;
    if (!eve || !find_actor(now, base, read) || !read_body(read, eve, her) || !read_effects(read))
      return;
    const bool follows = eve == last_eve_ && now - last_ <= kGapMs;
    last_eve_ = eve, last_ = read_at_ = now;
    instances_.pass(list_, follows, [&event](int32_t id) {
      for (const Trigger &t : kTriggers)
        if (t.id == id)
          event(t.event);
    });
    if (follows && shield_ > 0 && !(her.shield > 0) && her.shield_most > 0)
      event(kBroken);
    shield_ = her.shield;
    rows_ = listed(shown_row), states_ = listed(state_row);
    if (now < next_)
      return;
    next_ = now + kAroundMs;
    shield_text_ = whole(her.shield) + "/" + whole(her.shield_most);
    look_around(now, base, read, her, event);
  }

  // sbo-status.txt's line at now: "passive=on shield=<n>/<max> rows=<id,id,...> near=<tenths,...> state=<id,...>", "-"
  // for an empty list. near: the tenths of a metre to the side of each enemy within 15 m, rounded up, nearest first, a
  // b behind a BossMonster. state: those of kStates that run on her.
  std::string line(State state, uint64_t now) const {
    if (state != State::on)
      return state == State::off ? "passive=off" : "passive=-";
    if (!read_at_ || now - read_at_ > kShownMs)
      return "passive=unread";
    return "passive=on shield=" + shield_text_ + " rows=" + rows_ + " near=" + (near_.empty() ? "-" : near_) +
           " state=" + states_;
  }

private:
  // A longer time between two passes is a pause: what started in it is no event. The enemies and the shield's text are
  // read again after kAroundMs. A line older than kShownMs is not shown. The map is walked for EVE once in kFindMs.
  static constexpr uint64_t kGapMs = 1500, kAroundMs = 250, kShownMs = 1000, kFindMs = 1000;
  static constexpr int kNearMetres = 15;
  static constexpr size_t kNearest = 12;

  // The IDs of the effects on EVE for which wanted(id) holds, each once, or "-".
  template <class F> std::string listed(F &&wanted) const {
    std::set<int32_t> ids;
    for (const Running &e : list_)
      if (wanted(e.id))
        ids.insert(e.id);
    std::string out;
    for (const int32_t id : ids)
      out += (out.empty() ? "" : ",") + std::to_string(id);
    return out.empty() ? "-" : out;
  }
  static std::string whole(float x) { // Rounded up, so a sliver of a shield never reads as none.
    return std::to_string(x > 0 && x < 1e9f ? static_cast<long long>(std::ceil(x)) : 0);
  }
  // EVE's FSBActor as fight::vitals (game/types.h) finds it: the actor manager's local player, with its player flag.
  template <class Read> static uint64_t find_eve(uint64_t base, Read &&read) {
    uint64_t world = 0, manager = 0, fsb = 0;
    uint8_t slot[fight::kLocalIndex + 4 - fight::kActorArray], player = 0;
    if (!read(base + (game::kGlobalsBlock + fight::kWorldAt - game::kImageBase), &world, sizeof world) ||
        !game::plausible(world) || !read(world + fight::kManager, &manager, sizeof manager) ||
        !game::plausible(manager) || !read(manager + fight::kActorArray, slot, sizeof slot))
      return 0;
    const uint64_t array = game::get<uint64_t>(slot, 0);
    const int32_t count = game::get<int32_t>(slot, fight::kActorCount - fight::kActorArray),
                  index = game::get<int32_t>(slot, fight::kLocalIndex - fight::kActorArray);
    return index >= 0 && index < count && game::plausible(array) &&
                   read(array + 8 * uint64_t(index), &fsb, sizeof fsb) && game::plausible(fsb) &&
                   read(fsb + fight::kPlayer, &player, sizeof player) && player
               ? fsb
               : 0;
  }
  // Whether actor is the logic actor of eve_, controlled by the local player.
  template <class Read> bool hers(Read &&read, uint64_t actor) const {
    uint8_t b[fight::kControlled + 1 - fight::kFsb];
    return read(actor + fight::kFsb, b, sizeof b) && game::get<uint64_t>(b, 0) == eve_ &&
           b[fight::kControlled - fight::kFsb] == 1;
  }
  // actor_, EVE's logic actor: the last pass's while it is still hers, else the logic actor map's.
  template <class Read> bool find_actor(uint64_t now, uint64_t base, Read &&read) {
    if (actor_ && hers(read, actor_))
      return true;
    actor_ = 0;
    if (now < find_next_)
      return false;
    find_next_ = now + kFindMs;
    each_actor(base, read, [&](uint32_t, uint64_t actor, uint64_t fsb) {
      if (fsb == eve_ && hers(read, actor))
        actor_ = actor;
    });
    return actor_ != 0;
  }
  // f(GUID, logic actor, FSBActor) for each of the logic singleton's actor map. A free slot of the map holds a link of
  // the free list and an old value, so an actor counts only if its own GUID is the slot's key. False when unread.
  template <class Read, class F> bool each_actor(uint64_t base, Read &&read, F &&f) {
    uint64_t logic = 0;
    uint8_t map[fight::kMapNum + 4 - fight::kMapData];
    if (!read(base + (game::kGlobalsBlock + fight::kLogicAt - game::kImageBase), &logic, sizeof logic) ||
        !game::plausible(logic) || !read(logic + fight::kMapData, map, sizeof map))
      return false;
    const uint64_t data = game::get<uint64_t>(map, 0);
    const int32_t num = game::get<int32_t>(map, fight::kMapNum - fight::kMapData);
    if (num < 1 || num > fight::kMaxSlots || !game::plausible(data))
      return false;
    elements_.resize(fight::kElement * size_t(num));
    if (!read(data, elements_.data(), elements_.size()))
      return false;
    for (size_t at = 0; at < elements_.size(); at += fight::kElement) {
      const uint32_t guid = game::get<uint32_t>(elements_.data(), at);
      const uint64_t actor = game::get<uint64_t>(elements_.data(), at + 8);
      uint8_t b[fight::kFsb + 8 - fight::kGuid];
      if (!guid || !game::plausible(actor) || !read(actor + fight::kGuid, b, sizeof b) ||
          game::get<uint32_t>(b, 0) != guid)
        continue;
      if (const uint64_t fsb = game::get<uint64_t>(b, fight::kFsb - fight::kGuid); game::plausible(fsb))
        f(guid, actor, fsb);
    }
    return true;
  }
  // list_, the effects on EVE. False on a failed read, an implausible list or one that changed meanwhile.
  template <class Read> bool read_effects(Read &&read) {
    struct Raw {
      uint8_t head[fight::kEffectCount + 4 - fight::kEffects];
      std::array<uint64_t, fight::kMaxEffects> list;
      int32_t num;
    };
    const auto get = [&](Raw &r) {
      if (!read(actor_ + fight::kEffects, r.head, sizeof r.head))
        return false;
      const uint64_t data = game::get<uint64_t>(r.head, 0);
      r.num = game::get<int32_t>(r.head, fight::kEffectCount - fight::kEffects);
      return r.num == 0 || (r.num > 0 && r.num <= fight::kMaxEffects && game::plausible(data) &&
                            read(data, r.list.data(), 8 * size_t(r.num)));
    };
    Raw first, again;
    list_.clear();
    if (!get(first))
      return false;
    for (int32_t i = 0; i < first.num; ++i) {
      uint8_t b[kEffectSeconds + 4 - fight::kEffectId];
      if (!game::plausible(first.list[i]) || !read(first.list[i] + fight::kEffectId, b, sizeof b))
        return false;
      const float seconds = game::get<float>(b, kEffectSeconds - fight::kEffectId);
      list_.push_back({first.list[i], game::get<int32_t>(b, 0), seconds});
    }
    return get(again) && again.num == first.num &&
           std::equal(first.list.begin(), first.list.begin() + first.num, again.list.begin());
  }
  // near_ and the bosses: every Monster and BossMonster that lives and can be a target.
  template <class Read, class F>
  void look_around(uint64_t now, uint64_t base, Read &&read, const Body &her, F &&event) {
    std::vector<std::pair<int, bool>> near_by; // The tenths, true for a normal one, so a boss stands before it.
    const bool walked = each_actor(base, read, [&](uint32_t guid, uint64_t, uint64_t fsb) {
      Body body;
      uint8_t state[kActive + 1 - fight::kLife];
      if (!read_body(read, fsb, body) || (body.type != fight::kTypeMonster && body.type != fight::kTypeBoss) ||
          !read(fsb + fight::kLife, state, sizeof state) || !class_wheel::alive(game::get<int32_t>(state, 0)) ||
          !state[kActive - fight::kLife])
        return;
      const float cm = class_wheel::side_cm(her.at, body.at, body.radius, body.other);
      if (!(cm <= class_wheel::kLockMetres * 100.0f)) // A NaN too.
        return;
      const bool boss = body.type == fight::kTypeBoss;
      if (boss)
        bosses_.see(now, guid, fsb, body, event);
      if (cm <= kNearMetres * 100.0f)
        near_by.push_back({std::max(1, static_cast<int>(std::ceil(cm / 10.0f))), !boss});
    });
    if (!walked)
      return;
    std::sort(near_by.begin(), near_by.end());
    near_by.resize(std::min(near_by.size(), kNearest));
    near_.clear();
    for (const auto &[tenths, normal] : near_by)
      near_ += (near_.empty() ? "" : ",") + std::to_string(tenths) + (normal ? "" : "b");
  }

  uint64_t eve_ = 0, actor_ = 0; // Her FSBActor and her logic actor, 0 while not found.
  uint64_t last_eve_ = 0, last_ = 0, read_at_ = 0, find_next_ = 0, next_ = 0;
  float shield_ = 0;
  std::vector<Running> list_;
  std::vector<uint8_t> elements_;
  Instances instances_;
  Bosses bosses_;
  std::string shield_text_ = "0/0", rows_, near_, states_;
};
} // namespace sbo::class_passives
