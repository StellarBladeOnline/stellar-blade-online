// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/session.h on a fake clock: hello every 500 ms and the end after 10, the welcome, presence at 10 a second
// and never before a place, ping every 2 s, the ack of a rel at the next datagram, rel numbers delivered in order only,
// the roster, mid and far sets by tick, notice lines with no full SteamID, the clock sample of the lowest rtt,
// 15 s of silence, the relay's bye and our leave sent three times; the look in hello and presence, a profile on the
// reliable queue at a change, its resends and the give-up with bye lost. Wire 4 (DESIGN 8.2, 16): the newest aseq per
// slot with its wrap and resets, the elapsed math, the viewer's range rules, look and outfit per member, rb_gap, one
// profile a second, her presence from the latest state (Mine) and a tier flip that keeps who. Wire 5: travel on the
// reliable queue, travel load first after a welcome that followed a map change, bye removed. Wire 7: an announce
// handed on once with its text cleaned, its log line without the text. Wire 8: a mute and its end handed on once each,
// their log lines with the end only. Chat both ways for Lua's feed only (sbo-chat.txt's realm lines), paced to the
// relay's chat bucket, counts only in the log, one line a minute. Wire 9's slowmode: its value and refusals handed on
// to Lua, a global line held until N s after the ack of the last one.
#include "online/mmo/session.h"
#include "online/mmo/bodies/feed.h"

#include <cassert>
#include <cstdio>

using namespace sbo::mmo;

namespace {
void le(std::string &s, uint64_t v, int n) {
  for (int i = 0; i < n; ++i)
    s.push_back(char(v >> (8 * i)));
}
std::vector<In> parse(const std::string &s) {
  std::vector<In> out;
  assert(read(reinterpret_cast<const uint8_t *>(s.data()), s.size(), out));
  return out;
}
std::string welcome(uint16_t channel, uint64_t server_ms = 1795564800000ull, uint16_t slowmode = 0) {
  std::string s(1, char(kWelcome));
  le(s, 1, 2), le(s, 0x77c240fe, 4), le(s, channel, 2), le(s, server_ms, 8), le(s, slowmode, 2);
  return s;
}
// A notice; slowed carries chat_rel after arg (wire 9).
std::string notice(uint16_t code, uint32_t arg, uint16_t chat_rel = 0) {
  std::string s(1, char(kNotice));
  le(s, code, 2), le(s, arg, 4);
  if (code == kSlowed)
    le(s, chat_rel, 2);
  return s;
}
std::string pong(uint32_t echo, uint64_t server_ms) {
  std::string s(1, char(kPong));
  le(s, echo, 4), le(s, server_ms, 8);
  return s;
}
std::string rel(uint16_t n, const std::string &inner) {
  std::string s(1, char(kRel));
  le(s, n, 2);
  return s + inner;
}
std::string add(uint8_t slot, uint64_t id, const std::string &name, uint8_t flags = 0, uint32_t look = 0,
                const Outfit &outfit = kNoOutfit) {
  std::string s(1, char(kRosterAdd));
  s += char(slot), le(s, id, 8), le(s, look, 4), s += char(flags);
  s.append(reinterpret_cast<const char *>(outfit.data()), outfit.size());
  s += char(name.size()), s += name;
  return s;
}
std::string batch(Kind k, uint16_t tick, uint8_t count) {
  std::string s(1, char(k));
  le(s, tick, 2), s += char(count), s += std::string((k == kMid ? 34 : 10) * count, '\0');
  return s;
}
// One mid entry: the slot at x 100 * slot, then its action record, no lean, no roll and no older record (34 bytes).
std::string entry(uint8_t slot, uint8_t aseq, uint16_t action, uint8_t age = 0, uint16_t ago = 0, uint8_t anim = 0) {
  std::string e(1, char(slot));
  le(e, 100 * slot, 4), le(e, 0, 8), le(e, 0x4000, 2), le(e, 0, 6), le(e, 0, 2);
  e += char(anim), e += char(age), e += char(aseq), le(e, action, 2), le(e, ago, 2), e += char(0);
  return e + std::string(3, '\0');
}
// One mid entry with a lean, a roll and older records (wire 6), each ago 40 + 10 x i, arg 0.
std::string entry_h(uint8_t slot, uint8_t aseq, uint16_t action, int8_t lean, std::initializer_list<uint16_t> prev,
                    int8_t roll = 0) {
  std::string e = entry(slot, aseq, action).substr(0, 31);
  e += char(lean), e += char(roll), e += char(prev.size());
  uint16_t ago = 40;
  for (uint16_t a : prev)
    le(e, a, 2), le(e, ago, 2), e += char(0), ago += 10;
  return e;
}
// count: the entries in it, by default all of 34 bytes.
std::string mid(uint16_t tick, const std::string &entries, int count = -1) {
  std::string s(1, char(kMid));
  le(s, tick, 2), s += char(count < 0 ? entries.size() / 34 : size_t(count));
  return s + entries;
}
std::string far(uint16_t tick, uint8_t slot) {
  std::string s(1, char(kFar));
  le(s, tick, 2), s += char(1), s += char(slot), le(s, 4, 2), le(s, 0, 4), s += char(0x40), s += char(0), s += char(0);
  return s;
}
// A session past its welcome at 0, slot 4 held by SteamID 11.
Session seated() {
  Session s;
  s.open(0, 0, kNoOutfit, "");
  s.due(0, nullptr);
  s.take(parse(welcome(1)), 0, 0);
  s.take(parse(rel(0, add(4, 11, "Ann"))), 0, 0);
  return s;
}
bodies::Slots slots;
bodies::Ids ids;
bodies::Names names;
const bodies::BodySlot &slot_of(Session &s, uint8_t n) {
  slots = {}, ids = {}, names = {};
  s.fill(slots, ids, names);
  return slots[n];
}
std::string bytes_of(std::initializer_list<int> b) {
  std::string s;
  for (int v : b)
    s.push_back(char(v));
  return s;
}
std::string ack_of(uint16_t next) {
  std::string s(1, char(kAck));
  le(s, next, 2);
  return s;
}
bool has(const std::vector<std::string> &out, uint8_t kind) {
  for (auto &d : out)
    for (size_t i = 0; i < d.size();) {
      const uint8_t k = uint8_t(d[i]);
      if (k == kind)
        return true;
      const size_t presence = i + 42 < d.size() ? 43 + 5 * uint8_t(d[i + 42]) : d.size();
      i += k == kAck ? 3 : k == kPresence ? presence : k == kPing ? 5 : k == kBye ? 2 : d.size();
    }
  return false;
}
} // namespace

int main() {
  // Hellos every 500 ms, ten of them, then no_welcome.
  {
    Session s;
    s.open(0, 7, kNoOutfit, "EVE");
    uint64_t t = 1000;
    for (int i = 0; i < kHellos; ++i) {
      auto out = s.due(t, nullptr);
      assert(out.size() == 1 && out[0] == hello_msg(0, 7, kNoOutfit, "EVE"));
      assert(s.due(t + 499, nullptr).empty());
      t += 500;
    }
    assert(s.due(t, nullptr).empty() && s.end() == End::no_welcome);
  }

  Session s;
  s.open(0, 0, kNoOutfit, "EVE");
  assert(s.due(0, nullptr).size() == 1);
  s.take(parse(welcome(3)), 100, 1795564800000ll);
  assert(s.welcomed() && s.channel() == 3 && s.region() == 0x77c240fe);
  auto lines = s.take_lines();
  assert(lines.size() == 1 && lines[0] == "welcome: channel 3");
  // No place yet: no presence, nothing to send until the ping 2 s after the welcome.
  assert(s.due(150, nullptr).empty());
  Presence here;
  here.x = 5;
  auto out = s.due(200, &here);
  assert(out.size() == 1 && out[0] == presence_msg(1, here)); // One presence, pseq 1.
  assert(s.due(250, &here).empty() && s.due(300, &here).size() == 1); // 10 a second.
  out = s.due(2100, &here);
  assert(out.size() == 1 && has(out, kPresence) && has(out, kPing) && out[0].size() == 43 + 5);

  // Reliable: 0 and 1 in order are delivered; 3 (ahead) and 0 again (old) are dropped; each asks an ack.
  s.take(parse(rel(0, add(4, 76561198100000001ull, "Bot one", 1)) + rel(1, add(5, 76561198100000002ull, "Bot two"))),
         2150, 0);
  assert(s.roster() == 2 && s.members().at(4).group && !s.members().at(5).group);
  out = s.due(2160, nullptr);
  assert(out.size() == 1 && out[0] == ack_msg(2)); // Within the next pass: the next number expected.
  s.take(parse(rel(3, add(6, 3, "Ahead")) + rel(0, add(7, 4, "Old"))), 2200, 0);
  assert(s.roster() == 2 && s.due(2210, nullptr)[0] == ack_msg(2));
  std::string chat(1, char(kChatIn));
  chat += char(0), le(chat, 76561198100009999ull, 8), chat += char(0), chat += char(5), chat += "he\x01ll"; // No name.
  std::string note(1, char(kNotice));
  le(note, 5, 2), le(note, 0, 4);
  std::string gone(1, char(kRosterRemove));
  gone += char(5);
  s.take(parse(rel(2, chat) + rel(3, note) + rel(4, gone)), 2300, 0);
  lines = s.take_lines();
  assert(s.roster() == 1 && lines.size() == 4);
  // A roster line names the slot only, never the player (CHECK-SLOWMODE finding 3).
  assert(lines[0] == "roster add: slot 4 (group)" && lines[1] == "roster add: slot 5");
  assert(lines[2] == "notice: busy" && lines[3] == "roster remove: slot 5"); // Chat never in the log lines.
  const std::vector<std::string> heard = s.take_chat();
  // The welcome's slowmode first (wire 9: 0, off), then her line.
  assert(heard.size() == 2 && heard[0] == "slowmode 0" && heard[1] == "realm say #9999\thell" && s.take_chat().empty());
  // World lines (wire 2) go to take_world() in order, once each, not to the log lines.
  std::string world_a(1, char(kWorld)), world_b(1, char(kWorld));
  world_a += char(4), world_a += "wx a", world_b += char(4), world_b += "wx b";
  assert(s.take_world().empty());
  s.take(parse(rel(5, world_a) + rel(6, world_b)), 2310, 0);
  const std::vector<std::string> world = s.take_world();
  assert(world.size() == 2 && world[0] == "wx a" && world[1] == "wx b" && s.take_world().empty());
  assert(s.take_lines().empty());
  // An announce (wire 7) goes to take_announces() once, its text cleaned; its log line never holds the text.
  {
    Session a = seated();
    a.take_lines();
    std::string ann(1, char(kAnnounce));
    le(ann, 1, 4), ann += char(1), le(ann, 1795564800000ull, 8), le(ann, 1795565400000ull, 8);
    ann += char(3), ann += "a.b";
    assert(a.take_announces().empty());
    std::vector<In> in = parse(rel(1, ann));
    in[0].text = "a\x01" "b"; // The reader refuses it (wire_test). The session cleans the text all the same.
    a.take(in, 10, 0);
    const std::vector<Announce> got = a.take_announces();
    assert(got.size() == 1 && got[0].id == 1 && got[0].level == 1 && got[0].from_ms == 1795564800000ull &&
           got[0].to_ms == 1795565400000ull && got[0].text == "a?b");
    assert(a.take_announces().empty() && a.take_world().empty());
    const std::vector<std::string> said = a.take_lines();
    assert(said.size() == 1 && said[0] == "announce: 1 warn until 1795565400000");
  }
  // Her chat mute (wire 8): mute and mute_end go to take_mutes() once each, in order; their log lines name the end
  // only, never the reason, the rule or the case.
  {
    Session m = seated();
    m.take_lines();
    std::string mute(1, char(kMute));
    mute += char(kCardMute), mute += char(0), le(mute, uint64_t(-1), 8), le(mute, 31, 8);
    mute += char(5), mute += "Q9.7z", mute += char(4), mute += "Spam";
    assert(m.take_mutes().empty());
    m.take(parse(rel(1, mute) + rel(2, std::string(1, char(kMuteEnd)))), 10, 0);
    const std::vector<std::optional<Card>> got = m.take_mutes();
    assert(got.size() == 2 && got[0] && got[0]->kind == kCardMute && got[0]->until == -1 && got[0]->case_id == 31 &&
           got[0]->rule == "Q9.7z" && got[0]->reason == "Spam" && !got[1]);
    assert(m.take_mutes().empty());
    const std::vector<std::string> said = m.take_lines();
    assert(said.size() == 2 && said[0] == "chat mute: until no end" && said[1] == "chat mute: ended");
  }
  // A rename (wire 3, the relay's rename line): a new roster_add for a slot the same SteamID holds is a rename. The
  // same slot with another SteamID is a new player.
  s.take(parse(rel(7, add(4, 76561198100000001ull, "Lyra", 1)) + rel(8, add(4, 76561198100000003ull, "Ana"))), 2320,
         0);
  lines = s.take_lines();
  assert(lines.size() == 2 && lines[0] == "roster rename: slot 4" && lines[1] == "roster add: slot 4" &&
         s.members().at(4).name == "Ana" && s.roster() == 1);

  // mid and far: a newer tick starts a set, the same tick adds to it, an older tick is dropped.
  s.take(parse(batch(kMid, 10, 3) + batch(kFar, 10, 2)), 2400, 0);
  s.take(parse(batch(kMid, 10, 2)), 2410, 0);
  assert(s.mids() == 5 && s.fars() == 2);
  s.take(parse(batch(kMid, 9, 7)), 2420, 0);
  assert(s.mids() == 5);
  s.take(parse(batch(kMid, 11, 1)), 2430, 0);
  assert(s.mids() == 1 && s.batches() == 5);

  // The clock: rtt 40 then 10 then 30; the lowest rtt's sample wins. measured = server_ms + rtt/2 - utc.
  int64_t measured = 0;
  assert(!s.clock(measured));
  s.take(parse(pong(4060 - 40, 1795564805000ull)), 4060, 1795564805000ll); // rtt 40: +20.
  assert(s.clock(measured) && measured == 20 && s.rtt() == 40 && !s.clock(measured));
  s.take(parse(pong(6010 - 10, 1795564807000ull)), 6010, 1795564806900ll); // rtt 10: +105.
  assert(s.clock(measured) && measured == 105);
  s.take(parse(pong(8030 - 30, 1795564809000ull)), 8030, 1795564809000ll); // rtt 30: kept 105.
  assert(s.clock(measured) && measured == 105);
  // Pings wrap at 2^32 ms: an echo of 0xffffffe0 answered at 2^32 + 16 is rtt 48.
  {
    Session w;
    w.open(0, 0, kNoOutfit, "");
    w.take(parse(welcome(1)), 4294967296ull, 0);
    w.take(parse(pong(0xffffffe0u, 1000)), 4294967296ull + 16, 0);
    assert(w.rtt() == 48);
  }

  // 15 s with no datagram: silent.
  assert(s.due(8030 + kSilenceMs - 1, nullptr).size() <= 1 && s.end() == End::none);
  assert(s.due(8030 + kSilenceMs, nullptr).empty() && s.end() == End::silent);

  // The relay's bye ends it; our leave sends bye leave three times, each in its own datagram.
  {
    Session b;
    b.open(0, 0, kNoOutfit, "");
    b.take(parse(welcome(1)), 0, 0);
    b.take(parse(std::string{char(kBye), 3}), 10, 0);
    assert(b.end() == End::bye && b.bye() == Bye::timeout && b.due(20, nullptr).empty());
    Session l;
    l.open(0, 0, kNoOutfit, "");
    l.take(parse(welcome(1)), 0, 0);
    l.leave();
    out = l.due(5, nullptr);
    assert(out.size() == 3 && out[0] == bye_msg(Bye::leave) && out[2] == bye_msg(Bye::leave) && l.end() == End::left);
  }

  // The look (DESIGN 6.2): hello and presence carry the kept one. A change while seated queues one profile on the
  // reliable queue with the session's name; the same value sends none.
  {
    Session k;
    k.open(0, 9, kNoOutfit, "");
    k.look(4); // Before the first hello: the hello carries it and no profile follows.
    assert(k.due(0, nullptr)[0] == hello_msg(0, 4, kNoOutfit, ""));
    k.take(parse(welcome(1)), 10, 0);
    Presence at;
    at.look = 77; // The glue's place holds no look: the session's own goes out.
    Presence sent = at;
    sent.look = 4;
    out = k.due(200, &at);
    assert(out.size() == 1 && out[0] == presence_msg(1, sent));
    k.look(4);
    assert(k.due(250, nullptr).empty());
    k.look(13);
    out = k.due(330, &at);
    sent.look = 13;
    assert(out.size() == 1 && out[0] == rel_msg(0, profile_msg(13, kNoOutfit, "")) + presence_msg(2, sent));
    k.look(13);
    assert(k.due(340, nullptr).empty()); // Nothing new, nothing resent before 500 ms.
    // No ack: resent at 500 ms, then 1 s later. The relay's ack of 1 frees it: nothing after.
    out = k.due(830, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(0, profile_msg(13, kNoOutfit, "")));
    assert(k.due(1829, nullptr).empty() && k.due(1830, nullptr) == out);
    k.take(parse(ack_msg(1)), 1900, 0);
    assert(!has(k.due(5000, nullptr), kRel));
    k.take(parse(ack_msg(1)), 5100, 0); // An ack that covers nothing in flight is ignored.
    k.look(0); // Back to EVE: profile number 1.
    out = k.due(5200, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(1, profile_msg(0, kNoOutfit, "")));
    k.take(parse(ack_msg(2)), 5300, 0);
    assert(k.due(6000, nullptr).empty());
  }
  // A change after the first hello and before the welcome: the relay keeps the first hello's look, so a profile goes
  // after the welcome.
  {
    Session w;
    w.open(0, 0, kNoOutfit, "");
    assert(w.due(0, nullptr)[0] == hello_msg(0, 0, kNoOutfit, ""));
    w.look(6);
    assert(w.due(500, nullptr)[0] == hello_msg(0, 6, kNoOutfit, ""));
    w.take(parse(welcome(1)), 600, 0);
    out = w.due(610, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(0, profile_msg(6, kNoOutfit, "")));
  }
  // No ack at all: sends at 0, 0.5, 1.5, 3.5 and 7.5 s, then at 15.5 s bye lost three times.
  {
    Session g;
    g.open(0, 0, kNoOutfit, "");
    g.due(0, nullptr);
    g.take(parse(welcome(1)), 0, 0);
    g.look(2);
    int sends = 0;
    for (uint64_t t = 0; t < 15500; t += 50) {
      g.take(parse(pong(0, 0)), t, 0); // The relay is not silent.
      sends += has(g.due(t, nullptr), kRel);
    }
    assert(sends == 5 && g.end() == End::none);
    out = g.due(15500, nullptr);
    assert(out.size() == 3 && out[0] == bye_msg(Bye::lost) && g.end() == End::bye && g.bye() == Bye::lost);
  }
  // Wire 4 (DESIGN 8.2, 16). newest_aseq_wrap: newer is ahead by 1 to 127 modulo 256; 255 then 0 is newer, 200 then
  // not. Only a newer record moves the slot's record and its arrival.
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 255, 16))), 100, 0, 1'000'000);
    assert(slot_of(w, 4).tier == 1 && slots[4].act.aseq == 255 && slots[4].act_arrival_us == 1'000'000);
    w.take(parse(mid(2, entry(4, 0, 17))), 200, 0, 1'100'000);
    assert(slot_of(w, 4).act.aseq == 0 && slots[4].act.action == 17 && slots[4].act_arrival_us == 1'100'000);
    w.take(parse(mid(3, entry(4, 0, 17))), 300, 0, 1'200'000); // The same record again.
    w.take(parse(mid(4, entry(4, 200, 18))), 400, 0, 1'300'000); // Ahead by 200: older.
    assert(slot_of(w, 4).act.aseq == 0 && slots[4].act_arrival_us == 1'100'000 && w.gaps() == 0);
    assert(ids[4] == 11 && names[4] == "Ann" && slots[4].x == 400 && slots[4].yaw == 0x4000);
  }
  // reset_new_steamid: another SteamID in the slot forgets the aseq (and counts act_epoch up).
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 10, 16))), 100, 0, 1000);
    const uint8_t epoch = slot_of(w, 4).act_epoch;
    w.take(parse(rel(1, add(4, 12, "Bea"))), 150, 0, 1500);
    w.take(parse(mid(2, entry(4, 5, 20))), 200, 0, 2000);
    assert(slot_of(w, 4).act.aseq == 5 && slots[4].act_epoch != epoch && ids[4] == 12 && w.gaps() == 0);
  }
  // reset_roster_remove: the slot leaves the table; the next player there starts with a fresh aseq.
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 10, 16))), 100, 0, 1000);
    const uint8_t epoch = slot_of(w, 4).act_epoch;
    w.take(parse(rel(1, std::string{char(kRosterRemove), 4})), 150, 0, 1500);
    assert(slot_of(w, 4).tier == 0 && ids[4] == 0);
    w.take(parse(rel(2, add(4, 11, "Ann"))), 160, 0, 1600);
    w.take(parse(mid(2, entry(4, 5, 20))), 200, 0, 2000);
    assert(slot_of(w, 4).act.aseq == 5 && slots[4].act_epoch != epoch);
  }
  // reset_mid_reentry: back in the mid set after the far set (or after 3 mid ticks without it): aseq forgotten. One
  // lost mid batch is no re-entry.
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 10, 16))), 100, 0, 1000);
    const uint8_t epoch = slot_of(w, 4).act_epoch;
    w.take(parse(mid(3, entry(4, 5, 20))), 300, 0, 3000); // Tick 2 lost: still the mid set, 5 is older than 10.
    assert(slot_of(w, 4).act.aseq == 10 && slots[4].act_epoch == epoch);
    w.take(parse(far(5, 4)), 500, 0, 5000);
    assert(slot_of(w, 4).tier == 2 && slots[4].x == 200 && slots[4].act.aseq == 10);
    w.take(parse(mid(6, entry(4, 5, 20))), 600, 0, 6000);
    assert(slot_of(w, 4).tier == 1 && slots[4].act.aseq == 5 && slots[4].act_epoch != epoch);
    const uint8_t again = slots[4].act_epoch;
    w.take(parse(mid(10, entry(4, 4, 21))), 1000, 0, 10000); // Absent from ticks 7 to 9.
    assert(slot_of(w, 4).act.aseq == 4 && slots[4].act_epoch != again);
    w.take(parse(mid(14, "")), 1400, 0, 14000); // Gone from the mid set for good.
    assert(slot_of(w, 4).tier == 0);
  }
  // no_reset_same_steamid_profile: a roster_add for the same SteamID (look, outfit, name) keeps the aseq: her last
  // move does not replay. Its look, outfit and name are taken.
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 10, 16))), 100, 0, 1000);
    const uint8_t epoch = slot_of(w, 4).act_epoch;
    Outfit o = kNoOutfit;
    o[8] = 101;
    w.take(parse(rel(1, add(4, 11, "Lyra", 0, 3, o))), 150, 0, 1500);
    w.take(parse(mid(2, entry(4, 10, 16))), 200, 0, 2000);
    assert(slot_of(w, 4).act_arrival_us == 1000 && slots[4].act_epoch == epoch && slots[4].look == 3 &&
           slots[4].outfit == o && names[4] == "Lyra");
  }
  // elapsed_math: ago 30, act_age 2, rtt 40: e = 30 + 4 x 2 + 40 / 2 = 58 ms. The sample is stamped arrival - 4 x age.
  {
    Session w = seated();
    w.take(parse(pong(1000 - 40, 0)), 1000, 0);
    w.take(parse(mid(1, entry(4, 1, 16, 2, 30))), 1010, 0, 50'000);
    const bodies::BodySlot &b = slot_of(w, 4);
    assert(b.act.ago_ms + 4 * b.act_age + b.half_rtt_ms == 58 && b.stamp_us == 50'000 - 8'000);
  }
  // action_high_bits_dropped, anim_reserved_bits_dropped: the entry is left out and counted; the slot keeps its record.
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 1, 16))), 100, 0, 1000);
    w.take(parse(mid(2, entry(4, 2, 0x1010))), 200, 0, 2000);
    assert(w.bad() == 1 && slot_of(w, 4).act.aseq == 1);
    w.take(parse(mid(3, entry(4, 2, 16, 0, 0, 0x80))), 300, 0, 3000);
    assert(w.bad() == 2 && slot_of(w, 4).act.aseq == 1 && w.mids() == 1);
  }
  // bad_outfit_is_zero: a roster_add with a malformed outfit keeps the player with kNoOutfit (ver 1 and zeros).
  {
    Session w = seated();
    Outfit o = kNoOutfit;
    o[0] = 2, o[8] = 101;
    w.take(parse(rel(1, add(5, 13, "Cy", 0, 0, o))), 100, 0, 1000);
    w.take(parse(mid(1, entry(5, 1, 16))), 200, 0, 2000);
    assert(w.bad() == 1 && w.members().at(5).outfit == kNoOutfit && slot_of(w, 5).outfit == kNoOutfit);
  }
  // look_outfit_kept: each member's look and outfit go into its slot.
  {
    Session w = seated();
    Outfit o = kNoOutfit;
    o[1] = 1, o[4] = 3, o[12] = 0xca;
    w.take(parse(rel(1, add(6, 14, "Di", 1, 7, o))), 100, 0, 1000);
    w.take(parse(mid(1, entry(6, 1, 16) + entry(4, 1, 16))), 200, 0, 2000);
    assert(slot_of(w, 6).look == 7 && slots[6].outfit == o && slots[4].look == 0 && slots[4].outfit == kNoOutfit);
    assert(w.members().at(6).group && w.members().at(6).look == 7);
  }
  // history (wire 6, #233): a mid entry's lean, roll and older records go into the slot with the newest record; a jump
  // the history covers is no gap: last aseq 2, newest 10 with 4 older (9 to 6) leaves 3 never seen (5 to 3). A mid
  // re-entry still resets the aseq; its history goes along for the game thread to ignore.
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 2, 16))), 100, 0, 1000);
    w.take(parse(mid(2, entry_h(4, 10, 20, -25, {19, 18, 17, 16}, 117), 1)), 200, 0, 2000);
    const bodies::BodySlot &b = slot_of(w, 4);
    assert(b.act.aseq == 10 && b.act.action == 20 && b.lean == -25 && b.roll == 117 && b.prev_n == 4 &&
           w.gaps() == 3);
    assert(b.prev[0].aseq == 9 && b.prev[0].action == 19 && b.prev[0].ago_ms == 40 && b.prev[3].aseq == 6 &&
           b.prev[3].action == 16 && b.prev[3].ago_ms == 70 && b.act_arrival_us == 2000);
    w.take(parse(mid(3, entry_h(4, 11, 21, 3, {20}), 1)), 300, 0, 3000); // One ahead: nothing missed.
    assert(slot_of(w, 4).prev_n == 1 && slots[4].prev[0].aseq == 10 && slots[4].lean == 3 && w.gaps() == 3);
    const uint8_t epoch = slots[4].act_epoch;
    w.take(parse(mid(7, entry_h(4, 30, 22, 0, {21, 20}), 1)), 700, 0, 7000); // Absent from ticks 4 to 6.
    assert(slot_of(w, 4).act.aseq == 30 && slots[4].act_epoch != epoch && slots[4].prev_n == 2 && w.gaps() == 3);
    w.take(parse(far(9, 4)), 900, 0, 9000); // A far sample: no lean, no roll.
    assert(slot_of(w, 4).tier == 2 && slots[4].lean == 0 && slots[4].roll == 0);
  }
  // rb_gap_counted: aseq 4 then 7 is a gap of 2 (two moves never seen).
  {
    Session w = seated();
    w.take(parse(mid(1, entry(4, 4, 16))), 100, 0, 1000);
    w.take(parse(mid(2, entry(4, 7, 16))), 200, 0, 2000);
    assert(w.gaps() == 2 && slot_of(w, 4).act.aseq == 7);
  }
  // profile_one_a_second: two changes 300 ms apart give one profile now, then one more 1 s after it with the newest
  // values.
  {
    Session w = seated();
    w.due(10, nullptr);
    Outfit o = kNoOutfit;
    o[8] = 101;
    w.outfit(o);
    out = w.due(100, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(0, profile_msg(0, o, "")));
    w.take(parse(std::string{char(kAck), 1, 0}), 150, 0);
    w.look(2);
    w.outfit(kNoOutfit);
    assert(!has(w.due(400, nullptr), kRel) && !has(w.due(1149, nullptr), kRel));
    out = w.due(1150, nullptr); // 1 s after the relay's ack of the first.
    assert(out.size() == 1 && out[0] == rel_msg(1, profile_msg(2, kNoOutfit, "")));
    w.take(parse(std::string{char(kAck), 2, 0}), 1200, 0);
    assert(!has(w.due(3000, nullptr), kRel));
  }
  // profile_waits_for_ack: the relay counts its second from when it took the last profile, so a resend or a slower
  // datagram would get the next one dropped. The next profile goes 1 s after the last one's ack.
  {
    Session w = seated();
    w.due(10, nullptr);
    w.look(3);
    out = w.due(100, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(0, profile_msg(3, kNoOutfit, "")));
    w.look(4);
    const std::string second = profile_msg(4, kNoOutfit, "");
    for (uint64_t t : {1100u, 1600u, 2000u}) // No ack yet: only the first one's resends go out.
      for (const std::string &d : w.due(t, nullptr))
        assert(d.find(second) == std::string::npos);
    w.take(parse(std::string{char(kAck), 1, 0}), 2100, 0);
    assert(!has(w.due(3099, nullptr), kRel));
    out = w.due(3100, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(1, second));
  }
  // presence_from_latest: the game thread's latest state while it is fresh, else realm at's place; Lua's state bits
  // and the gun stance merged in; one aseq over the game thread's records and realm at's shots.
  {
    Mine me;
    Presence at, p;
    at.x = 5, at.y = 6, at.z = 7, at.yaw = 9;
    acts::LatestValue v;
    v.x = 1000, v.y = 2000, v.z = 3000, v.yaw = 0x8000, v.vx = 50, v.state = 0x01, v.anim = acts::kModeAir;
    v.acts[0] = {3, 100, 0, 0x10}, v.act_seen_us[0] = 9'950'000, v.at_us = 9'990'000;
    AtExtra x;
    x.state = 0x04;
    assert(!me.make(nullptr, nullptr, x, 0x77, 10'000'000, p));
    assert(me.make(&v, &at, x, 0x77, 10'000'000, p));
    assert(p.map == 0x77 && p.x == 1000 && p.z == 3000 && p.yaw == 0x8000 && p.vx == 50 && p.state == 0x05 &&
           p.anim == acts::kModeAir && p.act.aseq == 1 && p.act.action == 100 && p.act.arg == 0x10 &&
           p.act.ago_ms == 50);
    x.stance = true; // Air stays air; the rifle bit goes on.
    assert(me.make(&v, &at, x, 0x77, 10'000'000, p) && p.anim == (acts::kModeAir | 0x20) && p.act.aseq == 1);
    v.anim = acts::kModeLockOn | 0x10; // Lock-on gives way to aim; sprint stays.
    assert(me.make(&v, &at, x, 0x77, 10'000'000, p) && p.anim == (acts::kModeAim | 0x10 | 0x20));
    // Stale (500 ms): realm at's place and Lua's bits only.
    assert(me.make(&v, &at, x, 0x77, 10'489'999, p) && p.x == 1000);
    assert(me.make(&v, &at, x, 0x77, 10'490'000, p) && p.x == 5 && p.y == 6 && p.yaw == 9 && p.state == 0x04 &&
           p.anim == (acts::kModeAim | 0x20) && p.act.aseq == 1 && p.act.ago_ms == 540);
    // A shot newer than the last record: the next aseq. realm at repeats it 60 ms off: the same shot.
    x.shot_id = 400, x.shot_us = 10'500'000;
    assert(me.make(&v, &at, x, 0x77, 10'600'000, p) && p.act.aseq == 2 && p.act.action == 400 && p.act.arg == 0 &&
           p.act.ago_ms == 100);
    x.shot_us = 10'560'000;
    assert(me.make(&v, &at, x, 0x77, 10'700'000, p) && p.act.aseq == 2 && me.lost() == 0);
    // A game thread record seen before that shot (made before the newest one sent): lost and counted. One seen after
    // it: the next aseq.
    v.acts[0] = {4, 101, 0, 0}, v.act_seen_us[0] = 10'400'000;
    assert(me.make(&v, &at, x, 0x77, 10'800'000, p) && p.act.aseq == 2 && me.lost() == 1);
    v.acts[0] = {5, 102, 0, 0}, v.act_seen_us[0] = 10'750'000, v.at_us = 10'790'000;
    assert(me.make(&v, &at, x, 0x77, 10'800'000, p) && p.act.aseq == 3 && p.act.action == 102 && p.x == 1000);
    // The session sends it with the record at offset 34, then the shot of 300 ms ago as its one older record (wire 6).
    Session w = seated();
    w.due(100, nullptr); // The roster_add's ack.
    out = w.due(200, &p);
    assert(out.size() == 1 && out[0].size() == 48 && uint8_t(out[0][34]) == 3 && uint8_t(out[0][35]) == 102);
    assert(out[0][42] == 1 && uint8_t(out[0][43]) == 400 % 256 && uint8_t(out[0][44]) == 400 / 256);
  }
  // history (wire 6, #233): every Watch record since the last read gets a Mine aseq, oldest first, a shot between them
  // in its place by time; the presence carries the newest and the older ones younger than 500 ms, each with its ago.
  {
    Mine me;
    Presence p;
    AtExtra x;
    acts::LatestValue v;
    const auto set = [&v](std::initializer_list<std::pair<acts::Act, uint64_t>> recs, uint64_t now) {
      v.acts = {}, v.act_seen_us = {}, v.at_us = now;
      size_t i = 0;
      for (const auto &[a, seen] : recs)
        v.acts[i] = a, v.act_seen_us[i++] = seen;
    };
    // The first read takes the newest alone: the older ones were never hers to send.
    set({{{7, 100, 0, 0}, 9'900'000}, {{6, 99, 0, 0}, 9'800'000}}, 10'000'000);
    assert(me.make(&v, nullptr, x, 1, 10'000'000, p) && p.act.aseq == 1 && p.act.action == 100 && p.prev_n == 0);
    // Two records in one read: both get Mine aseqs, oldest first. The presence holds both older ones (within 500 ms).
    set({{{9, 102, 0, 0x80}, 10'050'000}, {{8, 101, 0, 0}, 10'000'000}, {{7, 100, 0, 0}, 9'900'000}}, 10'060'000);
    assert(me.make(&v, nullptr, x, 1, 10'100'000, p));
    assert(p.act.aseq == 3 && p.act.action == 102 && p.act.arg == 0x80 && p.act.ago_ms == 50 && p.prev_n == 2);
    assert(p.prev[0].aseq == 2 && p.prev[0].action == 101 && p.prev[0].ago_ms == 100);
    assert(p.prev[1].aseq == 1 && p.prev[1].action == 100 && p.prev[1].ago_ms == 200);
    assert(presence_msg(1, p).size() == 43 + 2 * 5 && me.lost() == 0);
    // A record 500 ms old or more is out of the history.
    v.at_us = 10'450'000, v.lean = 25, v.roll = -120; // Her lean and roll (#234) go out while it is fresh.
    assert(me.make(&v, nullptr, x, 1, 10'450'000, p) && p.act.aseq == 3 && p.prev_n == 1 && p.prev[0].ago_ms == 450);
    assert(p.lean == 25 && p.roll == -120);
    Presence at_place;
    // Stale: realm at's place, no lean, no roll.
    assert(me.make(&v, &at_place, x, 1, 10'950'000, p) && p.lean == 0 && p.roll == 0);
    v.at_us = 10'600'000;
    assert(me.make(&v, nullptr, x, 1, 10'600'000, p) && p.act.ago_ms == 550 && p.prev_n == 0);
    // Watch 9 to 17 between two reads: the 5 it kept get aseqs 4 to 8, the 3 that left it count as lost.
    set({{{17, 117, 0, 0}, 11'040'000}, {{16, 116, 0, 0}, 11'030'000}, {{15, 115, 0, 0}, 11'020'000},
         {{14, 114, 0, 0}, 11'010'000}, {{13, 113, 0, 0}, 11'000'000}}, 11'040'000);
    assert(me.make(&v, nullptr, x, 1, 11'050'000, p) && me.lost() == 3 && p.act.aseq == 8 && p.act.action == 117);
    assert(p.prev_n == 4 && p.prev[0].aseq == 7 && p.prev[0].action == 116 && p.prev[3].aseq == 4 &&
           p.prev[3].action == 113 && p.prev[3].ago_ms == 50);
    // A shot seen between two game thread records of the same pass takes the middle aseq.
    set({{{19, 201, 0, 0}, 11'200'000}, {{18, 200, 0, 0}, 11'100'000}, {{17, 117, 0, 0}, 11'040'000}}, 11'200'000);
    x.shot_id = 400, x.shot_us = 11'150'000;
    assert(me.make(&v, nullptr, x, 1, 11'250'000, p) && p.act.aseq == 11 && p.act.action == 201);
    assert(p.prev_n == 4 && p.prev[0].aseq == 10 && p.prev[0].action == 400 && p.prev[0].ago_ms == 100 &&
           p.prev[1].aseq == 9 && p.prev[1].action == 200 && p.prev[2].action == 117 && me.lost() == 3);
  }
  // tier_flip_keeps_who: mid, far, then mid again: the same SteamID, so the feed's who stays.
  {
    Session w = seated();
    bodies::Feed feed;
    uint32_t who = 0;
    const uint16_t ticks[] = {1, 5, 6};
    const uint8_t tiers[] = {1, 2, 1};
    for (int i = 0; i < 3; ++i) {
      w.take(parse(i == 1 ? far(ticks[i], 4) : mid(ticks[i], entry(4, 1, 16))), 100 * ticks[i], 0, 1000 * ticks[i]);
      assert(slot_of(w, 4).tier == tiers[i]);
      feed.pass(1'000'000 * ticks[i], slots, ids, names);
      assert(slots[4].who != 0 && (i == 0 || slots[4].who == who));
      who = slots[4].who;
    }
  }
  // Wire 5. travel goes out as a rel and is resent until acked: the declaration waits for the welcome like any rel.
  {
    Session t;
    t.open(0, 0, kNoOutfit, "");
    t.due(0, nullptr);
    t.travel(4, true, -63228, 151213, -15800);
    assert(!has(t.due(10, nullptr), kRel)); // Before the welcome: hellos only.
    t.take(parse(welcome(1)), 20, 0);
    const std::string put = rel_msg(0, travel_msg(4, true, -63228, 151213, -15800));
    out = t.due(30, nullptr);
    assert(out.size() == 1 && out[0] == put);
    assert(t.due(529, nullptr).empty() && t.due(530, nullptr) == out); // Resent after 500 ms.
    t.take(parse(ack_msg(1)), 600, 0);
    assert(!has(t.due(5000, nullptr), kRel));
    t.travel(2, false, 0, 0, 0); // The next one is rel 1.
    out = t.due(5010, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(1, travel_msg(2, false, 0, 0, 0)));
  }
  // A welcome after a map change queues travel load first: rel 0 is the load, a declaration made after the open
  // follows it.
  {
    Session m;
    m.open(0, 0, kNoOutfit, "", true);
    m.due(0, nullptr);
    m.travel(1, true, 1, 2, 3);
    m.take(parse(welcome(1)), 10, 0);
    out = m.due(20, nullptr);
    assert(out.size() == 1 &&
           out[0] == rel_msg(0, travel_msg(3, false, 0, 0, 0)) + rel_msg(1, travel_msg(1, true, 1, 2, 3)));
    Session same; // The same map: no load.
    same.open(0, 0, kNoOutfit, "");
    same.due(0, nullptr);
    same.take(parse(welcome(1)), 10, 0);
    assert(!has(same.due(20, nullptr), kRel));
  }
  // bye removed ends with the removed word.
  {
    Session r;
    r.open(0, 0, kNoOutfit, "");
    r.take(parse(welcome(1)), 0, 0);
    r.take(parse(std::string{char(kBye), 9}), 10, 0);
    assert(r.end() == End::bye && r.bye() == Bye::removed && std::string(word(r.bye())) == "removed");
    r.travel(3, false, 0, 0, 0); // Ended: nothing queued, nothing sent.
    assert(r.due(20, nullptr).empty() && r.card().reason.empty());
  }
  // bye kicked (wire 8) ends with its sanction card kept for the realm (join.h's ended).
  {
    Session k;
    k.open(0, 0, kNoOutfit, "");
    k.take(parse(welcome(1)), 0, 0);
    // A ban with no end, no case, no rule, the reason Spam.
    const std::string bye = std::string{char(kBye), 8, 1, 0} + std::string(8, '\xff') + std::string(9, '\0') + "\x04Spam";
    k.take(parse(bye), 10, 0);
    assert(k.end() == End::bye && k.bye() == Bye::kicked && k.card().kind == kCardBan && k.card().until == -1 &&
           k.card().reason == "Spam");
  }
  // Chat (relay.md "chat"): our lines go as chat rels after the welcome, one a second (the relay's chat bucket), four
  // waiting at most; a refused one gives Lua a fail line. Hers reach Lua's lines with her roster name (else '#' and the
  // last 4 digits of her SteamID) and the scope, cleaned as the relay cleans. They are never a log line: the log's chat
  // line holds counts only.
  {
    std::string text;
    uint32_t id = 9;
    assert(say_scope("\tsay hi there\n", text, id) == 0 && text == "hi there\n" && id == 0);
    // A global line carries Lua's id of it: 1 to 9 digits and a space. One without is no line.
    assert(say_scope("\tglobal 7 x", text, id) == 2 && text == "x" && id == 7);
    assert(say_scope("\tglobal 123456789 4 u", text, id) == 2 && text == "4 u" && id == 123456789);
    for (const char *odd : {"\tglobal x", "\tglobal 7", "\tglobal 7x", "\tglobal  7 x", "\tglobal 1234567890 x"}) {
      id = 9;
      assert(say_scope(odd, text, id) == kNoScope && id == 0);
    }
    assert(say_scope("\tchannel x", text, id) == kNoScope); // The mod offers no channel line.
    assert(say_scope("hi", text, id) == kNoScope && say_scope("\tshout x", text, id) == kNoScope);
    assert(say_scope("say hi", text, id) == kNoScope && say_scope("", text, id) == kNoScope);

    Session c;
    c.open(0, 0, kNoOutfit, "");
    assert(!c.say(0, "too soon") && c.take_chat() == std::vector<std::string>{"fail"}); // Before the welcome.
    c.due(0, nullptr);
    c.take(parse(welcome(1)), 0, 0);
    c.take(parse(rel(0, add(4, 76561198100000011ull, "Lily Rose"))), 0, 0);
    c.take_lines();
    assert(c.due(1, nullptr).size() == 1); // The roster's ack.
    assert(c.say(2, " Hello\x01\xe2\x80\xae all \n") && c.say(0, "two") && c.say(0, "three") && c.say(0, "four"));
    assert(!c.say(0, "five") && !c.say(0, " \x01 ") && !c.say(kNoScope, "x"));
    assert(c.take_chat() == (std::vector<std::string>{"slowmode 0", "fail", "fail", "fail"}));
    auto out = c.due(100, nullptr);
    assert(out.size() == 1 && out[0] == rel_msg(0, chat_msg(2, "Hello all")));
    assert(out[0] == bytes_of({0x22, 0, 0, 0x41, 2, 9}) + "Hello all");
    assert(!has(c.due(599, nullptr), kRel)); // One a second; its resend not due yet either.
    out = c.due(1100, nullptr);             // Resent with the next one: rels 0 and 1.
    assert(out.size() == 1 && out[0] == rel_msg(0, chat_msg(2, "Hello all")) + rel_msg(1, chat_msg(0, "two")));
    c.take(parse(ack_of(2)), 1150, 0);
    assert(c.say(0, "five") && "room again");
    out = c.due(2100, nullptr); // The ping goes after it.
    const std::string third = rel_msg(2, chat_msg(0, "three"));
    assert(out.size() == 1 && out[0].compare(0, third.size(), third) == 0 && out[0].size() == third.size() + 5);
    assert(c.take_chat_count(2100).empty()); // The log's count line comes a minute after this first count.

    // Hers (wire 9): the name the relay's chat carries, cleaned; for an empty one the roster's name, else #0042 (zero
    // padded); say, channel or global; the text cleaned; in order.
    const auto chat_in = [](uint8_t scope, uint64_t from, const std::string &name, const std::string &line) {
      std::string m(1, char(kChatIn));
      m += char(scope), le(m, from, 8), m += char(name.size()), m += name, m += char(line.size()), m += line;
      return m;
    };
    c.take(parse(rel(1, chat_in(2, 76561198100000011ull, "", "  salut\x01 ")) +
                 rel(2, chat_in(0, 76561198100000042ull, "", "near")) + rel(3, chat_in(0, 5, "", "\x01\x02")) +
                 rel(4, chat_in(1, 76561198100000011ull, "", "map")) +
                 rel(5, chat_in(2, 76561198100000011ull, "Lily", "named")) + // Her roster slot, the relay's name.
                 rel(6, chat_in(2, 76561198100000077ull, "Kaya\x01", "far"))), // No roster slot: another channel.
           2200, 0);
    const std::vector<std::string> got = c.take_chat();
    assert(got.size() == 5 && got[0] == "realm global Lily Rose\tsalut" && got[1] == "realm say #0042\tnear" &&
           got[2] == "realm channel Lily Rose\tmap" && got[3] == "realm global Lily\tnamed" &&
           got[4] == "realm global Kaya?\tfar");
    const std::vector<std::string> logged = c.take_lines();
    assert(logged.empty() && c.take_chat_count(2200).empty());

    // More than 64 lines waiting for Lua: the rest dropped and counted.
    std::string many;
    for (int i = 0; i < 70; ++i)
      many += rel(uint16_t(7 + i), chat_in(0, 7, "", "x"));
    c.take(parse(many), 2300, 0);
    assert(c.take_chat().size() == 64);
    // The glue asks at each pass of 50 ms: one line for the whole minute, counts only.
    for (uint64_t ms = 2300; ms < 62100; ms += 50)
      assert(c.take_chat_count(ms).empty());
    const std::string counted = c.take_chat_count(62100);
    assert(counted == "chat: 69 in, 3 out, 6 dropped");
    for (const char *secret :
         {"salut", "near", "Hello", "three", "Lily", "Kaya", "named", "far", "#0042", "76561198100000042"})
      assert(counted.find(secret) == std::string::npos);
    // None moved: no line. The next minute starts at the next count.
    assert(c.take_chat_count(62150).empty() && c.take_chat_count(200000).empty());
    c.take(parse(rel(77, chat_in(0, 7, "", "x"))), 200100, 0);
    assert(c.take_chat_count(200100).empty() && c.take_chat_count(260099).empty() &&
           c.take_chat_count(260100) == "chat: 1 in, 0 out");
    c.take_chat();
    // A session that ends says its last counts at once.
    {
      Session e = c;
      e.take(parse(rel(78, chat_in(0, 7, "", "x"))), 260200, 0);
      assert(e.take_chat_count(260200).empty());
      e.take(parse(bytes_of({kBye, 1})), 260300, 0);
      assert(e.end() == End::bye && e.take_chat_count(260300) == "chat: 1 in, 0 out");
    }
    // The glue closes a session it leaves with no further pass: those counts go in the next session's line.
    {
      Session n = c;
      n.take(parse(rel(78, chat_in(0, 7, "", "x"))), 260200, 0);
      assert(n.take_chat_count(260200).empty());
      n.leave();
      n.open(0, 0, kNoOutfit, "");
      assert(n.take_chat_count(320199).empty() && n.take_chat_count(320200) == "chat: 1 in, 0 out");
    }

    // The leave: nothing more goes; a line typed then is refused.
    c.leave();
    assert(!c.say(0, "late") && c.take_chat() == std::vector<std::string>{"fail"});
  }
  // The slowmode (wire 9, relay.md "Limits"): N from the welcome, then from notice slowmode, each handed on to Lua once
  // as "slowmode <n>"; notice slowed as "slowed <s> <id>". A global line waits at the front of the queue while the last one
  // is in flight and until N s minus the relay's grace of 1 s after its ack, the say line behind it too. N = 0 holds
  // nothing.
  {
    Session g;
    g.open(0, 0, kNoOutfit, "");
    g.due(0, nullptr);
    g.take(parse(welcome(1, 1795564800000ull, 5)), 0, 0);
    assert(g.take_chat() == std::vector<std::string>{"slowmode 5"});
    g.take(parse(welcome(1, 1795564800000ull, 5)), 10, 0); // A repeated welcome with the same N: nothing new.
    assert(g.take_chat().empty());
    assert(g.say(2, "a", 1) && g.say(2, "b", 2) && g.say(0, "c"));
    // sent: the line goes in that rel and no line goes in the one after. held: no line goes in that rel.
    const auto goes = [](const std::vector<std::string> &out, uint16_t rel) {
      for (const std::string &plain : out)
        if (plain.find(rel_msg(rel, std::string(1, char(kChatOut)))) != std::string::npos)
          return true;
      return false;
    };
    const auto sent = [&](uint64_t ms, uint16_t rel, const std::string &chat) {
      const std::vector<std::string> out = g.due(ms, nullptr);
      return out.size() == 1 && out[0].find(rel_msg(rel, chat)) != std::string::npos && !goes(out, uint16_t(rel + 1));
    };
    const auto held = [&](uint64_t ms, uint16_t rel) { return !goes(g.due(ms, nullptr), rel); };
    assert(sent(100, 0, chat_msg(2, "a")));
    assert(held(1100, 1) && held(5100, 1) && held(8000, 1)); // a not acked yet: b waits, even past 5 s.
    g.take(parse(ack_of(1)), 8200, 0);               // The relay took a by 8200: b from 8200 + 5000 - 1000.
    assert(held(12199, 1) && sent(12200, 1, chat_msg(2, "b")) && sent(13200, 2, chat_msg(0, "c")));
    // A live change: 2 s minus the grace from the ack of b.
    g.take(parse(rel(0, notice(kSlowmode, 2))), 14300, 0);
    assert(g.take_chat() == std::vector<std::string>{"slowmode 2"} && g.take_lines().back() == "notice: slowmode");
    g.take(parse(ack_of(3)), 14400, 0);
    assert(g.say(2, "d", 4) && held(15399, 3) && sent(15400, 3, chat_msg(2, "d")));
    // The relay refused d, sent in rel 3: Lua gets the seconds and d's id; the log line names the code only.
    g.take(parse(rel(1, notice(kSlowed, 4, 3))), 16500, 0);
    assert(g.take_chat() == std::vector<std::string>{"slowed 4 4"} && g.take_lines().back() == "notice: slowed");
    // A welcome with another N (a repeated hello after a change): handed on.
    g.take(parse(welcome(1, 1795564800000ull, 0)), 16600, 0);
    assert(g.take_chat() == std::vector<std::string>{"slowmode 0"});
    // N = 0: no hold, not even while the last one flies: one chat rel a second only.
    assert(g.say(2, "e", 5) && g.say(2, "f", 6) && sent(16400, 4, chat_msg(2, "e")) &&
           sent(17400, 5, chat_msg(2, "f")));
    // The slowmode lines pass the 64-line cap of the chat lines.
    std::string one(1, char(kChatIn)), many;
    one += char(0), le(one, 7, 8), one += char(0), one += char(1), one += "x"; // say "x", no name.
    for (int i = 0; i < 64; ++i)
      many += rel(uint16_t(2 + i), one);
    many += rel(66, notice(kSlowed, 3, 5)) + rel(67, notice(kSlowmode, 9));
    g.take(parse(many), 18500, 0);
    const std::vector<std::string> got = g.take_chat();
    assert(got.size() == 66 && got[64] == "slowed 3 6" && got[65] == "slowmode 9");
  }
  // A refusal names the global line the relay refused by Lua's id, never the newest one she typed (CHECK-SLOWMODE
  // finding 2, CHECK-FINAL finding 1): with N = 0 Lua handed on 7 then 8. 7 left in rel 0, 8 waits its second when
  // staff turn the slowmode on and the relay refuses 7. The notice's chat_rel names rel 0, so Lua marks 7 even when
  // the notice comes after 8 left. A refusal before any global line of the session, or of a rel that held none, names
  // id 0, which marks no line.
  {
    Session r;
    r.open(0, 0, kNoOutfit, "");
    r.due(0, nullptr);
    r.take(parse(welcome(1)), 0, 0);
    r.take(parse(rel(0, notice(kSlowed, 2, 0))), 10, 0);
    assert(r.take_chat() == (std::vector<std::string>{"slowmode 0", "slowed 2 0"}));
    assert(r.say(2, "seven", 7) && r.say(2, "eight", 8));
    const std::vector<std::string> out = r.due(100, nullptr);
    assert(out.size() == 1 && out[0].find(rel_msg(0, chat_msg(2, "seven"))) != std::string::npos &&
           out[0].find("eight") == std::string::npos);
    r.take(parse(ack_of(1) + rel(1, notice(kSlowmode, 5)) + rel(2, notice(kSlowed, 5, 0))), 300, 0);
    assert(r.take_chat() == (std::vector<std::string>{"slowmode 5", "slowed 5 7"}));
    // The notice comes late, after 8 left in rel 1 (a gap the relay's resend filled): it still names 7.
    Session late;
    late.open(0, 0, kNoOutfit, "");
    late.due(0, nullptr);
    late.take(parse(welcome(1)), 0, 0);
    assert(late.say(2, "seven", 7) && late.say(2, "eight", 8));
    late.due(100, nullptr);
    late.take(parse(ack_of(1)), 300, 0);
    assert(late.due(1100, nullptr)[0].find(rel_msg(1, chat_msg(2, "eight"))) != std::string::npos);
    late.take(parse(ack_of(2) + rel(0, notice(kSlowmode, 5)) + rel(1, notice(kSlowed, 5, 0))), 1300, 0);
    late.take(parse(rel(2, notice(kSlowed, 4, 1)) + rel(3, notice(kSlowed, 4, 9))), 1400, 0);
    assert(late.take_chat() == (std::vector<std::string>{"slowmode 0", "slowmode 5", "slowed 5 7", "slowed 4 8",
                                                         "slowed 4 0"}));
    // The last 128 global lines are kept: a notice for the one before them names id 0.
    Session kept;
    kept.open(0, 0, kNoOutfit, "");
    kept.due(0, nullptr);
    kept.take(parse(welcome(1)), 0, 0);
    for (uint16_t i = 0; i < 129; ++i) {
      assert(kept.say(2, "x", 100u + i));
      kept.due(1000u * (i + 1), nullptr);
      kept.take(parse(ack_of(uint16_t(i + 1))), 1000u * (i + 1) + 10, 0);
    }
    kept.take(parse(rel(0, notice(kSlowed, 2, 0)) + rel(1, notice(kSlowed, 2, 1)) + rel(2, notice(kSlowed, 2, 128))),
              130000, 0);
    assert(kept.take_chat() == (std::vector<std::string>{"slowmode 0", "slowed 2 0", "slowed 2 101", "slowed 2 228"}));
  }
  // Staff (SBO-Server relay.md "join" s=1): the relay gives a staff session 0 in the welcome and in each live change,
  // whatever N the others get. 0 holds nothing: her global lines go one a second, the last one still in flight.
  {
    Session st;
    st.open(0, 0, kNoOutfit, "");
    st.due(0, nullptr);
    st.take(parse(welcome(1, 1795564800000ull, 0)), 0, 0);
    assert(st.take_chat() == std::vector<std::string>{"slowmode 0"});
    const auto went = [&st](uint64_t ms, uint16_t n, const std::string &chat) {
      const std::vector<std::string> out = st.due(ms, nullptr);
      return out.size() == 1 && out[0].find(rel_msg(n, chat)) != std::string::npos &&
             out[0].find(rel_msg(uint16_t(n + 1), std::string(1, char(kChatOut)))) == std::string::npos;
    };
    assert(st.say(2, "a", 1) && st.say(2, "b", 2));
    assert(went(100, 0, chat_msg(2, "a")) && went(1100, 1, chat_msg(2, "b"))); // a not acked: b goes all the same.
    st.take(parse(rel(0, notice(kSlowmode, 0))), 1200, 0); // Staff set 30 for the others: 0 for her.
    assert(st.take_chat() == std::vector<std::string>{"slowmode 0"});
    assert(st.say(2, "c", 3) && st.say(2, "d", 4));
    assert(went(2100, 2, chat_msg(2, "c")) && went(3100, 3, chat_msg(2, "d")));
  }
  std::puts("mmo_session_test ok");
}
