// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The clips EVE plays now (fight/gunmode/clip.h), checked on the build machine over a fake memory: the playing slots'
// names, the text with none, and the stream Lua reads one character a call.
#include "fight/gunmode/clip.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <string>

using namespace sbo::gun_clip;

namespace {
// Bytes by address; a read of any byte not written fails.
struct Memory {
  std::map<uint64_t, uint8_t> bytes;
  template <class T> void put(uint64_t a, T v) {
    uint8_t raw[sizeof v];
    std::memcpy(raw, &v, sizeof v);
    for (size_t k = 0; k < sizeof v; ++k)
      bytes[a + k] = raw[k];
  }
  bool operator()(uint64_t a, void *out, size_t n) const {
    auto *o = static_cast<uint8_t *>(out);
    for (size_t k = 0; k < n; ++k) {
      auto it = bytes.find(a + k);
      if (it == bytes.end())
        return false;
      o[k] = it->second;
    }
    return true;
  }
};
constexpr uint64_t kEve = 0x50000, kSlotsAt = 0x60000, kPool = 0x70000, kBlock = 0x80000;
void name(Memory &m, uint32_t off, const char *s) {
  const uint16_t n = uint16_t(std::strlen(s));
  m.put<uint16_t>(kBlock + 2ull * off, uint16_t(n << 6));
  for (uint16_t k = 0; k < n; ++k)
    m.put<uint8_t>(kBlock + 2ull * off + 2 + k, uint8_t(s[k]));
}
void slot(Memory &m, int k, bool playing, uint32_t index, uint32_t number = 0) {
  m.put<uint8_t>(kSlotsAt + 0x70ull * k + 0x18, playing);
  m.put<uint32_t>(kSlotsAt + 0x70ull * k + 0x3c, index);
  m.put<uint32_t>(kSlotsAt + 0x70ull * k + 0x40, number);
}
Memory eve(int32_t slots) {
  Memory m;
  m.put<uint64_t>(kEve + 0x21b8, kSlotsAt);
  m.put<int32_t>(kEve + 0x21c0, slots);
  m.put<uint32_t>(kPool + 8, 0);
  m.put<uint64_t>(kPool + 0x10, kBlock);
  name(m, 0, "None");
  name(m, 100, "P_Eve_Sword_Normal_LinkAttack1_Brute");
  name(m, 200, "Proto_Guard_End");
  return m;
}
std::string read(const Memory &m, uint64_t ch = kEve, size_t cap = 512) {
  char out[512];
  const size_t n = text(m, ch, kPool, out, cap);
  assert(n == std::strlen(out));
  return out;
}
// A text as Lua collects it ("=" for the same as before).
std::string ask(Stream &s, uint64_t now, const std::string &is) {
  const auto fill = [&](char *out, size_t cap) {
    assert(is.size() < cap);
    std::memcpy(out, is.c_str(), is.size() + 1);
    return is.size();
  };
  int n = s.next(now, fill);
  if (n == 1)
    return "=";
  std::string got;
  for (; n > 1; n = s.next(now, fill))
    got += char(n - 1);
  return got;
}
} // namespace

int main() {
  // The playing slots' names, a number as SB writes it; a slot that ended keeps its name and is left out.
  Memory m = eve(3);
  slot(m, 0, true, 100), slot(m, 1, false, 200), slot(m, 2, true, 200, 3);
  assert(read(m) == "P_Eve_Sword_Normal_LinkAttack1_Brute Proto_Guard_End_2");
  slot(m, 0, false, 100), slot(m, 2, false, 200);
  assert(read(m) == "-");
  // No EVE, no slots, an array that does not read, a name that does not read: none.
  assert(read(m, 0) == "-");
  assert(read(eve(0)) == "-");
  assert(read(eve(2)) == "-");
  m.put<int32_t>(kEve + 0x21c0, -1);
  assert(read(m) == "-");
  m = eve(2);
  slot(m, 0, true, 0x7fff0000), slot(m, 1, true, 200);
  assert(read(m) == "Proto_Guard_End");
  // A name that does not fit is left out whole.
  m = eve(2);
  slot(m, 0, true, 200), slot(m, 1, true, 100);
  assert(read(m, kEve, 20) == "Proto_Guard_End");
  // At most kMaxSlots slots.
  m = eve(1000);
  for (int k = 0; k < 20; ++k)
    slot(m, k, k >= kMaxSlots, 200);
  assert(read(m) == "-");

  // The stream: a text once, then 1 a call until it changes. Whole again after a gap.
  Stream s;
  assert(ask(s, 1000, "-") == "-");
  assert(ask(s, 1016, "-") == "=");
  assert(ask(s, 1032, "A_Clip") == "A_Clip");
  assert(ask(s, 1048, "A_Clip") == "=");
  assert(ask(s, 1064, "-") == "-");
  assert(ask(s, 1064 + Stream::kGapMs, "-") == "=");
  assert(ask(s, 1065 + 2 * Stream::kGapMs, "-") == "-");
  // A caller that stopped inside a text gets the next one from its start.
  const auto fill = [](char *out, size_t) { std::memcpy(out, "Half", 5); return size_t(4); };
  assert(s.next(5000, fill) == 1 + 'H');
  assert(ask(s, 6000, "Whole") == "Whole");
  std::puts("clip_test ok");
}
