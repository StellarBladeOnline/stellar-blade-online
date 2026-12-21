// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/wire.h against SBO-Server's docs/relay.md, revision 9: the header and nonce of its two test vectors, the
// size of each message the game sends, every relay message read back, each rule that drops a whole datagram, the
// replay window and the wrap of u16 numbers; the byte vectors of SBO-Server's world/tests/wire_test.cpp (revision 6),
// the viewer's range rules on mid and far entries and on the outfit record, the batch caps 35 and 119; revision 5's
// travel and the close reason removed; revision 6's lean and roll bytes and up to four older action records in
// presence and mid entries; revision 7's announce; revision 8's sanction card in bye kicked: the four bye vectors of
// SBO-Server's docs/relay.md read and encoded again, each rule that drops it; its mute and mute_end vectors read, each
// rule that drops a mute; revision 9's global scope both ways and the sender's name in the relay's chat, relay.md's
// vector and the vectors of SBO-Server's wire9(), each rule that drops it; the welcome's slowmode_s and the notice
// codes slowed and slowmode, relay.md's three vectors, each range that drops them; slowed's chat_rel.
#include "online/mmo/wire.h"

#include <cassert>
#include <cstdio>
#include <cstring>

using namespace sbo::mmo;

namespace {
std::string hex(const uint8_t *p, size_t n) {
  static const char *d = "0123456789abcdef";
  std::string s;
  for (size_t i = 0; i < n; ++i)
    s += d[p[i] >> 4], s += d[p[i] & 15];
  return s;
}
std::string bytes(std::initializer_list<int> b) {
  std::string s;
  for (int v : b)
    s.push_back(char(v));
  return s;
}
void le(std::string &s, uint64_t v, int n) {
  for (int i = 0; i < n; ++i)
    s.push_back(char(v >> (8 * i)));
}
bool read_text(const std::string &s, std::vector<In> &out) {
  return read(reinterpret_cast<const uint8_t *>(s.data()), s.size(), out);
}
std::string rel(uint16_t n, const std::string &inner) {
  std::string s(1, char(kRel));
  le(s, n, 2);
  return s + inner;
}
std::string unhex(const char *h) {
  std::string s;
  for (; h[0] && h[1]; h += 2)
    s.push_back(char(std::stoi(std::string(h, 2), nullptr, 16)));
  return s;
}
std::string text(const Outfit &o) { return std::string(reinterpret_cast<const char *>(o.data()), o.size()); }
// SBO-Server's kOutfit: ver 1, ponytail length 2 (Removed), pad 0, colours 0 3 255 254, suit 101, hair 202, ear 0,
// face 301.
const char *const kOutfitHex = "010200000003fffe65000000ca000000000000002d010000";
Outfit outfit_of(const char *h) {
  Outfit o{};
  const std::string b = unhex(h);
  std::memcpy(o.data(), b.data(), o.size());
  return o;
}
// A mid entry of 34 bytes and 5 per older record: slot, place, yaw, velocity, state, anim, age, the action record,
// lean, roll, prev_n, then the older records (action, ago, arg).
std::string mid_entry(uint8_t slot, uint16_t state, uint8_t anim, uint16_t action, int8_t lean = 0,
                      std::initializer_list<uint16_t> prev = {}, int8_t roll = 0) {
  std::string e(1, char(slot));
  le(e, 100, 4), le(e, 200, 4), le(e, 300, 4), le(e, 0, 2), le(e, 0, 6), le(e, state, 2);
  e += char(anim), e += char(1), e += char(7), le(e, action, 2), le(e, 50, 2), e += char(0);
  e += char(lean), e += char(roll), e += char(prev.size());
  uint16_t ago = 60;
  for (uint16_t a : prev)
    le(e, a, 2), le(e, ago, 2), e += char(0x10), ago += 10;
  return e;
}
} // namespace

int main() {
  // The vectors' header and nonce bytes: session 0a1b2c3d, seq 1, then dir 1 with seq 4294967298.
  const auto h = header(0x0a1b2c3du, 1);
  assert(hex(h.data(), h.size()) == "3d2c1b0a0100000000000000");
  const auto n = nonce(kRelayDir, 4294967298ull);
  assert(hex(n.data(), n.size()) == "010000000200000001000000");
  assert(hex(nonce(kGameDir, 1).data(), 12) == "000000000100000000000000");
  assert(kMinDatagram == 29 && kMaxDatagram == 1228);

  // The game's messages, sized as relay.md's table says. The vector's ping: 03e8030000.
  const std::string ping = ping_msg(1000);
  assert(hex(reinterpret_cast<const uint8_t *>(ping.data()), ping.size()) == "03e8030000");
  assert(hello_msg(0, 0, kNoOutfit, "").size() == 33 && hello_msg(1, 7, kNoOutfit, "EVE").size() == 36);
  const std::string hello = hello_msg(0, 0x01020304, kNoOutfit, "EVE");
  // wire 9 in hello (SBO-Server's relay-global-chat: a relay of another wire refuses the join, then the hello).
  assert(kRealmWire == 9 && hello == bytes({0x01, 9, 0, 0, 4, 3, 2, 1}) + text(kNoOutfit) + bytes({3, 'E', 'V', 'E'}));
  // Since revision 3 the game sends an empty name: sbo-api names her (relay.md "Join over HTTPS", n=).
  assert(hello_msg(0, 0, kNoOutfit, "") == bytes({0x01, 9, 0, 0, 0, 0, 0, 0, 1}) + std::string(23, '\0') + bytes({0}));
  assert(hello_msg(0, 0, kNoOutfit, std::string(60, 'a')).size() == 33 + 48);
  // A 48-byte cut never splits a character: 47 ASCII bytes then a 2-byte é keeps 47.
  assert(hello_msg(0, 0, kNoOutfit, std::string(47, 'a') + "\xc3\xa9").size() == 33 + 47);
  Presence p;
  p.map = 0x77c240fe, p.x = -100, p.y = 2, p.z = 3, p.yaw = 0x4000, p.vx = -1, p.state = 0x0102, p.anim = 9, p.look = 5;
  const std::string pres = presence_msg(0x0201, p);
  assert(pres.size() == 43 && pres[0] == char(kPresence) && pres.substr(1, 2) == bytes({1, 2}));
  assert(pres[40] == 0 && pres[41] == 0 && pres[42] == 0); // No lean, no roll, no older record.
  assert(pres.substr(3, 4) == bytes({0xfe, 0x40, 0xc2, 0x77}) && pres.substr(7, 4) == bytes({0x9c, 0xff, 0xff, 0xff}));
  assert(pres.substr(19, 2) == bytes({0, 0x40}) && pres.substr(21, 2) == bytes({0xff, 0xff}));
  assert(pres.substr(27, 2) == bytes({2, 0}) && pres[29] == 9); // Bits 8 to 15 never go out: the relay would drop it.
  assert(ack_msg(0x1234) == bytes({0x21, 0x34, 0x12}) && bye_msg(Bye::leave) == bytes({0x23, 0}));
  // profile (0x43), inside a rel: look u32, the outfit record, name_len, name (30 + name_len bytes, the name cut at 48
  // as in hello).
  assert(profile_msg(0x01020304, kNoOutfit, "") == bytes({0x43, 4, 3, 2, 1}) + text(kNoOutfit) + bytes({0}));
  assert(profile_msg(13, kNoOutfit, "EVE") == bytes({0x43, 13, 0, 0, 0}) + text(kNoOutfit) + bytes({3, 'E', 'V', 'E'}));
  assert(profile_msg(0, kNoOutfit, std::string(60, 'a')).size() == 30 + 48);
  // travel encodes 14 bytes after its kind (revision 5, C3): what, has_target, then x, y and z as i32 cm. A put to
  // -63228 151213 -15800 is the payload of docs/relay.md's sealed travel vector (tests/wine/realm.cpp).
  {
    const std::string t = travel_msg(4, true, -63228, 151213, -15800);
    assert(t.size() == 15 && t[0] == char(kTravel) && kTravel == 0x46);
    assert(hex(reinterpret_cast<const uint8_t *>(t.data()), t.size()) == "46040104" "09ffffad4e020048c2ffff");
    assert(rel_msg(0, t) == unhex("2200004604010409ffffad4e020048c2ffff"));
    // No target: the three axes go out as 0, whatever was passed. A target beyond the relay's +-1048576 cm on any
    // axis goes out with no target: the relay's strict read would drop the whole datagram.
    assert(travel_msg(3, false, 5, 6, 7) == bytes({0x46, 3, 0}) + std::string(12, '\0'));
    assert(travel_msg(1, true, 1048577, 0, 0) == bytes({0x46, 1, 0}) + std::string(12, '\0'));
    assert(travel_msg(1, true, 0, 0, -1048577) == bytes({0x46, 1, 0}) + std::string(12, '\0'));
    assert(travel_msg(1, true, -1048576, 1048576, 0) == bytes({0x46, 1, 1, 0, 0, 0xf0, 0xff, 0, 0, 0x10, 0, 0, 0, 0, 0}));
  }

  // chat (0x41) as SBO-Server's put_msg(GameChat) writes and read_inner decodes it: kind, scope u8, then the text as u8
  // len and bytes (relay.md: 3 + len bytes); inside rel n as rel's kind, n u16 LE, then the message. At most 200 bytes,
  // never cut inside a character.
  {
    assert(kChatOut == 0x41 && kChatIn == 0x55);
    assert(chat_msg(0, "hi") == bytes({0x41, 0, 2, 'h', 'i'}));
    assert(chat_msg(1, "\xc3\xa9" "a") == bytes({0x41, 1, 3, 0xc3, 0xa9, 'a'}));
    assert(rel_msg(0x0102, chat_msg(1, "ok")) == bytes({0x22, 0x02, 0x01, 0x41, 1, 2, 'o', 'k'}));
    assert(chat_msg(0, std::string(250, 'a')) == bytes({0x41, 0, 200}) + std::string(200, 'a'));
    const std::string e = chat_msg(0, std::string(199, 'a') + "\xc3\xa9"); // An e acute on bytes 200 and 201.
    assert(e.size() == 3 + 199 && uint8_t(e[2]) == 199);
    // Wire 9's global scope, SBO-Server relay-global-chat world/tests/wire_test.cpp wire9(): rel 0x0102, global "hi"
    // both ways. The relay's chat from 76561198000000001 named Lily is also docs/relay.md's test vector (21 bytes).
    assert(rel_msg(0x0102, chat_msg(2, "hi")) == bytes({0x22, 0x02, 0x01, 0x41, 0x02, 0x02, 'h', 'i'}));
    std::vector<In> in;
    assert(read_text(unhex("2202015502014c5e0201001001044c696c79026869"), in));
    assert(in.size() == 1 && in[0].kind == kChatIn && in[0].reliable && in[0].rel == 0x0102 && in[0].scope == 2 &&
           in[0].id == 76561198000000001ull && in[0].name == "Lily" && in[0].text == "hi");
    // relay chat (0x55), 12 + name_len + len bytes: every scope carries the name, an empty one is name_len 0.
    in.clear();
    assert(read_text(rel(0, unhex("5500" "0700000000000000" "00" "0161")), in));
    assert(in.size() == 1 && in[0].scope == 0 && in[0].id == 7 && in[0].name.empty() && in[0].text == "a");
    for (uint8_t scope = 0; scope <= 2; ++scope) {
      std::string m = bytes({kChatIn, scope}) + std::string(8, '\0') + char(48) + std::string(48, 'n');
      m += char(200), m += std::string(200, 't');
      in.clear();
      assert(read_text(rel(1, m), in) && in.size() == 1 && in[0].scope == scope && in[0].name == std::string(48, 'n') &&
             in[0].text == std::string(200, 't'));
    }
    // Refused whole: a name of 49 bytes, a name_len past the bytes, a name with no line after it, a line of 0 bytes,
    // and a revision 8 chat (no name_len: its len reads as name_len, then no line follows).
    const std::string name49 = bytes({kChatIn, 2}) + std::string(8, '\0') + char(49) + std::string(49, 'a') + "\x01" "a";
    for (const std::string &bad : {rel(0, name49), unhex("220000" "55" "02" "0700000000000000" "05" "4c696c79"),
                                   unhex("220000" "55" "02" "0700000000000000" "04" "4c696c79"),
                                   unhex("220000" "55" "02" "0700000000000000" "04" "4c696c79" "00"),
                                   unhex("220201" "55" "02" "014c5e0201001001" "02" "6869")}) {
      in.clear();
      assert(!read_text(bad, in) && in.empty());
    }
  }

  // Wire 9's slowmode, docs/relay.md "Test vectors" (relay-global-chat 8a95213): a welcome with region 7, channel 1,
  // server_ms 1795564800000 and a slowmode of 5 s (19 bytes); rel 0x0102 with notice slowed 3 s for the line our rel
  // 0x0213 held (chat_rel, 9 bytes); rel 0x0103 with notice slowmode 10 s (7 bytes). The welcome's slowmode_s reads
  // into arg, 0 to 3600. slowed's wait is 2 to 3600, slowmode's 0 to 3600.
  {
    std::vector<In> in;
    assert(read_text(unhex("11090007000000010000880010a20100000500"), in) && in.size() == 1);
    assert(in[0].kind == kWelcome && in[0].wire == 9 && in[0].region == 7 && in[0].channel == 1 &&
           in[0].server_ms == 1795564800000ull && in[0].arg == 5);
    assert(read_text(unhex("220201560a00030000001302") + unhex("220301560b000a000000"), in) && in.size() == 2);
    assert(in[0].kind == kNotice && in[0].reliable && in[0].rel == 0x0102 && in[0].code == kSlowed && in[0].arg == 3 &&
           in[0].chat_rel == 0x0213);
    assert(in[1].kind == kNotice && in[1].rel == 0x0103 && in[1].code == kSlowmode && in[1].arg == 10 &&
           in[1].chat_rel == 0);
    assert(std::strcmp(notice_word(10), "slowed") == 0 && std::strcmp(notice_word(11), "slowmode") == 0 &&
           std::strcmp(notice_word(12), "?") == 0);
    // SBO-Server's wire9(): each chat_rel from 0 to 65535 reads back; chat_rel ends the notice, an ack follows.
    for (const char *good : {"11090007000000010000880010a20100000000", "11090007000000010000880010a2010000100e",
                             "220201560a00020000000000", "220201560a00100e0000ffff", "220201560b0000000000",
                             "220201560b00100e0000", "220000560a00020000000001", "220000560a0002000000ffff"})
      assert(read_text(unhex(good), in));
    assert(read_text(unhex("220201560a00030000001302" "210100"), in) && in.size() == 2 && in[0].chat_rel == 0x0213 &&
           in[1].kind == kAck && in[1].rel == 1);
    // A revision 8 welcome (17 bytes), slowmode_s 3601, slowed 0, 1 or 3601 s, slowmode 3601 s, code 12; a slowed
    // with no chat_rel or half of it; 2 bytes after another code start a message that does not read.
    for (const char *bad : {"11090007000000010000880010a2010000", "11090007000000010000880010a2010000110e",
                            "220201560a00000000000000", "220201560a00010000000000", "220201560a00110e00000000",
                            "220201560b00110e0000", "220201560c0000000000", "220201560a0003000000",
                            "220201560a000300000013", "220301560b000a0000001302"}) {
      std::vector<In> keep;
      assert(!read_text(unhex(bad), keep) && keep.empty());
    }
  }

  // Everything the relay sends, in one plaintext: welcome, pong, mid (1 entry), far (0), ack, bye, then each inner kind.
  std::string all;
  all += char(kWelcome), le(all, 1, 2), le(all, 0x77c240fe, 4), le(all, 3, 2), le(all, 1795564800000ull, 8);
  le(all, 3600, 2);
  all += char(kPong), le(all, 1000, 4), le(all, 1795564800123ull, 8);
  all += char(kMid), le(all, 9, 2), all += char(1), all += std::string(34, '\0');
  all += char(kFar), le(all, 9, 2), all += char(0);
  all += char(kAck), le(all, 4, 2);
  {
    std::string add(1, char(kRosterAdd));
    add += char(5), le(add, 76561198100000001ull, 8), le(add, 7, 4), add += char(1), add += unhex(kOutfitHex);
    add += char(3), add += "Bot";
    all += rel(0, add);
  }
  all += rel(1, bytes({kRosterRemove, 5}));
  all += rel(2, bytes({kNear, 0}));
  {
    std::string ch(1, char(kChannel));
    le(ch, 0x77c240fe, 4), le(ch, 2, 2);
    all += rel(3, ch);
    std::string chat(1, char(kChatIn));
    chat += char(1), le(chat, 76561198100000002ull, 8), chat += char(2), chat += "Bo", chat += char(2), chat += "hi";
    all += rel(4, chat);
    std::string note(1, char(kNotice));
    le(note, 8, 2), le(note, 0, 4);
    all += rel(5, note);
    std::string pull(1, char(kPullAsk));
    le(pull, 76561198100000003ull, 8);
    all += rel(6, pull);
    all += rel(7, bytes({kWorld, 4}) + "wx a");
    // announce (0x59, wire 7): id 1, warn, 1795564800000 to 1795565400000, "Hi" (the shared test vector).
    all += rel(8, unhex("59010000000100880010a2010000c0af0910a2010000024869"));
  }
  all += bytes({kBye, 1});
  std::vector<In> in;
  assert(read_text(all, in) && in.size() == 15);
  assert(in[0].kind == kWelcome && in[0].wire == 1 && in[0].region == 0x77c240fe && in[0].channel == 3 &&
         in[0].server_ms == 1795564800000ull && in[0].arg == 3600);
  assert(in[1].kind == kPong && in[1].echo == 1000 && in[1].server_ms == 1795564800123ull);
  assert(in[2].kind == kMid && in[2].count == 1 && in[2].rel == 9 && in[3].kind == kFar && in[3].count == 0);
  assert(in[4].kind == kAck && in[4].rel == 4 && !in[4].reliable);
  assert(in[5].kind == kRosterAdd && in[5].reliable && in[5].rel == 0 && in[5].slot == 5 &&
         in[5].id == 76561198100000001ull && in[5].look == 7 && in[5].flags == 1 && in[5].text == "Bot" &&
         in[5].outfit == outfit_of(kOutfitHex) && in[5].bad == 0);
  assert(in[2].entries.size() == 1 && in[2].entries[0].slot == 0 && in[3].entries.empty());
  assert(in[6].kind == kRosterRemove && in[6].slot == 5 && in[6].rel == 1 && in[7].kind == kNear);
  assert(in[8].kind == kChannel && in[8].channel == 2 && in[9].kind == kChatIn && in[9].scope == 1 && in[9].text == "hi" &&
         in[9].name == "Bo" && in[9].id == 76561198100000002ull);
  assert(in[10].kind == kNotice && in[10].code == 8 && std::strcmp(notice_word(8), "expired") == 0);
  assert(in[11].kind == kPullAsk && in[11].id == 76561198100000003ull);
  assert(in[12].kind == kWorld && in[12].reliable && in[12].rel == 7 && in[12].text == "wx a");
  assert(in[13].kind == kAnnounce && kAnnounce == 0x59 && in[13].reliable && in[13].rel == 8 && in[13].id == 1 &&
         in[13].level == 1 && in[13].from_ms == 1795564800000ull && in[13].to_ms == 1795565400000ull &&
         in[13].text == "Hi");
  assert(in[14].kind == kBye && in[14].bye == Bye::server_stop && std::strcmp(word(in[14].bye), "server_stop") == 0);
  // The second shared vector: id 0x01020304, urgent, from = to = 1795564800000, "Redémarrage" (12 bytes, é kept).
  {
    std::vector<In> a;
    assert(read_text(rel(0, unhex("59040302010200880010a201000000880010a20100000c526564c3a96d617272616765")), a));
    assert(a.size() == 1 && a[0].kind == kAnnounce && a[0].id == 0x01020304 && a[0].level == 2 &&
           a[0].from_ms == 1795564800000ull && a[0].to_ms == 1795564800000ull && a[0].text == "Red\xc3\xa9marrage" &&
           a[0].text.size() == 12);
  }
  // Revision 3: close reason 8, kicked by staff. Revision 8: its bye carries the sanction card. relay.md's four bye
  // vectors (a ban, a kick, a ban of the license owner, a kick whose reason the server's cleaning left empty) read field
  // by field, then encoded again byte for byte.
  {
    const struct {
      const char *hex;
      uint8_t kind;
      bool appeal;
      int64_t until;
      uint64_t case_id;
      const char *rule, *reason;
    } kVectors[] = {
        {"23080101007acbe19a0100000c0000000000000003342e32195370656564206861636b20696e206120507650206d61746368",
         kCardBan, true, 1764724800000, 12, "4.2", "Speed hack in a PvP match"},
        {"230800000000000000000000000000000000000000145370616d6d696e6720746865206368616e6e656c", kCardKick, false, 0,
         0, "", "Spamming the channel"},
        {"23080200ffffffffffffffff00000000000000000041546865206f776e6572206f662074686520537465616d206c6963656e7365"
         "20796f7520706c6179206f6e2069732062616e6e65642066726f6d204f6e6c696e652e",
         kCardBanOwner, false, -1, 0, "", "The owner of the Steam license you play on is banned from Online."},
        {"23080000000000000000000000000000000000000000", kCardKick, false, 0, 0, "", ""},
    };
    const size_t kSizes[] = {50, 42, 87, 22};
    for (size_t i = 0; i < 4; ++i) {
      const auto &v = kVectors[i];
      const std::string b = unhex(v.hex);
      std::vector<In> k;
      assert(b.size() == kSizes[i] && read_text(b, k) && k.size() == 1 && k[0].bye == Bye::kicked);
      const Card &c = k[0].card;
      assert(c.kind == v.kind && c.appeal == v.appeal && c.until == v.until && c.case_id == v.case_id &&
             c.rule == v.rule && c.reason == v.reason && std::strcmp(word(Bye::kicked), "kicked") == 0);
      std::string again = bytes({kBye, 8, c.kind, c.appeal});
      le(again, uint64_t(c.until), 8), le(again, c.case_id, 8);
      again += char(c.rule.size()), again += c.rule, again += char(c.reason.size()), again += c.reason;
      assert(again == b);
      // A message after the card is read as the next one, as after every bye.
      assert(read_text(b + bytes({kAck, 1, 0}), k) && k.size() == 2 && k[1].kind == kAck && k[1].rel == 1);
    }
  }
  // Each rule of the card drops the whole datagram: a 2-byte bye kicked (revision 7's), a short read, each range, the
  // rule's characters, a reason chat_clean() would change and each rule between the fields.
  {
    const auto card = [](int kind, int appeal, int64_t until, uint64_t case_id, const std::string &rule,
                         const std::string &reason) {
      std::string m = bytes({kBye, 8, kind, appeal});
      le(m, uint64_t(until), 8), le(m, case_id, 8);
      m += char(rule.size()), m += rule, m += char(reason.size()), m += reason;
      return m;
    };
    std::vector<In> ok;
    assert(read_text(card(1, 0, -1, 0, "4.2(a)-B", "x"), ok) && read_text(card(1, 1, 1, 9007199254740991, "", "x"), ok));
    assert(read_text(card(2, 0, 9999999999000, 0, "", std::string(200, 'a')), ok));
    assert(read_text(card(1, 0, -1, 0, "4.2", ""), ok) && ok[0].card.reason.empty()); // len 0: no reason left.
    const std::string good = card(0, 0, 0, 0, "", "Spam");
    for (const std::string &bad : {
             bytes({kBye, 8}),                                       // Revision 7's bye kicked.
             good.substr(0, good.size() - 1),                        // A short read.
             card(3, 0, -1, 0, "", "Spam"),                          // card_kind 3: a mute's card, never a bye's.
             card(4, 0, -1, 0, "", "Spam"),                          // card_kind over 3.
             card(0, 2, 0, 0, "", "Spam"),                           // appeal over 1.
             card(1, 0, -2, 0, "", "Spam"),                          // until below -1.
             card(1, 0, 9999999999001, 0, "", "Spam"),               // until over its bound.
             card(1, 0, -1, 9007199254740992, "", "Spam"),           // case over 2^53 - 1.
             card(1, 0, -1, 0, std::string(17, '1'), "Spam"),        // rule_len over 16.
             card(1, 0, -1, 0, "4!2", "Spam"),                       // A rule byte outside the set.
             card(0, 0, 0, 0, "", std::string(201, 'a')),            // len over 200.
             card(0, 0, 0, 0, "", "Spam "),                          // A space chat_clean() trims.
             card(0, 0, 0, 0, "", "Sp\x01" "am"),                    // A control byte.
             card(0, 0, 0, 0, "", "Sp\xe2\x80\x8b" "am"),            // U+200B.
             card(0, 0, 0, 0, "", "Sp\xc0\xaf" "am"),                // An overlong form.
             card(0, 0, 5, 0, "", "Spam"),                           // A kick with an end.
             card(0, 1, 0, 0, "", "Spam"),                           // A kick with an appeal.
             card(1, 0, 0, 0, "", "Spam"),                           // A ban with until 0.
             card(1, 1, -1, 0, "", "Spam"),                          // An appeal with no end.
             card(2, 1, 5, 0, "", "Spam"),                           // An appeal on ban_owner.
             card(2, 0, -1, 0, "4.2", "Spam"),                       // ban_owner with a rule.
             card(2, 0, -1, 3, "", "Spam"),                          // ban_owner with a case.
         }) {
      std::vector<In> keep(1);
      assert(!read_text(bad, keep) && keep.size() == 1);
    }
    // A reason one byte past the datagram, that byte a clean 'm': refused by the length check alone.
    std::vector<In> keep(1);
    assert(!read(reinterpret_cast<const uint8_t *>(good.data()), good.size() - 1, keep) && keep.size() == 1);
  }
  // Revision 8: her chat mute. relay.md's vectors: a rel 5 that holds a mute (until 1795651200000, case 31, rule 2.1,
  // "Spamming the channel"), then a rel 6 that holds a mute_end; both read, the mute's card field by field.
  {
    std::vector<In> k;
    const std::string mute = unhex("2205005a030000e42615a20100001f0000000000000003322e31145370616d6d696e6720746865206368"
                                   "616e6e656c");
    assert(mute.size() == 47 && read_text(mute, k) && k.size() == 1 && k[0].kind == kMute && kMute == 0x5a &&
           k[0].reliable && k[0].rel == 5);
    const Card &c = k[0].card;
    assert(c.kind == kCardMute && !c.appeal && c.until == 1795651200000 && c.case_id == 31 && c.rule == "2.1" &&
           c.reason == "Spamming the channel" && std::strcmp(card_word(c.kind), "mute") == 0);
    const std::string end = unhex("2206005b");
    assert(read_text(end, k) && k.size() == 1 && k[0].kind == kMuteEnd && kMuteEnd == 0x5b && k[0].rel == 6);
    // mute_end has no field: a byte after it is the next message. So is one after a mute's reason.
    assert(read_text(end + bytes({kAck, 1, 0}), k) && k.size() == 2 && k[1].kind == kAck);
    assert(read_text(mute + bytes({kAck, 1, 0}), k) && k.size() == 2 && k[1].kind == kAck);
    // Each rule that drops a mute with its datagram: a short read, a card of another kind, an appeal, until 0 and each
    // rule of the card; both kinds are inner kinds only.
    const auto muted = [](int kind, int appeal, int64_t until, const std::string &reason) {
      std::string m = bytes({kMute, kind, appeal});
      le(m, uint64_t(until), 8), le(m, 0, 8);
      m += char(0), m += char(reason.size()), m += reason;
      return rel(0, m);
    };
    assert(read_text(muted(3, 0, -1, ""), k) && k[0].card.until == -1 && k[0].card.reason.empty());
    for (const std::string &bad : {
             mute.substr(0, mute.size() - 1), // A short read.
             mute.substr(0, 5),               // A card cut before its rule's length.
             muted(1, 0, -1, "Spam"),         // A ban's card in a mute.
             muted(0, 0, 0, "Spam"),          // A kick's card in a mute.
             muted(4, 0, -1, "Spam"),         // card_kind over 3.
             muted(3, 1, 1, "Spam"),          // A mute with an appeal.
             muted(3, 0, 0, "Spam"),          // A mute with until 0.
             muted(3, 0, -2, "Spam"),         // until below -1.
             muted(3, 0, -1, "Spam "),        // A space chat_clean() trims.
             bytes({kMute, 3, 0}) + std::string(18, '\0'), // A mute at the top level.
             bytes({kMuteEnd}),               // A mute_end at the top level.
         }) {
      std::vector<In> keep(1);
      assert(!read_text(bad, keep) && keep.size() == 1);
    }
  }
  // Revision 5: bye 9 reads as removed (the referee's act).
  {
    std::vector<In> k;
    assert(read(reinterpret_cast<const uint8_t *>("\x23\x09"), 2, k) && k.size() == 1 && k[0].bye == Bye::removed &&
           std::strcmp(word(Bye::removed), "removed") == 0);
  }

  // Each rule drops the whole datagram. out keeps what it held.
  for (const std::string &bad : {
           std::string(),                                        // Empty.
           all + "\x13",                                         // A short read at the end.
           all + std::string(1, '\0'),                           // An unknown kind.
           bytes({kPing, 0, 0, 0, 0}),                           // A kind of the game's way.
           bytes({kRosterRemove, 1}),                            // An inner kind at the top level.
           rel(0, bytes({kAck, 0, 0})),                          // A top-level kind inside a rel.
           rel(0, bytes({kChatOut, 0, 1, 'x'})),                 // An inner kind of the game's way.
           bytes({kBye, 10}),                                    // A close reason out of range.
           rel(0, bytes({kNotice, 0, 0, 0, 0, 0, 0})),            // Notice code 0.
           rel(0, bytes({kNotice, 12, 0, 0, 0, 0, 0})),           // Notice code 12.
           rel(0, bytes({kNear, 9}) + std::string(72, '\0')),     // Near over 8.
           bytes({kFar, 0, 0, 120}) + std::string(1200, '\0'),   // Far over 119.
           bytes({kMid, 0, 0, 36}) + std::string(36 * 34, '\0'), // Mid over 35.
           bytes({kMid, 0, 0, 2}) + std::string(34, '\0'),       // Mid shorter than its count.
           bytes({kMid, 0, 0, 1}) + mid_entry(1, 0, 0, 16).substr(0, 33), // An entry shorter than 34 bytes.
           bytes({kMid, 0, 0, 1}) + mid_entry(1, 0, 0, 16, 0, {16, 17}).substr(0, 43), // Shorter than its prev_n.
           bytes({kMid, 0, 0, 1}) + mid_entry(1, 0, 0, 16).substr(0, 33) + '\5' + std::string(25, '\0'), // prev_n 5.
           bytes({kFar, 0, 0, 2}) + std::string(10, '\0'),       // Far shorter than its count.
       }) {
    std::vector<In> keep = in;
    assert(!read_text(bad, keep) && keep.size() == in.size());
  }
  {
    std::string chat0(1, char(kChatIn));
    chat0 += char(0), le(chat0, 1, 8), chat0 += char(0), chat0 += char(0); // A chat of 0 bytes.
    std::string scope3(1, char(kChatIn)); // Wire 9 knows scopes 0 to 2.
    scope3 += char(3), le(scope3, 1, 8), scope3 += char(0), scope3 += char(1), scope3 += "x";
    std::string flag2(1, char(kRosterAdd));
    flag2 += char(0), le(flag2, 1, 8), le(flag2, 0, 4), flag2 += char(2), flag2 += text(kNoOutfit), flag2 += char(0);
    std::string name49(1, char(kRosterAdd));
    name49 += char(0), le(name49, 1, 8), le(name49, 0, 4), name49 += char(0), name49 += text(kNoOutfit);
    name49 += char(49), name49 += std::string(49, 'a');
    std::string short_add(1, char(kRosterAdd)); // A revision 3 roster_add: no outfit record.
    short_add += char(0), le(short_add, 1, 8), le(short_add, 0, 4), short_add += char(0), short_add += char(0);
    // A world line of 0 bytes, of 201, or with a byte outside 0x20 to 0x7e.
    const std::string world0 = bytes({kWorld, 0}), world201 = bytes({kWorld, 201}) + std::string(201, 'a');
    const std::string world_tab = bytes({kWorld, 2}) + "a\t", world_high = bytes({kWorld, 1}) + "\x80";
    for (const std::string &bad : {chat0, scope3, flag2, name49, short_add, world0, world201, world_tab, world_high}) {
      std::vector<In> out;
      assert(!read_text(rel(0, bad), out));
    }
    // An announce with level 3, a text of 0 bytes, of 201 bytes, or shorter than its length. Then a from_ms after its
    // to_ms and a text the cleaning of 'Chat and names' would change: a byte that starts no UTF-8 character, a C0 byte,
    // DEL, a zero-width space, a bidi override, a space at either end (relay.md "announce", Ranges).
    const auto announce = [](uint8_t level, uint8_t len, const std::string &body, uint64_t from = 1795564800000ull) {
      std::string a(1, char(kAnnounce));
      le(a, 1, 4), a += char(level), le(a, from, 8), le(a, 1795565400000ull, 8), a += char(len);
      return a + body;
    };
    for (const std::string &bad : {rel(0, announce(3, 2, "Hi")), rel(0, announce(1, 0, "")),
                                   rel(0, announce(1, 201, std::string(201, 'a'))), rel(0, announce(1, 5, "abcd")),
                                   rel(0, announce(1, 2, "Hi", 1795565400001ull)), rel(0, announce(1, 3, "a\xff" "b")),
                                   rel(0, announce(1, 3, "a\x01" "b")), rel(0, announce(1, 2, "a\x7f")),
                                   rel(0, announce(1, 5, "a\xe2\x80\x8b" "b")),
                                   rel(0, announce(1, 5, "a\xe2\x80\xae" "b")), rel(0, announce(1, 3, " Hi")),
                                   rel(0, announce(1, 3, "Hi ")),
                                   announce(1, 2, "Hi")}) { // The last: an announce at the top level (no rel).
      std::vector<In> keep = in;
      assert(!read_text(bad, keep) && keep.size() == in.size());
    }
    std::vector<In> ok;
    assert(read_text(rel(0, announce(0, 200, std::string(200, 'a'))), ok) && ok[0].text.size() == 200);
  }

  // SBO-Server's revision 6 byte vectors (world/tests/wire_test.cpp vectors()), copied as hex: the revision 4 vectors
  // with lean -3, roll -120 and two older records {0x0123, 0x0045, 0x80} and {0x0fff, 0xffff, 0x00} after the action
  // record. Revision 7 leaves them as they are. The hello carries this build's wire number, 7.
  {
    Presence v;
    v.map = 0x03040506, v.x = 1, v.y = -1, v.z = 2, v.yaw = 0x0708, v.vx = -2, v.vy = 3, v.vz = 4, v.state = 0x00a5;
    v.anim = 0x09, v.look = 0x0a0b0c0d, v.act = {0x11, 0x0fed, 0x1234, 0x56};
    v.lean = -3, v.roll = -120, v.prev_n = 2;
    v.prev[0] = {0x10, 0x0123, 0x0045, 0x80}, v.prev[1] = {0x0f, 0x0fff, 0xffff, 0x00};
    const std::string pv = presence_msg(0x0102, v);
    assert(pv == unhex("02020106050403010000" "00ffffffff020000000807feff03000400a500090d0c0b0a11ed0f341256"
                       "fd8802" "2301450080" "ff0fffff00"));
    assert(pv.size() == 43 + 5 * 2);
    v.prev_n = 4, v.prev[2] = v.prev[3] = {0, 0x0abc, 7, 1};
    assert(presence_msg(0x0102, v).size() == 63 && presence_msg(0x0102, v).substr(53) == unhex("bc0a070001bc0a070001"));
    v.prev_n = 9; // Never more than four go out: the relay would refuse the datagram.
    assert(presence_msg(0x0102, v).size() == 63 && presence_msg(0x0102, v)[42] == 4);
    const Outfit o = outfit_of(kOutfitHex);
    assert(hello_msg(1, 0x0a0b0c0d, o, "Ann") == unhex("010900010d0c0b0a") + unhex(kOutfitHex) + unhex("03416e6e"));
    assert(rel_msg(0x0102, profile_msg(7, o, "")) == unhex("2202014307000000") + unhex(kOutfitHex) + unhex("00"));
    std::vector<In> got;
    assert(read_text(unhex("1301020105010000" "00ffffffff020000000807feff03000400a500090c11ed0f341256"
                           "fd8802" "2301450080" "ff0fffff00"),
                     got));
    const Entry &m = got[0].entries.at(0);
    assert(got[0].kind == kMid && got[0].rel == 0x0201 && got[0].count == 1 && m.slot == 5 && m.x == 1 && m.y == -1 &&
           m.z == 2 && m.yaw == 0x0708 && m.vx == -2 && m.vy == 3 && m.vz == 4 && m.state == 0xa5 && m.anim == 9 &&
           m.age == 0x0c && m.act.aseq == 0x11 && m.act.action == 0x0fed && m.act.ago_ms == 0x1234 &&
           m.act.arg == 0x56);
    // The older records' aseqs are implied: act.aseq - 1 - i.
    assert(m.lean == -3 && m.roll == -120 && m.prev_n == 2 && m.prev[0].aseq == 0x10 && m.prev[0].action == 0x0123 &&
           m.prev[0].ago_ms == 0x0045 && m.prev[0].arg == 0x80);
    assert(m.prev[1].aseq == 0x0f && m.prev[1].action == 0x0fff && m.prev[1].ago_ms == 0xffff && m.prev[1].arg == 0);
    assert(read_text(unhex("1400000109ffff0200fdff04a507"), got)); // far: 50 cm steps, yaw byte, state, anim.
    const Entry &f = got[0].entries.at(0);
    assert(got[0].kind == kFar && f.slot == 9 && f.x == -50 && f.y == 100 && f.z == -150 && f.yaw == 0x0400 &&
           f.state == 0xa5 && f.anim == 7 && f.act.action == 0 && f.age == 0 && f.lean == 0 && f.roll == 0 &&
           f.prev_n == 0);
    assert(read_text(unhex("220201510388776655443322110700000001") + unhex(kOutfitHex) + unhex("0142"), got));
    assert(got[0].kind == kRosterAdd && got[0].slot == 3 && got[0].id == 0x1122334455667788ull && got[0].look == 7 &&
           got[0].flags == 1 && got[0].outfit == o && got[0].text == "B");
  }
  // The viewer's range rules (DESIGN 3: a viewer never trusts the relay): an entry with action bits 12 to 15, anim bits
  // 6 and 7 or state bits 8 to 15 set is left out and counted; the batch and the other entries stay.
  {
    std::string b = bytes({kMid, 3, 0, 6});
    b += mid_entry(1, 0, 0, 0x0fff) + mid_entry(2, 0, 0, 0x1000) + mid_entry(3, 0, 0, 0xf000);
    b += mid_entry(4, 0, 0x40, 16) + mid_entry(5, 0x100, 0, 16) + mid_entry(6, 0xff, 0x3f, 0);
    std::vector<In> got;
    assert(read_text(b, got) && got[0].count == 6 && got[0].bad == 4 && got[0].entries.size() == 2);
    assert(got[0].entries[0].slot == 1 && got[0].entries[0].act.action == 0x0fff && got[0].entries[1].slot == 6);
    const std::string far = bytes({kFar, 3, 0, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0x80, 2, 0, 0, 0, 0, 0, 0, 0, 0, 5});
    assert(read_text(far, got) && got[0].bad == 1 && got[0].entries.size() == 1 && got[0].entries[0].slot == 2);
    // An older record with action bits 12 to 15 leaves its entry out too; the next entry still parses at its offset.
    b = bytes({kMid, 3, 0, 2}) + mid_entry(1, 0, 0, 16, 0, {17, 0x1000}) + mid_entry(2, 0, 0, 18);
    assert(read_text(b, got) && got[0].count == 2 && got[0].bad == 1 && got[0].entries.size() == 1 &&
           got[0].entries[0].slot == 2 && got[0].entries[0].act.action == 18);
  }
  // Revision 6: mid entries of 34 bytes and 5 per older record, read in sequence. Entry 1 with none, entry 2 with four,
  // each older record's aseq implied (act.aseq 7 - 1 - i, with the wrap), then entry 3 after them. Every roll byte
  // reads back as sent.
  {
    std::string e2 = mid_entry(2, 0, 0, 20, -127, {19, 18, 17, 16}, -128);
    e2[25] = char(1); // aseq 1: the older ones are 0, 255, 254 and 253.
    const std::string b =
        bytes({kMid, 3, 0, 3}) + mid_entry(1, 0, 0, 16, 25, {}, 120) + e2 + mid_entry(3, 0, 0, 30, -128, {}, 127);
    assert(b.size() == 4 + 34 + 54 + 34);
    std::vector<In> got;
    assert(read_text(b, got) && got[0].bad == 0 && got[0].entries.size() == 3);
    const Entry &a = got[0].entries[0], &c = got[0].entries[1], &d = got[0].entries[2];
    assert(a.slot == 1 && a.lean == 25 && a.roll == 120 && a.prev_n == 0 && a.act.action == 16);
    assert(c.slot == 2 && c.lean == -127 && c.roll == -128 && c.prev_n == 4 && c.act.aseq == 1 && c.act.action == 20);
    assert(c.prev[0].aseq == 0 && c.prev[0].action == 19 && c.prev[0].ago_ms == 60 && c.prev[0].arg == 0x10);
    assert(c.prev[1].aseq == 255 && c.prev[1].action == 18 && c.prev[1].ago_ms == 70);
    assert(c.prev[2].aseq == 254 && c.prev[2].action == 17 && c.prev[3].aseq == 253 && c.prev[3].action == 16 &&
           c.prev[3].ago_ms == 90);
    assert(d.slot == 3 && d.lean == -128 && d.roll == 127 && d.prev_n == 0 && d.act.action == 30 && d.x == 100);
  }
  // The outfit record: ver 1, ponytail length 0 to 2, flags bits 2 to 7 and pad zero. A roster_add with another one
  // is kept with kNoOutfit (counted): its name and look still count. Colours and item ids are not checked.
  {
    const Outfit good = outfit_of(kOutfitHex);
    assert(outfit_ok(good) && outfit_ok(kNoOutfit) && kNoOutfit[0] == 1);
    for (const auto &[at, value] : std::vector<std::pair<size_t, uint8_t>>{
             {0, 0}, {0, 2}, {0, 0xff}, {1, 3}, {1, 0x04}, {1, 0x80}, {1, 0xff}, {2, 1}, {3, 0x80}}) {
      Outfit o = good;
      o[at] = value;
      assert(!outfit_ok(o));
      std::string add(1, char(kRosterAdd));
      add += char(2), le(add, 9, 8), le(add, 4, 4), add += char(0), add += text(o), add += char(1), add += "x";
      std::vector<In> got;
      assert(read_text(rel(0, add), got) && got[0].outfit == kNoOutfit && got[0].bad == 1 && got[0].look == 4 &&
             got[0].text == "x");
    }
    Outfit any = good;
    for (size_t i = 4; i < any.size(); ++i)
      any[i] = 0xff;
    assert(outfit_ok(any));
  }
  // The batch caps: 35 mid entries of 34 bytes and 119 far entries fit one plaintext of 1200 bytes; one more does not.
  assert(kMidEntry == 34 && kMaxMid == 35 && kMaxFar == 119);
  assert(4 + kMidEntry * kMaxMid <= kMaxPlain && 4 + kMidEntry * (kMaxMid + 1) > kMaxPlain);
  assert(4 + 10 * kMaxFar <= kMaxPlain && 4 + 10 * (kMaxFar + 1) > kMaxPlain);
  {
    std::vector<In> got;
    assert(read_text(bytes({kMid, 0, 0, 35}) + std::string(35 * 34, '\0'), got) && got[0].entries.size() == 35);
    assert(read_text(bytes({kFar, 0, 0, 119}) + std::string(119 * 10, '\0'), got) && got[0].entries.size() == 119);
  }

  // The replay window: seq 0 never, each seq once, 63 back still taken, 64 back never.
  Replay r;
  assert(!r.accept(0) && r.accept(1) && !r.accept(1) && r.accept(3) && r.accept(2) && !r.accept(2));
  assert(r.accept(100) && r.accept(37) && !r.accept(36) && !r.accept(37) && r.accept(99));
  assert(r.accept(1000) && !r.accept(100) && r.accept(4294967298ull) && !r.accept(4294967298ull));

  // u16 numbers wrap: 0 is newer than 65535, 32768 ahead is not.
  assert(newer(0, 65535) && newer(5, 4) && !newer(4, 4) && !newer(4, 5) && !newer(32772, 4) && newer(32771, 4));

  std::puts("mmo_wire_test ok");
}
