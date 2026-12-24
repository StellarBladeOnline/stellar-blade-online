// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The guard on SB's ending data (story/replay/ending_guard.h): when it holds, over every state of the save name and
// over game/slot.h's own switch to the Online save, the length of each detour's cut and what a held ending does.
#include "story/replay/ending_guard.h"

#include <cassert>
#include <cstdio>
#include <map>

using namespace sbo::ending_guard;
using sbo::slot::Saves;

namespace {
template <uint64_t Point, uint64_t Resume, size_t N> constexpr bool cut(const uint8_t (&)[N]) {
  return N >= 12 && Resume == Point + N; // 12: the jump's bytes.
}
static_assert(cut<kEndingWrite, kEndingWriteResume>(kEndingWritePrologue));
static_assert(cut<kUnlockScan, kUnlockScanResume>(kUnlockScanPrologue));
static_assert(cut<kPlusNotice, kPlusNoticeResume>(kPlusNoticePrologue));
static_assert(cut<kArtBook, kArtBookResume>(kArtBookPrologue));
static_assert(kHoldMs == 75'000);

// SB's constant table with one element, the save name (game/slot.h's find()).
struct Table {
  static constexpr uint64_t kBase = 0x7ff600000000, kAt = 0x1f2a5000000, kElement = 0x1f2a5100000,
                            kChars = 0x1f2a5300010;
  std::map<uint64_t, uint8_t> bytes;
  bool readable = true; // The characters.
  void put(uint64_t at, const void *p, size_t n) {
    for (size_t i = 0; i < n; ++i)
      bytes[at + i] = static_cast<const uint8_t *>(p)[i];
  }
  template <class T> void put(uint64_t at, T value) { put(at, &value, sizeof value); }
  explicit Table(const char16_t (&name)[17]) {
    put(kBase + (sbo::slot::kNames - sbo::game::kImageBase), kAt);
    for (uint64_t at = 0xf8; at < 0x148; at += 4)
      put(kAt + at, uint32_t(0));
    put(kAt + 0xf8, kElement);
    put(kAt + 0x100, int32_t(1));
    put(kAt + 0x130, uint32_t(0)); // The one bucket, inline.
    put(kAt + 0x140, int32_t(1));
    for (uint64_t at = 0; at < 0x20; at += 4)
      put(kElement + at, uint32_t(0));
    put(kElement, sbo::slot::kNameKey);
    put(kElement + 8, kChars);
    put(kElement + 0x10, int32_t(17));
    put(kElement + 0x18, uint32_t(0xffffffff));
    put(kChars, name, sizeof name);
  }
  bool read(uint64_t at, void *out, size_t n) {
    if (at == kChars && !readable)
      return false;
    for (size_t i = 0; i < n; ++i) {
      const auto b = bytes.find(at + i);
      if (b == bytes.end())
        return false;
      static_cast<uint8_t *>(out)[i] = b->second;
    }
    return true;
  }
};
// The flag after the switch to the Online save, as glue/steam.cpp's swap_online hands it over. stores: the write
// lands; reads: the name reads back.
bool switched(const char16_t (&name)[17], bool stores, bool reads) {
  Table t(name);
  sbo::slot::Names names;
  const std::string why = names.swap_online(
      Table::kBase, [&](uint64_t at, void *out, size_t n) { return t.read(at, out, n); },
      [&](uint64_t at, uint64_t, uint64_t to) {
        if (stores)
          t.put(at, to);
        t.readable = reads;
        return stores;
      });
  assert(why.empty() == (stores && reads));
  return holds(false, names.saves(), wrote(why));
}
} // namespace

int main() {
  // Every state of the name: hers and the coop name end the hold, a failed read keeps it as it was.
  for (const bool was : {false, true}) {
    assert(holds(was, Saves::online));
    assert(!holds(was, Saves::main) && !holds(was, Saves::coop));
    assert(holds(was, Saves::off) == was && holds(was, Saves::unread) == was);
  }

  // The switch: held once the name is written, read back or not. A write that failed leaves her own ending alone.
  assert(switched(u"StellarBladeSave", true, true) && switched(u"StellarBladeCoop", true, true));
  assert(switched(u"StellarBladeSave", true, false));
  assert(!switched(u"StellarBladeSave", false, true));
  assert(!wrote("") && !wrote("the save name could not be written"));

  // The way back at the title: her name ends the hold once SB read its slot list again. The Online save ends no hold.
  for (const Saves back : {Saves::main, Saves::coop}) {
    assert(holds(true, back, false, true) && !holds(true, back, false, false));
    assert(!holds(false, back, false, true));
  }
  assert(holds(false, Saves::online, false, true) && holds(true, Saves::unread, false, true));
  // Written back but not read back: no later read tells it, so the name written counts. Else the name as read.
  const std::string unread = "the save name was written but did not read back: restart the game before you play";
  assert(went(unread, Saves::unread, true) == Saves::coop && went(unread, Saves::unread, false) == Saves::main);
  assert(!holds(true, went(unread, Saves::unread, false)));
  for (const Saves read : {Saves::main, Saves::coop, Saves::online, Saves::unread})
    assert(went("", read, true) == read && went("the save name could not be written", read, false) == read);

  // The held ending: it waits 75 s, then SB's title return. sbo off or a fault leaves at once. The title or SB's reload
  // ends it with no call, whatever else holds. Any other flow waits.
  constexpr uint64_t t = 1'000'000;
  assert(held(0, t, 2, false, false) == Held::none && held(0, t, 2, false, true) == Held::none);
  for (const int32_t flow : {0, 2, 3})
    assert(held(t, t, flow, false, false) == Held::wait && held(t, t + 74'999, flow, false, false) == Held::wait &&
           held(t, t + 75'000, flow, false, false) == Held::leave && held(t, t, flow, false, true) == Held::leave);
  for (const bool off : {false, true})
    assert(held(t, t + 80'000, 1, false, off) == Held::drop && held(t, t + 80'000, 2, true, off) == Held::drop);

  // A point guards once it is written. The ending screen's hook does not after its fault.
  using sbo::setting_guard::Install;
  assert(guards(Install::on, false) && !guards(Install::on, true));
  for (const Install i : {Install::wait, Install::bytes, Install::write, Install::names})
    assert(!guards(i, false));

  std::puts("ending_guard_test: ok");
}
