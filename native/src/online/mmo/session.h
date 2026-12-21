// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// One realm session, the game's side, between a 200 join answer and its end (relay.md "Timings"): hello every 500 ms
// until the welcome, at most 10; then presence 10 a second, ping every 2 s and an ack within 100 ms of a rel; the
// reliable layer's receiving half, delivering numbers in order only; the roster of the channel; the mid and far sets
// by tick and, per slot (wire 4), the tier, the newest sample and the action record under DESIGN 8.2's aseq rule, for
// the bodies' table (fill); notices as log lines; her chat lines both ways, for Lua's chat feed only (sbo-chat.txt,
// never a log line: online/session/chat.lua's rule), paced to the relay's chat bucket and its global chat slowmode
// (wire 9, handed on to Lua with each refusal); the world lines of wire 2 for
// the weather; the clock sample of the lowest rtt of the last 8 pongs; bye three times on leave; its end on 10 hellos
// with no welcome, 15 s of silence or a bye from the relay. The look (DESIGN 6.2 of the character creator) and the outfit
// record (wire 4): hello and presence carry the kept ones; a change after the first hello queues a profile, at most one
// a second with the newest values. The reliable layer's sending half (relay.md
// "Reliable layer"): numbers from 0, at most 64 in flight, every one resent after 500 ms with the wait doubled, the
// wait back to 500 ms at an ack that frees one, bye lost after the fifth send waited 8 s. Wire 5: her declared moves
// (travel) on the same reliable queue, travel load first in a session opened after a map change. Wire 7: the relay's
// announcements, each handed on once (online/mmo/announce.h keeps them). Wire 8: bye kicked's sanction card, kept; her
// chat mute's card and its end, each handed on once. It gets opened plaintexts and gives plaintexts: the glue seals and opens (glue/realm.h). Pure:
// tests/native/online/mmo/session_test.cpp checks it.
#pragma once

#include "link/protocol.h" // clean, chat_clean
#include "online/mmo/acts/acts.h"     // LatestValue, the anim modes
#include "online/mmo/announce.h"      // Announce
#include "online/mmo/bodies/table.h"  // Slots
#include "online/mmo/wire.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <deque>
#include <map>
#include <optional>
#include <string>
#include <utility>
#include <vector>

namespace sbo::mmo {

constexpr uint64_t kHelloMs = 500, kPresenceMs = 100, kPingMs = 2000, kSilenceMs = 15000;
constexpr int kHellos = 10, kByes = 3, kClockSamples = 8;
constexpr uint64_t kRelWaitMs = 500;     // The first wait for an ack; doubled at each resend.
constexpr int kRelResends = 4;           // Sends at 0, 0.5, 1.5, 3.5 and 7.5 s; no ack 8 s later: bye lost.
constexpr size_t kRelInFlight = 64;      // Sent and not acked; the rest waits in the queue.
constexpr uint64_t kProfileMs = 1000;    // relay.md: one profile a second, a faster one is dropped.
// The relay counts that second from when it took the last profile: the next one waits kProfileMs after its ack.
// A slot stays in the mid set while it was in one of the last 3 mid ticks, in the far set while it was in the far set
// of the last 5 ticks (one far batch). A whole lost batch moves no tick; these keep a slot whose part of a batch split
// over several datagrams was lost. A slot that left shows it 2 mid ticks or one far batch late.
constexpr uint16_t kMidKeepTicks = 2, kFarKeepTicks = 5;
// relay.md "Limits": the chat bucket takes 1 new chat rel a second with a burst of 5. It drops the rest and closes a
// session that floods it for 5 s (bye flood). Ours go one a kChatMs, kChatWait waiting at most: more are refused.
constexpr uint64_t kChatMs = 1000;
constexpr size_t kChatWait = 4;
// relay.md "Limits" (wire 9): the slowmode refuses a global line that arrives less than N s minus kSlowGraceMs after
// her last one it took. N comes in the welcome, then in notice slowmode. Lua counts N from the typing
// (online/session/chat.lua). Lines ahead in the queue, jitter and resends can bring two closer at the relay. So a
// global line at the front also waits here until N s minus kSlowGraceMs after the relay's ack of the last one: the
// relay took that one before its ack left, so the gap it measures is longer by the ack's way back and this line's way
// there.
constexpr uint64_t kSlowGraceMs = 1000;
constexpr size_t kChatInbox = 64; // Lines for Lua not taken yet; more are dropped and counted.
// Our last global lines kept with Lua's ids, for notice slowed's chat_rel. They leave one a second at most: 128 cover
// our rel's 15.5 s of resends and the relay's 60 s limit on a rel in flight. shortcut: a notice that comes more than
// 128 global lines after its line marks none; keep more if a test in the game ever meets that.
constexpr size_t kGlobalsKept = 128;
constexpr uint64_t kChatCountMs = 60000; // The log's chat count line: one a minute, one more at a session's end.
constexpr uint8_t kNoScope = 0xff; // say_scope(): not a realm line.
// relay.md's chat scopes 0 to 2 by number (wire.h's read() refuses a higher one): the received line's word for Lua.
constexpr const char *kScopes[] = {"say", "channel", "global"};

// What ended a session: none yet, no welcome after kHellos hellos, kSilenceMs with no datagram, the relay's bye
// (Session::bye() says why) or our own leave.
enum class End : uint8_t { none, no_welcome, silent, bye, left };

// A line Lua typed for the realm, as sbo-say.txt holds it (core/link.lua's say with a scope): a tab, say or global, a
// space, then the text. A global line has Lua's id of it (online/session/chat.lua's take) between: 1 to 9 digits and
// a space. Its scope (0 say, 2 global) with the text in text and the id in id (0 for say), else kNoScope: a line for
// the Steam link, which never starts with a tab (Lua's clean drops every control), or a global line with no id. The mod
// offers no channel line (scope 1).
inline uint8_t say_scope(const std::string &line, std::string &text, uint32_t &id) {
  const std::string say = "\tsay ", global = "\tglobal ";
  id = 0;
  if (line.rfind(say, 0) == 0) {
    text = line.substr(say.size());
    return 0;
  }
  if (line.rfind(global, 0) != 0)
    return kNoScope;
  size_t at = global.size();
  uint32_t n = 0;
  for (; at < line.size() && at < global.size() + 9 && line[at] >= '0' && line[at] <= '9'; ++at)
    n = n * 10 + uint32_t(line[at] - '0');
  if (at == global.size() || at == line.size() || line[at] != ' ')
    return kNoScope;
  text = line.substr(at + 1), id = n;
  return 2;
}

class Session {
public:
  struct Member {
    uint64_t id = 0;
    std::string name;
    bool group = false;
    uint32_t look = 0;
    Outfit outfit = kNoOutfit;
  };

  // A new session: the hello goes at the first due(). loaded: the session follows a map change, so travel load (no
  // target) is its first rel; it goes after the welcome like every rel.
  void open(uint8_t caps, uint32_t look, const Outfit &outfit, const std::string &name, bool loaded = false) {
    const Counts counts = counts_; // A leave's last counts go in the next session's count line.
    *this = Session();
    counts_ = counts;
    caps_ = caps, look_ = look, outfit_ = outfit, name_ = name;
    if (loaded)
      travel(3, false, 0, 0, 0);
  }
  // A move of EVE she declares (wire 5's travel, online/mmo/travel/declare.h's what): queued as a rel, sent after the
  // welcome and resent until acked. Nothing once the session ended.
  void travel(uint8_t what, bool has_target, int32_t x, int32_t y, int32_t z) {
    if (end_ == End::none)
      rels_.push_back(rel_msg(uint16_t(rel_base_ + rels_.size()), travel_msg(what, has_target, x, y, z)));
  }
  // A line she typed (say_scope's scope, text and id): chat_clean()ed and queued after the welcome, it goes as a chat
  // rel, one a kChatMs at most, a global one also under the slowmode's hold. A global line keeps Lua's id, which a
  // slowed line hands back. False, with a fail line for Lua, when it cannot go: before the welcome, after the end or
  // the leave, kChatWait lines waiting, kNoScope, or nothing left of it. A line still waiting at the end never goes.
  bool say(uint8_t scope, const std::string &text, uint32_t id = 0) {
    const std::string line = chat_clean(text);
    if (!welcomed_ || end_ != End::none || leaving_ || scope > 2 || line.empty() || says_.size() >= kChatWait) {
      for_lua("fail");
      return false;
    }
    says_.emplace_back(chat_msg(scope, line), id);
    return true;
  }
  // The worn character's look and her outfit record: the next hellos and presences carry them. A change after the
  // first hello queues one profile with the session's name (empty since wire 3: sbo-api names her); it goes after the
  // welcome, kProfileMs after the last profile's ack at the soonest, with the values of its send.
  void look(uint32_t look) {
    if (look == look_)
      return;
    look_ = look;
    profile_due_ = profile_due_ || hellos_;
  }
  void outfit(const Outfit &outfit) {
    if (outfit == outfit_)
      return;
    outfit_ = outfit;
    profile_due_ = profile_due_ || hellos_;
  }
  bool welcomed() const { return welcomed_; }
  End end() const { return end_; }
  Bye bye() const { return bye_; }
  // The sanction card of the relay's bye kicked (wire 8), a default Card for any other end.
  const Card &card() const { return card_; }

  // The plaintexts to send now, each one datagram, in order. place: the latest presence, nullptr while none is known.
  std::vector<std::string> due(uint64_t now_ms, const Presence *place) {
    std::vector<std::string> out;
    if (end_ != End::none)
      return out;
    if (leaving_) {
      for (int i = 0; i < kByes; ++i)
        out.push_back(bye_msg(Bye::leave));
      end_ = End::left, bye_ = Bye::leave;
      return out;
    }
    std::string one; // Small messages share a datagram.
    if (!welcomed_) {
      if (hellos_ && now_ms < hello_ms_ + kHelloMs)
        return out;
      if (hellos_ == kHellos) {
        end_ = End::no_welcome;
        return out;
      }
      ++hellos_, hello_ms_ = now_ms;
      out.push_back(hello_msg(caps_, look_, outfit_, name_));
      return out;
    }
    if (now_ms >= last_in_ms_ + kSilenceMs) {
      end_ = End::silent;
      return out;
    }
    const auto add = [&](const std::string &m) { // A datagram's plaintext holds at most kMaxPlain bytes.
      if (one.size() + m.size() > kMaxPlain)
        out.push_back(std::move(one)), one.clear();
      one += m;
    };
    if (flying_ && now_ms >= rel_ms_ + rel_wait_ms_) {
      if (resends_ == kRelResends) { // relay.md: the game gives up, sends bye lost and joins again.
        for (int i = 0; i < kByes; ++i)
          out.push_back(bye_msg(Bye::lost));
        end_ = End::bye, bye_ = Bye::lost;
        return out;
      }
      ++resends_, rel_wait_ms_ *= 2, rel_ms_ = now_ms;
      for (size_t i = 0; i < flying_; ++i)
        add(rels_[i]);
    }
    if (ack_due_)
      add(ack_msg(expect_)), ack_due_ = false;
    if (profile_due_ && !profile_flying_ && (!profile_sent_ || now_ms >= profile_ms_ + kProfileMs)) {
      profile_rel_ = uint16_t(rel_base_ + rels_.size());
      rels_.push_back(rel_msg(profile_rel_, profile_msg(look_, outfit_, name_)));
      profile_due_ = false, profile_sent_ = true, profile_flying_ = true;
    }
    const bool global = !says_.empty() && says_.front().first[1] == 2; // chat_msg's scope byte.
    if (!says_.empty() && (!chat_sent_ || now_ms >= chat_ms_ + kChatMs) &&
        (!global || !slow_s_ ||
         (!global_flying_ && (!global_sent_ || now_ms + kSlowGraceMs >= global_ms_ + slow_s_ * 1000ull)))) {
      if (global) {
        global_rel_ = uint16_t(rel_base_ + rels_.size()), global_sent_ = global_flying_ = true;
        globals_.emplace_back(global_rel_, says_.front().second);
        if (globals_.size() > kGlobalsKept)
          globals_.pop_front();
      }
      rels_.push_back(rel_msg(uint16_t(rel_base_ + rels_.size()), says_.front().first));
      says_.pop_front(), chat_sent_ = true, chat_ms_ = now_ms, ++counts_.out;
    }
    for (; flying_ < rels_.size() && flying_ < kRelInFlight; ++flying_) {
      if (!flying_)
        rel_ms_ = now_ms, rel_wait_ms_ = kRelWaitMs, resends_ = 0;
      add(rels_[flying_]);
    }
    if (place && now_ms >= presence_ms_ + kPresenceMs) {
      presence_ms_ = now_ms;
      Presence p = *place;
      p.look = look_;
      add(presence_msg(++pseq_, p));
    }
    if (now_ms >= ping_ms_ + kPingMs) {
      ping_ms_ = now_ms;
      add(ping_msg(static_cast<uint32_t>(now_ms)));
    }
    if (!one.empty())
      out.push_back(one);
    return out;
  }

  // One opened datagram's messages. utc_ms: the PC's UTC clock when it arrived (for the clock sample); clock_us: the
  // game thread's clock when it arrived (the bodies' times, glue/tick.h's realm_clock_us).
  void take(const std::vector<In> &in, uint64_t now_ms, int64_t utc_ms, uint64_t clock_us = 0) {
    if (end_ != End::none)
      return;
    last_in_ms_ = now_ms;
    for (const In &m : in) {
      if (m.reliable) {
        ack_due_ = true;
        if (m.rel != expect_)
          continue; // Old or ahead: dropped, the ack asks for expect_ again.
        ++expect_;
        deliver(m);
        continue;
      }
      switch (m.kind) {
      case kWelcome:
        if (!welcomed_ || m.arg != slow_s_)
          slowmode(m.arg); // Wire 9: the slowmode in force, for Lua at the first welcome and at a change.
        if (!welcomed_) {
          welcomed_ = true, presence_ms_ = 0, ping_ms_ = now_ms; // The first ping 2 s after it.
          lines_.push_back("welcome: channel " + std::to_string(m.channel));
        }
        region_ = m.region, channel_ = m.channel;
        break;
      case kPong:
        pong(m, now_ms, utc_ms);
        break;
      case kMid:
      case kFar: {
        Set &s = m.kind == kMid ? mid_set_ : far_set_;
        bad_ += m.bad;
        if (!s.any || newer(m.rel, s.tick))
          s.any = true, s.tick = m.rel, s.count = m.count;
        else if (m.rel == s.tick)
          s.count += m.count;
        else {
          ++s.batches;
          break; // An older tick: its entries are dropped too.
        }
        ++s.batches;
        for (const Entry &e : m.entries)
          m.kind == kMid ? mid_entry(e, clock_us) : far_entry(e, clock_us);
        break;
      }
      case kBye:
        end_ = End::bye, bye_ = m.bye, card_ = m.card; // card_: bye kicked's sanction card (wire 8).
        return;
      case kAck: { // The next number the relay expects: every one before it is delivered.
        const size_t freed = uint16_t(m.rel - rel_base_);
        if (freed == 0 || freed > flying_)
          break; // Covers no message in flight: ignored.
        if (profile_flying_ && uint16_t(profile_rel_ - rel_base_) < freed)
          profile_flying_ = false, profile_ms_ = now_ms; // The relay took it by now.
        if (global_flying_ && uint16_t(global_rel_ - rel_base_) < freed)
          global_flying_ = false, global_ms_ = now_ms; // Likewise: the slowmode counts from her line's arrival.
        rels_.erase(rels_.begin(), rels_.begin() + freed);
        flying_ -= freed, rel_base_ = m.rel;
        rel_ms_ = now_ms, rel_wait_ms_ = kRelWaitMs, resends_ = 0;
        break;
      }
      default:
        break;
      }
    }
  }

  // bye leave three times at the next due(), then End::left.
  void leave() {
    if (end_ == End::none)
      leaving_ = true;
  }

  // A new clock sample since the last call: the measure of the lowest rtt among the last kClockSamples pongs, in ms
  // of server time minus the PC's UTC clock.
  bool clock(int64_t &measured_ms) {
    if (!sample_new_)
      return false;
    sample_new_ = false;
    size_t best = 0;
    for (size_t i = 1; i < samples_; ++i)
      if (rtts_[i] < rtts_[best])
        best = i;
    measured_ms = measures_[best];
    return true;
  }

  uint32_t region() const { return region_; }
  uint16_t channel() const { return channel_; }
  uint32_t rtt() const { return rtt_; }
  size_t roster() const { return roster_.size(); }
  const std::map<uint8_t, Member> &members() const { return roster_; }
  uint32_t mids() const { return mid_set_.count; }
  uint32_t fars() const { return far_set_.count; }
  uint64_t batches() const { return mid_set_.batches + far_set_.batches; }
  // aseq jumps of more than 1 on the wire, counted (DESIGN 8.2 rb_gap: moves never seen); entries and outfits the
  // viewer's range rules refused (wire.h's In::bad).
  uint32_t gaps() const { return gaps_; }
  uint32_t bad() const { return bad_; }

  // The bodies' slots of the roster (online/mmo/bodies/table.h): the tier (1 mid, 2 far, 0 none), look, outfit, newest
  // sample (stamped arrival - 4 x age) with its lean and roll, the newest action record with the older ones of its
  // entry, its arrival, age and half her rtt, act_epoch, the SteamID in ids and the name in names. Slots not in the
  // roster are left as they are.
  void fill(bodies::Slots &slots, std::array<uint64_t, bodies::kSlots> &ids,
            std::array<std::string, bodies::kSlots> &names) {
    for (const auto &[n, member] : roster_) {
      Seen &w = seen_[n];
      bodies::BodySlot &b = slots[n];
      b = bodies::BodySlot{};
      b.tier = tier(w);
      if (!b.tier)
        continue;
      b.look = member.look, b.outfit = member.outfit;
      b.x = w.at.x, b.y = w.at.y, b.z = w.at.z, b.yaw = w.at.yaw, b.vx = w.at.vx, b.vy = w.at.vy, b.vz = w.at.vz;
      b.state = w.at.state, b.anim = w.at.anim, b.stamp_us = w.stamp_us;
      b.act = w.act, b.act_arrival_us = w.act_us, b.act_age = w.act_age, b.act_epoch = w.epoch;
      b.prev = w.prev, b.prev_n = w.prev_n, b.lean = w.at.lean, b.roll = w.at.roll;
      b.half_rtt_ms = uint16_t(std::min<uint32_t>(rtt_ / 2, 65535));
      ids[n] = member.id, names[n] = member.name;
    }
  }
  // The log lines since the last call: welcome, roster changes, notices, pull asks, channel moves. Never chat.
  std::vector<std::string> take_lines() { return std::move(lines_); }
  // The world lines (wire 2, online/mmo/world.h) since the last call, in order.
  std::vector<std::string> take_world() { return std::move(world_); }
  // The announcements (wire 7) since the last call, in order, their text cleaned.
  std::vector<Announce> take_announces() { return std::move(announces_); }
  // Her chat mute's messages (wire 8) since the last call, in order: the card of a mute, nullopt for its end.
  std::vector<std::optional<Card>> take_mutes() { return std::move(mutes_); }
  // The lines for Lua's chat feed since the last call, oldest first, for sbo-chat.txt (glue/steam.cpp): "realm <say|
  // channel|global> <name>\t<text>" for each line the relay passed on (the name the relay's chat carries, else her
  // roster name, else '#' and the last 4 digits of her SteamID; the text chat_clean()ed), "fail" for each of ours say()
  // refused, "slowmode <n>" for the global chat slowmode of the welcome and of each change (wire 9), "slowed <s> <id>"
  // when the relay refused her global line (the seconds she waits, Lua's id of the line in the rel the notice's
  // chat_rel names, 0 when no kept line had that rel). The last two carry numbers only.
  std::vector<std::string> take_chat() { return std::move(chat_); }
  bool chat_waiting() const { return !chat_.empty(); }
  // The log's chat line, counts only, never a text or a name: "chat: <n> in, <n> out" (", <n> dropped" when more than
  // kChatInbox lines waited for Lua). It counts from the first call that found a count, kChatCountMs long or to the
  // session's end; "" before that and when none moved.
  std::string take_chat_count(uint64_t now_ms) {
    if (!counts_.in && !counts_.out && !counts_.dropped)
      return std::string();
    if (!counts_.on)
      counts_.on = true, counts_.from_ms = now_ms;
    if (end_ == End::none && now_ms < counts_.from_ms + kChatCountMs)
      return std::string();
    std::string line = "chat: " + std::to_string(counts_.in) + " in, " + std::to_string(counts_.out) + " out";
    if (counts_.dropped)
      line += ", " + std::to_string(counts_.dropped) + " dropped";
    counts_ = Counts();
    return line;
  }

private:
  // The log's chat counts since its last count line. on: from_ms holds the time of the first one.
  struct Counts {
    uint32_t in = 0, out = 0, dropped = 0;
    bool on = false;
    uint64_t from_ms = 0;
  };
  struct Set {
    bool any = false;
    uint16_t tick = 0;
    uint32_t count = 0;
    uint64_t batches = 0;
  };
  // A slot as the wire left it: when it was last in the mid and far sets, its newest sample and action record with the
  // older records of its entry.
  struct Seen {
    bool in_mid = false, in_far = false, has_act = false;
    uint16_t mid_tick = 0, far_tick = 0;
    Entry at;
    uint64_t stamp_us = 0, act_us = 0;
    acts::Act act;
    std::array<acts::Act, acts::kPrevActs> prev{};
    uint8_t prev_n = 0;
    uint8_t act_age = 0;
    uint8_t epoch = 0; // Counted up at each aseq reset, so the game thread forgets the slot's aseq too.
  };

  // 1 while the slot is in the mid set, 2 in the far set only, else 0; a slot out of a set's window leaves it for good.
  uint8_t tier(Seen &w) const {
    w.in_mid = w.in_mid && uint16_t(mid_set_.tick - w.mid_tick) <= kMidKeepTicks;
    w.in_far = w.in_far && uint16_t(far_set_.tick - w.far_tick) <= kFarKeepTicks;
    if (w.in_mid && !(w.in_far && newer(w.far_tick, w.mid_tick)))
      return 1;
    return w.in_far ? 2 : 0;
  }
  // The aseq forgotten (DESIGN 8.2): another SteamID, a roster_remove or a mid re-entry. The next record is taken.
  void reset(Seen &w) {
    w.has_act = false;
    ++w.epoch;
  }
  void forget(uint8_t slot) {
    const uint8_t epoch = seen_[slot].epoch;
    seen_[slot] = Seen{};
    seen_[slot].epoch = epoch;
    reset(seen_[slot]);
  }
  void mid_entry(const Entry &e, uint64_t clock_us) {
    Seen &w = seen_[e.slot];
    if (tier(w) != 1)
      reset(w); // Came (back) into the mid set: her last move is not hers to replay from an old aseq.
    w.in_mid = true, w.mid_tick = mid_set_.tick, w.in_far = false; // The relay puts a player in one set at a time.
    w.at = e, w.stamp_us = clock_us > 4000u * e.age ? clock_us - 4000u * e.age : 0;
    if (w.has_act) {
      const uint8_t ahead = uint8_t(e.act.aseq - w.act.aseq);
      if (ahead == 0 || ahead > 127)
        return; // The same record again or an older one.
      gaps_ += ahead - 1u - std::min<uint32_t>(e.prev_n, ahead - 1u); // Wire 6: the older records cover the rest.
    }
    w.has_act = true, w.act = e.act, w.act_us = clock_us, w.act_age = e.age, w.prev = e.prev, w.prev_n = e.prev_n;
  }
  void far_entry(const Entry &e, uint64_t clock_us) {
    Seen &w = seen_[e.slot];
    w.in_far = true, w.far_tick = far_set_.tick;
    if (w.in_mid && !newer(w.far_tick, w.mid_tick))
      return; // Still a full body: the mid sample is the finer one.
    w.at = e, w.stamp_us = clock_us;
  }

  void deliver(const In &m) {
    switch (m.kind) {
    case kRosterAdd: { // The same SteamID in her slot again: a rename (wire 3), a new SBO name or a staff reset.
      const auto had = roster_.find(m.slot);
      const bool rename = had != roster_.end() && had->second.id == m.id;
      if (!rename) // Another player in the slot: nothing of the last one's wire state carries over.
        forget(m.slot);
      bad_ += m.bad;
      roster_[m.slot] = Member{m.id, clean(m.text, kMaxName), m.flags == 1, m.look, m.outfit};
      // The slot only: a name never reaches a log line (online/session/chat.lua's rule, the chat sender's name since
      // wire 9).
      lines_.push_back((rename ? "roster rename: slot " : "roster add: slot ") + std::to_string(m.slot) +
                       (m.flags == 1 && !rename ? " (group)" : ""));
      break;
    }
    case kRosterRemove:
      roster_.erase(m.slot);
      forget(m.slot);
      lines_.push_back("roster remove: slot " + std::to_string(m.slot));
      break;
    case kChannel:
      region_ = m.region, channel_ = m.channel;
      lines_.push_back("channel: " + std::to_string(m.channel));
      break;
    case kChatIn: { // For Lua's chat feed only: never a log line.
      std::string who = clean(m.name, kMaxName); // Wire 9: the relay's name; clean()ed: no tab and no line end.
      for (auto &e : roster_)
        if (who.empty() && e.second.id == m.id)
          who = e.second.name; // An empty name: her roster name.
      if (who.empty()) {     // Never a full SteamID: '#' and its last 4 digits, as the relay's log writes it.
        char mark[8];
        std::snprintf(mark, sizeof mark, "#%04u", unsigned(m.id % 10000));
        who = mark;
      }
      const std::string text = chat_clean(m.text);
      if (!text.empty())
        ++(for_lua(std::string("realm ") + kScopes[m.scope] + " " + who + "\t" + text) ? counts_.in : counts_.dropped);
      break;
    }
    case kNotice:
      lines_.push_back(std::string("notice: ") + notice_word(m.code));
      if (m.code == kSlowmode)
        slowmode(m.arg);
      else if (m.code == kSlowed) { // Her global line refused: Lua marks the one with that id not sent, with the wait.
        uint32_t id = 0;
        for (const auto &[rel, line] : globals_)
          if (rel == m.chat_rel)
            id = line;
        chat_.push_back("slowed " + std::to_string(m.arg) + " " + std::to_string(id));
      }
      break;
    case kPullAsk:
      lines_.push_back("pull ask: not answered in milestone 1"); // The asker gets expired after 10 s.
      break;
    case kWorld:
      world_.push_back(m.text);
      break;
    case kAnnounce: // The log line never holds the text.
      announces_.push_back(Announce{uint32_t(m.id), m.level, m.from_ms, m.to_ms, clean(m.text, kMaxAnnounce)});
      lines_.push_back("announce: " + std::to_string(m.id) + " " + level_word(m.level) + " until " +
                       std::to_string(m.to_ms));
      break;
    case kMute: // The log line names the end only: never the reason, the rule or the case.
      mutes_.emplace_back(m.card);
      lines_.push_back("chat mute: until " + (m.card.until == -1 ? std::string("no end") : std::to_string(m.card.until)));
      break;
    case kMuteEnd:
      mutes_.emplace_back(std::nullopt);
      lines_.push_back("chat mute: ended");
      break;
    default: // near: none in milestone 1.
      break;
    }
  }

  // The slowmode in force (wire 9): kept for the hold, handed on to Lua. Its lines and slowed's pass the kChatInbox
  // cap: a lost one would leave Lua's countdown wrong. Both are rare: a welcome, a staff change, a refusal of ours.
  void slowmode(uint32_t s) {
    slow_s_ = s;
    chat_.push_back("slowmode " + std::to_string(s));
  }
  // A line for Lua while fewer than kChatInbox wait; false when it is dropped.
  bool for_lua(std::string line) {
    if (chat_.size() >= kChatInbox)
      return false;
    chat_.push_back(std::move(line));
    return true;
  }

  void pong(const In &m, uint64_t now_ms, int64_t utc_ms) {
    const uint32_t rtt = static_cast<uint32_t>(now_ms) - m.echo; // The ping's ms wraps like ours.
    if (rtt > 60000)
      return; // Not one of our pings.
    rtt_ = rtt;
    const size_t at = next_sample_++ % kClockSamples;
    rtts_[at] = rtt;
    measures_[at] = int64_t(m.server_ms) + int64_t(rtt / 2) - utc_ms;
    if (samples_ < size_t(kClockSamples))
      ++samples_;
    sample_new_ = true;
  }

  uint8_t caps_ = 0;
  uint32_t look_ = 0;
  Outfit outfit_ = kNoOutfit;
  std::string name_;
  bool profile_due_ = false, profile_sent_ = false, profile_flying_ = false;
  uint16_t profile_rel_ = 0;  // The last profile's rel number while profile_flying_.
  uint64_t profile_ms_ = 0;   // When its ack came.
  std::array<Seen, bodies::kSlots> seen_{};
  uint32_t gaps_ = 0, bad_ = 0;
  uint64_t hello_ms_ = 0, presence_ms_ = 0, ping_ms_ = 0, last_in_ms_ = 0;
  int hellos_ = 0;
  bool welcomed_ = false, leaving_ = false, ack_due_ = false, sample_new_ = false;
  End end_ = End::none;
  Bye bye_ = Bye::leave;
  Card card_;
  uint16_t expect_ = 0, pseq_ = 0, channel_ = 0;
  uint32_t region_ = 0, rtt_ = 0;
  std::deque<std::string> rels_; // Our rels not acked, oldest first: flying_ sent, then the queue.
  size_t flying_ = 0;
  uint16_t rel_base_ = 0; // The number of rels_.front().
  uint64_t rel_ms_ = 0, rel_wait_ms_ = kRelWaitMs;
  int resends_ = 0;
  std::map<uint8_t, Member> roster_;
  Set mid_set_, far_set_;
  std::array<uint32_t, kClockSamples> rtts_{};
  std::array<int64_t, kClockSamples> measures_{};
  size_t samples_ = 0, next_sample_ = 0;
  std::vector<std::string> lines_, world_;
  std::vector<Announce> announces_;
  std::vector<std::optional<Card>> mutes_;
  // Our chat messages not queued as rels yet (chat_msg), oldest first, each with Lua's id of a global line (0: say).
  std::deque<std::pair<std::string, uint32_t>> says_;
  bool chat_sent_ = false;
  uint64_t chat_ms_ = 0; // When the last one became a rel.
  uint32_t slow_s_ = 0;         // The relay's slowmode in seconds, 0: off (wire 9).
  bool global_sent_ = false, global_flying_ = false;
  uint16_t global_rel_ = 0;     // The last global line's rel number while global_flying_.
  uint64_t global_ms_ = 0;      // When its ack came.
  // Our last kGlobalsKept global lines, oldest first: each rel number with Lua's id of its line.
  std::deque<std::pair<uint16_t, uint32_t>> globals_;
  std::vector<std::string> chat_; // For Lua (take_chat).
  Counts counts_;
};

// realm at's words past the place (link/protocol.h): Lua's state bits (2, 3, 5, 6, 7), the gun stance and the newest
// gun shot, its clip id (0 for none) and when it started on the game thread's clock.
struct AtExtra {
  uint8_t state = 0;
  bool stance = false;
  uint16_t shot_id = 0;
  uint64_t shot_us = 0;
};

constexpr uint64_t kLatestFreshUs = 500'000; // An older latest state: the game thread's part does not run.
constexpr uint64_t kSameShotUs = 100'000;    // realm at repeats its newest shot: the same id this close is that shot.
// An older record rides in her presences while younger than this: two lost presences at a 159 ms interval (#233).
constexpr uint64_t kHistoryMs = 500;

// Her presence (DESIGN 6.4, 6.6, 8.2), made on the worker at each pass: the game thread's latest state while it runs,
// else realm at's place; Lua's state bits and the gun stance merged in. One aseq over the two record sources (the game
// thread's records, realm at's gun shots): each new record of a pass gets the next aseq, in the order they were seen;
// one seen before the newest already sent is lost and counted. The game thread's records are every Watch record since
// the last read (the first read takes the newest alone); Watch records that left its last kPrevActs + 1 before a read
// count as lost too. The presence carries the newest record and up to kPrevActs older ones younger than kHistoryMs
// (realm wire 6). Her lean and roll go out while the game thread's state is fresh. ago counts from when the move was
// seen to now. Pure: session_test.cpp checks it.
class Mine {
public:
  // latest: the game thread's last whole state, nullptr for none. at: realm at's place, nullptr while none. False when
  // neither gives a place.
  bool make(const acts::LatestValue *latest, const Presence *at, const AtExtra &x, uint32_t map, uint64_t now_us,
            Presence &out) {
    struct New {
      uint16_t action;
      uint8_t arg;
      uint64_t seen_us;
    };
    std::array<New, acts::kPrevActs + 2> news{};
    size_t n = 0;
    if (latest && latest->act_seen_us[0]) {
      const uint8_t ahead = uint8_t(latest->acts[0].aseq - native_aseq_);
      // The first read, or a jump no Watch makes between two reads: the newest alone.
      size_t take = !has_native_ || ahead > 127 ? 1 : ahead;
      if (take > latest->acts.size())
        lost_ += uint32_t(take - latest->acts.size()), take = latest->acts.size();
      while (take > 1 && !latest->act_seen_us[take - 1])
        --take;
      for (size_t i = take; i-- > 0;)
        news[n++] = New{latest->acts[i].action, latest->acts[i].arg, latest->act_seen_us[i]};
      has_native_ = true, native_aseq_ = latest->acts[0].aseq;
    }
    const uint64_t apart = x.shot_us > shot_us_ ? x.shot_us - shot_us_ : shot_us_ - x.shot_us;
    if (x.shot_id && x.shot_us && !(x.shot_id == shot_id_ && apart <= kSameShotUs)) {
      shot_id_ = x.shot_id, shot_us_ = x.shot_us;
      news[n++] = New{x.shot_id, 0, x.shot_us};
    }
    std::stable_sort(news.begin(), news.begin() + n, [](const New &a, const New &b) { return a.seen_us < b.seen_us; });
    for (size_t i = 0; i < n; ++i)
      offer(news[i].action, news[i].arg, news[i].seen_us);
    const bool fresh = latest && now_us >= latest->at_us && now_us - latest->at_us < kLatestFreshUs;
    if (!fresh && !at)
      return false;
    out = Presence{};
    if (fresh) {
      out.x = latest->x, out.y = latest->y, out.z = latest->z, out.yaw = latest->yaw;
      out.vx = latest->vx, out.vy = latest->vy, out.vz = latest->vz;
      out.state = uint16_t(latest->state | x.state), out.anim = latest->anim, out.lean = latest->lean;
      out.roll = latest->roll;
    } else {
      out = *at;
      out.state = x.state, out.anim = 0;
    }
    out.map = map;
    if (x.stance) { // DESIGN 6.4: aim mode with the rifle bit; modes above aim in 6.6's order keep theirs.
      const uint8_t mode = out.anim & 0x0f;
      out.anim = uint8_t((mode == acts::kModeGround || mode == acts::kModeLockOn ? (out.anim & 0xf0) | acts::kModeAim
                                                                                  : out.anim) |
                         0x20);
    }
    const auto ago_ms = [now_us](uint64_t seen_us) {
      return now_us > seen_us ? std::min<uint64_t>((now_us - seen_us) / 1000, 65535) : 0;
    };
    out.act = ring_[0];
    out.act.ago_ms = has_ ? uint16_t(ago_ms(ring_us_[0])) : 0;
    out.prev_n = 0;
    for (size_t i = 1; i < kept_ && ago_ms(ring_us_[i]) < kHistoryMs; ++i) { // Seen in order: the rest is older.
      out.prev[out.prev_n] = ring_[i];
      out.prev[out.prev_n++].ago_ms = uint16_t(ago_ms(ring_us_[i]));
    }
    return true;
  }
  // Records that never got an aseq: seen before the newest one sent, or gone from Watch's last five before a read.
  uint32_t lost() const { return lost_; }

private:
  void offer(uint16_t action, uint8_t arg, uint64_t seen_us) {
    if (has_ && seen_us < ring_us_[0]) {
      ++lost_;
      return;
    }
    has_ = true;
    const acts::Act made{uint8_t(ring_[0].aseq + 1), action, 0, arg};
    std::copy_backward(ring_.begin(), ring_.end() - 1, ring_.end());
    std::copy_backward(ring_us_.begin(), ring_us_.end() - 1, ring_us_.end());
    ring_[0] = made, ring_us_[0] = seen_us, kept_ = std::min(kept_ + 1, ring_.size());
  }
  bool has_ = false, has_native_ = false;
  uint8_t native_aseq_ = 0;
  uint16_t shot_id_ = 0;
  uint64_t shot_us_ = 0;
  // The last records offered, newest first, with the times they were seen; kept_ of them hold one.
  std::array<acts::Act, acts::kPrevActs + 1> ring_{};
  std::array<uint64_t, acts::kPrevActs + 1> ring_us_{};
  size_t kept_ = 0;
  uint32_t lost_ = 0;
};

} // namespace sbo::mmo
