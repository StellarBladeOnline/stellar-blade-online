// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// characters' copy of online/modes/sp/text_game.inc's ItemStringTable add. Part of glue/tick.cpp, one translation
// unit with it (see there).

namespace sbo::pose {
namespace {
// ---- The characters' 18 item names (characters/text.h), the game thread's add to ItemStringTable ----
// Every 250 ms once the characters rows batch was taken (its items name these keys), never after sbo off:
// chartext::pass. The table waits while it is missing from SB's registry or not loaded. Each absent key goes in the
// way ImportStrings adds one (14285ffb1-142860143), under the table's two locks (+0xd0, then +0x148: 0x14285fcb3,
// 0x14285fccf). Out of line under this part's own SEH latch: the first fault ends the passes for the run and the
// handler lets go of the locks this code took. SB's calls and offsets are game/camp_text.h's, as SP's copy uses them.
using ChartextFindTable = void (*)(void *registry, SharedRef *out, uint64_t id);
using ChartextFindEntry = void (*)(void *table, SharedRef *out, const FStringArg *key);
using ChartextCopy = FStringArg *(*)(FStringArg *out, const FStringArg *source);
using ChartextMakeEntry = void (*)(SharedRef *out, SharedRef *owner, FStringArg *source, SharedRef *display);
using ChartextAddKey = void (*)(void *map, const FStringArg *key, const SharedRef *entry);
using ChartextAddDisplay = void (*)(void *map, SharedRef *display, const FStringArg *key);
constexpr size_t kChartextMetaLock = 0x148; // FStringTable's KeyMetaDataCS (ImportStrings enters it at 0x14285fccf).
std::atomic<bool> chartext_faulted{false};
std::atomic<uint64_t> chartext_fault_code{0}, chartext_fault_rva{0}, chartext_fault_address{0};
std::atomic<uint32_t> chartext_word{0}; // chartext::pack of the passes, for the worker.
chartext::Passes chartext_done;
uint64_t chartext_next = 0;
void *chartext_held[2] = {}; // The table locks held now, in the order taken: the handler lets them go backwards.

// chartext::pass's Game on the live table.
struct WinChartextGame {
  uintptr_t registry = 0, manager = 0;
  SharedRef table = {};
  bool open() {
    const NameView view{chartext::kTable, uint32_t(wcslen(chartext::kTable)), false};
    uint64_t id = 0;
    game_function<MakeName>(kMakeName)(&id, &view, 1, 0); // 1: FNAME_Add. The table's name has no number suffix.
    game_function<ChartextFindTable>(camp_text::kFindTable)(reinterpret_cast<void *>(registry), &table, id);
    // FStringTable +0x18: the byte PostLoad sets once Serialize filled it.
    return game::plausible(table.object) && at<uint8_t>(table.object + camp_text::kLoaded);
  }
  bool has(const char16_t *key) {
    const FStringArg k = camp_text_view(key);
    SharedRef found;
    game_function<ChartextFindEntry>(camp_text::kFindEntry)(reinterpret_cast<void *>(table.object), &found, &k);
    camp_text_release(found.controller);
    return found.object != 0;
  }
  void lock() {
    chartext_held[0] = reinterpret_cast<void *>(table.object + camp_text::kTableLock);
    EnterCriticalSection(static_cast<LPCRITICAL_SECTION>(chartext_held[0]));
    chartext_held[1] = reinterpret_cast<void *>(table.object + kChartextMetaLock);
    EnterCriticalSection(static_cast<LPCRITICAL_SECTION>(chartext_held[1]));
  }
  void unlock() {
    LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(chartext_held[1]));
    chartext_held[1] = nullptr;
    LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(chartext_held[0]));
    chartext_held[0] = nullptr;
  }
  // One absent key, as ImportStrings adds it (14285ffb1-142860143).
  void add(const char16_t *key_text, const char16_t *text_text) {
    const FStringArg key = camp_text_view(key_text), text = camp_text_view(text_text);
    const auto text_key = game_function<TextKey>(camp_text::kTextKey);
    TextKeyOut ns, id;
    text_key(&ns, reinterpret_cast<const void *>(table.object + camp_text::kNamespace));
    text_key(&id, &key);
    SharedRef display, entry;
    game_function<DisplayString>(camp_text::kDisplayString)(reinterpret_cast<void *>(manager), &display, &ns, &id,
                                                            &text);
    FStringArg source{};
    FStringArg *const copied = game_function<ChartextCopy>(camp_text::kCopy)(&source, &text);
    SharedRef owner = table; // The factory takes one strong count of it. It takes all of display and source.
    _InterlockedIncrement(camp_text_count(table.controller, camp_text::kStrong));
    game_function<ChartextMakeEntry>(camp_text::kMakeEntry)(&entry, &owner, copied, &display);
    game_function<ChartextAddKey>(camp_text::kAddKey)(reinterpret_cast<void *>(table.object + camp_text::kKeys), &key,
                                                      &entry);
    SharedRef shown{at<uintptr_t>(entry.object + camp_text::kEntryDisplay),
                    at<uintptr_t>(entry.object + camp_text::kEntryDisplayRef)};
    if (shown.controller)
      _InterlockedIncrement(camp_text_count(shown.controller, camp_text::kStrong));
    game_function<ChartextAddDisplay>(camp_text::kAddDisplay)(
        reinterpret_cast<void *>(table.object + camp_text::kDisplays), &shown, &key);
    camp_text_release(shown.controller); // As ImportStrings does (142860143): what the emplace left, if anything.
    camp_text_release(entry.controller);
  }
  void close() {
    camp_text_release(table.controller);
    table = SharedRef();
  }
};
__declspec(noinline) void chartext_body() {
  if (!game::plausible(at<uintptr_t>(base + (camps::kMallocAt - game::kImageBase))))
    return; // The calls below allocate. FMemory's calls make GMalloc when null.
  WinChartextGame g;
  const uintptr_t holder = game_function<SingletonGet>(camp_text::kManagerHolder)();
  g.manager = game::plausible(holder) ? at<uintptr_t>(holder + camp_text::kManager) : 0;
  g.registry = game_function<SingletonGet>(camp_text::kRegistry)();
  if (!game::plausible(g.manager) || !game::plausible(g.registry))
    return;
  chartext::pass(g, chartext_done);
  chartext_word = chartext::pack(chartext_done.passes, chartext_done.added);
}
void chartext_tick() {
  const uint64_t now = GetTickCount64();
  if (now < chartext_next)
    return;
  chartext_next = now + chartext::kCheckMs;
  __try {
    chartext_body();
  } __except (fault_filter(GetExceptionInformation(), chartext_fault_code, chartext_fault_rva,
                           chartext_fault_address)) {
    if (chartext_held[1])
      LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(chartext_held[1]));
    if (chartext_held[0])
      LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(chartext_held[0]));
    chartext_faulted = true; // The keys already in stay; the worker says it once.
  }
}
} // namespace
} // namespace sbo::pose
