// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online flow's loading screen (online/entry/title/stage.lua): SB's loading screen with our lines on the title and
// across the loads to the Online map and to SBO Xion. Facts read on Stellar Blade's Steam build 26123051.
//
// Loading screen. Lua puts it up with USBBlueprintLibrary::LoadingScreenFadeAuto (exec 0x1426641e0), as the SBO lobby
// arrival does (online/lobby/arrival.lua): a WB_Loading_Basic made by SB's loading controller (UI manager +0x298),
// listed in the manager's auto list, which the controller ends at the entry's lifetime. lift() gives each tag-kLoad
// entry lifetime 0 so SB runs its own end fade at its next tick. The widget's native tick 0x142531ec0 puts the next
// game tip from its list (+0x738, count +0x740) on TextBlock_Tip (+0x6a8) every LoadingScreenGameTipChangeTime s while
// the count is not 0: quiet() sets the count of the widget of each tag-kLoad entry to 0 and keeps it, so the line Lua
// writes stays; lift() writes the kept count back first.
//
// This part has no Windows call: online/entry/title_game.inc makes the game calls on the game thread;
// tests/native/online/entry/title_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>

namespace sbo::title {

// online.entry's copy of online/lobby/loading.h's auto list facts: the UI manager's global (never its getter
// 0x1421343b0, which makes one when it is null), its auto list and count, kEntry bytes each with the FGuid at +0,
// the lifetime at +kLife and the tag at +kTag (impl 0x14c91ad10 writes them).
constexpr uint64_t kUiManager = 0x1470375a8;
constexpr size_t kAutoList = 0x3b0, kAutoCount = 0x3b8, kEntry = 0x40, kLife = 0x14, kTag = 0x2c;
constexpr uint8_t kLoad = 5; // ESBUILoadingScreenTag Load (enum table 0x145f2cb70: None 0 ... PhotoMode 4, Load 5).
constexpr int kMaxEntries = 64;
// The loading controller FSBLoadingScreenController at UI manager +0x298 (the studio exit 0x1424bbb70 passes it to
// CreateLoadingScreen 0x1424ebd00). Its widgets by FGuid, a TSet whose elements are 0x24 bytes at +0x18, count +0x20:
// the FGuid at +0, the widget's FWeakObjectPtr at +0x10 (StartFade 0x1424eb950 reads them so).
constexpr size_t kController = 0x298, kWidgets = 0x18, kWidgetCount = 0x20, kWidgetEntry = 0x24, kWidgetWeak = 0x10;
constexpr int kMaxWidgets = 256;
constexpr size_t kTipCount = 0x740; // int32: SBLoadingScreenWidget's game tip count (tick 0x142531ec0).
constexpr uint64_t kWeakGet = 0x142ba9510; // FWeakObjectPtr::Get(const FWeakObjectPtr *): the object or null.
// The UI manager: the getter 0x1421343b0 allocates kUiManagerSize bytes and constructs it with 0x14c917ec0, which
// writes kUiManagerVtable at +0 (its destructor 0x1424ee7f0 too). Only the getter and 0x142538190 write the global,
// with the same lazy make; nothing clears it, so a set global is the live manager for the run.
constexpr uint64_t kUiManagerVtable = 0x145d08480;
constexpr size_t kUiManagerSize = 0x588;
// The addresses read on the UI manager m, computed here with sbo::title's names. The glue includes them into a
// namespace with names of its own: sbo::pose's kController (the photo pause's controller getter 0x142321ee0) stood in
// for this kController there, so the widget count was read at m + 0x142321f00 and the first call faulted.
constexpr uintptr_t auto_list_at(uintptr_t m) { return m + kAutoList; }
constexpr uintptr_t auto_count_at(uintptr_t m) { return m + kAutoCount; }
constexpr uintptr_t widgets_at(uintptr_t m) { return m + kController + kWidgets; }
constexpr uintptr_t widget_count_at(uintptr_t m) { return m + kController + kWidgetCount; }
static_assert(kAutoCount + sizeof(int32_t) <= kUiManagerSize, "the auto list count lies inside the UI manager");
static_assert(kController + kWidgetCount + sizeof(int32_t) <= kUiManagerSize, "so does the widget count");

// What the sbo_title_loading_* exports hand Lua, as the result count (all eight words stay, so the counts
// Lua reads do not move). on: done; missing: no loading widget (or no UI manager); off: not the pinned build,
// sbo off or after the fault; idle: nothing to lift.
enum class Answer : uint8_t { on = 1, entering, busy, missing, off, leaving, wait, idle };

struct Guid {
  uint32_t a = 0, b = 0, c = 0, d = 0;
  bool operator==(const Guid &o) const { return a == o.a && b == o.b && c == o.c && d == o.d; }
  bool zero() const { return (a | b | c | d) == 0; }
};

// The FGuids of the tag-kLoad entries of the n at list, at most max: how many, -1 for an n out of range.
inline int loads(const uint8_t *list, int n, Guid *out, int max) {
  if (n < 0 || n > kMaxEntries)
    return -1;
  int found = 0;
  for (int i = 0; i < n && found < max; ++i) {
    const uint8_t *entry = list + static_cast<size_t>(i) * kEntry;
    if (entry[kTag] == kLoad)
      std::memcpy(&out[found++], entry, sizeof(Guid));
  }
  return found;
}

// online.entry's copy of online/lobby/loading.h's lift: every tag-kLoad entry gets lifetime 0. How many, or -1.
inline int lift(uint8_t *list, int n) {
  if (n < 0 || n > kMaxEntries)
    return -1;
  int ended = 0;
  for (int i = 0; i < n; ++i) {
    uint8_t *entry = list + static_cast<size_t>(i) * kEntry;
    if (entry[kTag] != kLoad)
      continue;
    const float zero = 0.0f;
    std::memcpy(entry + kLife, &zero, sizeof zero);
    ++ended;
  }
  return ended;
}

// The index of guid among the controller's count elements, or -1. A free slot holds list links, never a GUID SB made.
inline int widget_of(const uint8_t *elements, int count, const Guid &guid) {
  if (count < 0 || count > kMaxWidgets)
    return -1;
  for (int i = 0; i < count; ++i) {
    Guid g;
    std::memcpy(&g, elements + static_cast<size_t>(i) * kWidgetEntry, sizeof g);
    if (g == guid)
      return i;
  }
  return -1;
}

// The tips SB's widgets had before quiet(), to write back at lift(): one per black, kept by its FGuid.
struct Quiet {
  static constexpr int kMax = 8;
  Guid guid[kMax];
  int32_t count[kMax] = {};
  int n = 0;
  int find(const Guid &g) const {
    for (int i = 0; i < n; ++i)
      if (guid[i] == g)
        return i;
    return -1;
  }
  bool keep(const Guid &g, int32_t tips) {
    if (find(g) >= 0 || n == kMax)
      return false;
    guid[n] = g, count[n] = tips, ++n;
    return true;
  }
  void clear() { n = 0; }
};

} // namespace sbo::title
