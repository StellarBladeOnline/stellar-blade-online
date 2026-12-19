// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// SB's view of the characters' items for sbo_char_items (characters/dlc.h), on the game thread (Lua calls the export
// there), behind this part's SEH latch: a fault turns the export off for the run. Each text is read fresh at its first
// character. SB's functions run only while every global they read is set. Nothing is written to the game but the
// condition group SB builds and releases itself. After freeze_game_shared.inc: its MakeName.

namespace sbo::pose {
namespace {
using CharFindActor = uintptr_t (*)(uintptr_t singleton, int32_t guid);           // FUN_141ad7cf0.
using CharFindBucket = uintptr_t (*)(uintptr_t singleton, int32_t type, int32_t guid); // FUN_141ad8490.
using CharHeld = int32_t (*)(uintptr_t bucket, const uint64_t *alias);            // FUN_141be1580.
using CharSlotFind = int32_t *(*)(uintptr_t map, int32_t *index, int32_t slot);   // FUN_141a9aa60.
using CharBuild = void (*)(uintptr_t manager, uintptr_t *out, uint64_t group, uintptr_t context); // FUN_141c8c820.
using CharTest = bool (*)(uintptr_t group, uintptr_t context);                    // FUN_141c8bda0.
using CharRelease = void (*)(uintptr_t *shared);                                  // FUN_140e39af0.
std::atomic<bool> chdlc_faulted{false}; // The latch: off for the run after a fault.
std::atomic<uint64_t> chdlc_fault_code{0}, chdlc_fault_rva{0}, chdlc_fault_address{0};
sbo::chardlc::Stream chdlc_stream; // Game thread only.
uint64_t chdlc_names[2 * sbo::chardlc::kMaxItems] = {}; // FNames made once a run, by text (FNames do not move).
const char *chdlc_texts[2 * sbo::chardlc::kMaxItems] = {};

// Every constant is written with its namespace: this file is inside sbo::pose, where fight_game_shared.inc's kFindActor
// hid chardlc's (the same address today).
struct CharDlcGame {
  uintptr_t singleton = 0, manager = 0, bucket = 0, fsb = 0;
  static uintptr_t global(uint64_t at_) { return at<uintptr_t>(base + (at_ - game::kImageBase)); }
  bool ready() {
    const uintptr_t client = global(sbo::chardlc::kClient);
    singleton = global(sbo::chardlc::kLogicSingleton);
    manager = global(sbo::chardlc::kConditions);
    if (!game::plausible(client) || !game::plausible(singleton) || !game::plausible(manager))
      return false;
    const int32_t guid = at<int32_t>(client + sbo::chardlc::kPlayerGuid);
    if (!guid)
      return false;
    bucket = game_function<CharFindBucket>(sbo::chardlc::kFindBucket)(singleton, sbo::chardlc::kInventory, guid);
    const uintptr_t logic = game_function<CharFindActor>(sbo::chardlc::kFindActor)(singleton, guid);
    fsb = game::plausible(logic) ? at<uintptr_t>(logic + sbo::chardlc::kLogicFsb) : 0;
    return game::plausible(bucket) && game::plausible(fsb);
  }
  static uint64_t name(const char *text) {
    size_t k = 0;
    for (; k < 2 * sbo::chardlc::kMaxItems && chdlc_texts[k]; ++k)
      if (chdlc_texts[k] == text) // The batch's own strings: one pointer per text.
        return chdlc_names[k];
    if (k == 2 * sbo::chardlc::kMaxItems)
      return 0;
    wchar_t wide[64];
    uint32_t n = 0;
    for (; text[n] && n + 1 < 64; ++n)
      wide[n] = wchar_t(uint8_t(text[n]));
    wide[n] = 0;
    const NameView view{wide, n, false};
    uint64_t made = 0;
    game_function<MakeName>(kMakeName)(&made, &view, 1, 0); // 1: FNAME_Add. No number suffix in these names.
    chdlc_texts[k] = text;
    chdlc_names[k] = made;
    return made;
  }
  int held(uint64_t alias) const { return game_function<CharHeld>(sbo::chardlc::kHeld)(bucket, &alias); }
  int pass(uint64_t group) const {
    uintptr_t shared[2] = {0, 0}; // The shared pointer SB's add builds on its stack: object, controller.
    game_function<CharBuild>(sbo::chardlc::kBuild)(manager, shared, group, fsb + sbo::chardlc::kFsbContext);
    const int r = !shared[0] ? 1
                  : game_function<CharTest>(sbo::chardlc::kTest)(shared[0], fsb + sbo::chardlc::kFsbContext) ? 1 : 0;
    game_function<CharRelease>(sbo::chardlc::kRelease)(shared);
    return r;
  }
  int slot5(char *out, size_t cap) const {
    int32_t index = -1;
    game_function<CharSlotFind>(sbo::chardlc::kSlotFind)(fsb + sbo::chardlc::kEquipped, &index,
                                                         sbo::chardlc::kNanoSuit);
    if (index < 0)
      return 0;
    const uintptr_t data = at<uintptr_t>(fsb + sbo::chardlc::kEquipped);
    const uint64_t alias = at<uint64_t>(data + uint64_t(index) * sbo::chardlc::kSlotElement + sbo::chardlc::kSlotAlias);
    const uint32_t none = at<uint32_t>(base + (sbo::chardlc::kNoneName - game::kImageBase));
    if (uint32_t(alias) == none && !(alias >> 32))
      return 0;
    const auto read = [](uint64_t a, void *to, size_t size) {
      std::memcpy(to, reinterpret_cast<const void *>(a), size);
      return true;
    };
    size_t n = 0;
    if (!pilot::fname(read, base + (pilot::kNamePool - game::kImageBase), uint32_t(alias), uint32_t(alias >> 32), out,
                      cap, n))
      return -1;
    for (size_t k = 0; k < n; ++k)
      if (out[k] == ' ')
        return -1;
    return int(n);
  }
};

// Out of line with plain values in and out: the __try below catches a fault only in a function it calls.
__declspec(noinline) size_t chdlc_body(char *out, size_t cap) {
  CharDlcGame g;
  return sbo::chardlc::text(g, out, cap);
}
size_t chdlc_fill(char *out, size_t cap) {
  size_t n = 0;
  __try {
    n = chdlc_body(out, cap);
  } __except (fault_filter(GetExceptionInformation(), chdlc_fault_code, chdlc_fault_rva, chdlc_fault_address)) {
    chdlc_faulted = true;
    n = 0;
  }
  return n;
}
// sbo_char_items' answer: 1 + the next character, 1 at a text's end, 0 off.
int chdlc_next() {
  if (chdlc_faulted)
    return 0;
  const int r = chdlc_stream.next(chdlc_fill);
  return chdlc_faulted ? 0 : r;
}
} // namespace
} // namespace sbo::pose
