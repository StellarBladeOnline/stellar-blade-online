// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).

namespace sbo::pose {
namespace {
// ---- Survival Protocol's 40 text keys (online/modes/sp/text.h), the game thread's add to ItemStringTable and
// StringTable_UI ----
// Every 250 ms once SP's first rows batch was taken (its rows name these keys), never after sbo off: sptext::pass over
// both tables. A table waits while it is missing from SB's registry or not loaded. Each absent key goes in the way
// ImportStrings adds one (14285ffb1-142860143), under the table's two locks. Out of line under this part's own SEH
// latch: the first fault ends the passes for the run and the handler lets go of the locks this code took. A fault
// inside GetDisplayString can leave the text manager's own lock held, as with every other game call in the mod.
// SB's calls are game/camp_text.h's: the registry's getter 0x142861590 and its find 0x142861810 (TSharedPtr out, the
// FName by value), the table's FindEntry 0x14285eb90 (TSharedPtr out; takes +0xd0 itself), FTextKey from an FString
// 0x142880710, the text manager *(0x142647d20() + 0x198), GetDisplayString 0x142882dd0 (copies the source), FString's
// copy 0x140e4b740, the entry factory 0x14285daf0 (takes one strong count of the owner, the copied source and the
// display string), KeysToEntries' emplace 0x14288dc30 (copies the key and the entry) and DisplayStringsToKeys' emplace
// 0x14288db40 (moves the display string, copies the key).
using SptextFindTable = void (*)(void *registry, SharedRef *out, uint64_t id);
using SptextFindEntry = void (*)(void *table, SharedRef *out, const FStringArg *key);
using SptextCopy = FStringArg *(*)(FStringArg *out, const FStringArg *source);
using SptextMakeEntry = void (*)(SharedRef *out, SharedRef *owner, FStringArg *source, SharedRef *display);
using SptextAddKey = void (*)(void *map, const FStringArg *key, const SharedRef *entry);
using SptextAddDisplay = void (*)(void *map, SharedRef *display, const FStringArg *key);
std::atomic<bool> sptext_faulted{false};
std::atomic<uint64_t> sptext_fault_code{0}, sptext_fault_rva{0}, sptext_fault_address{0};
std::atomic<uint32_t> sptext_words[sptext::kTableCount] = {}; // sptext::pack of each table's passes, for the worker.
sptext::Passes sptext_done;
uint64_t sptext_next = 0;
void *sptext_held[2] = {}; // The table locks held now, in the order taken: the handler lets them go backwards.

// sptext::pass's Game on the live tables.
struct WinSptextGame {
  uintptr_t registry = 0, manager = 0;
  SharedRef tables[sptext::kTableCount] = {};
  bool open(size_t t) {
    const NameView view{sptext::kTables[t].id, uint32_t(wcslen(sptext::kTables[t].id)), false};
    uint64_t id = 0;
    game_function<MakeName>(kMakeName)(&id, &view, 1, 0); // 1: FNAME_Add. A table's name has no number suffix.
    game_function<SptextFindTable>(camp_text::kFindTable)(reinterpret_cast<void *>(registry), &tables[t], id);
    // FStringTable +0x18: the byte PostLoad sets once Serialize filled it (ResolveStringTableEntry reads it too).
    return game::plausible(tables[t].object) && at<uint8_t>(tables[t].object + camp_text::kLoaded);
  }
  bool has(size_t t, const char16_t *key) {
    const FStringArg k = camp_text_view(key);
    SharedRef found;
    game_function<SptextFindEntry>(camp_text::kFindEntry)(reinterpret_cast<void *>(tables[t].object), &found, &k);
    camp_text_release(found.controller);
    return found.object != 0;
  }
  void lock(size_t t) { // +0xd0, then +0x148, as ImportStrings enters them (0x14285fcb3, 0x14285fccf).
    sptext_held[0] = reinterpret_cast<void *>(tables[t].object + camp_text::kTableLock);
    EnterCriticalSection(static_cast<LPCRITICAL_SECTION>(sptext_held[0]));
    sptext_held[1] = reinterpret_cast<void *>(tables[t].object + sptext::kMetaLock);
    EnterCriticalSection(static_cast<LPCRITICAL_SECTION>(sptext_held[1]));
  }
  void unlock(size_t) {
    LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(sptext_held[1]));
    sptext_held[1] = nullptr;
    LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(sptext_held[0]));
    sptext_held[0] = nullptr;
  }
  // online.modes.sp's copy of world/maps/matrix13/camp_text_game.inc's camp_text_add: one absent key, as ImportStrings
  // adds it (14285ffb1-142860143).
  void add(size_t t, const char16_t *key_text, const char16_t *text_text) {
    const SharedRef &table = tables[t];
    const FStringArg key = camp_text_view(key_text), text = camp_text_view(text_text);
    const auto text_key = game_function<TextKey>(camp_text::kTextKey);
    TextKeyOut ns, id;
    text_key(&ns, reinterpret_cast<const void *>(table.object + camp_text::kNamespace));
    text_key(&id, &key);
    SharedRef display, entry;
    game_function<DisplayString>(camp_text::kDisplayString)(reinterpret_cast<void *>(manager), &display, &ns, &id,
                                                            &text);
    FStringArg source{};
    FStringArg *const copied = game_function<SptextCopy>(camp_text::kCopy)(&source, &text);
    SharedRef owner = table; // The factory takes one strong count of it. It takes all of display and source.
    _InterlockedIncrement(camp_text_count(table.controller, camp_text::kStrong));
    game_function<SptextMakeEntry>(camp_text::kMakeEntry)(&entry, &owner, copied, &display);
    game_function<SptextAddKey>(camp_text::kAddKey)(reinterpret_cast<void *>(table.object + camp_text::kKeys), &key,
                                                    &entry);
    SharedRef shown{at<uintptr_t>(entry.object + camp_text::kEntryDisplay),
                    at<uintptr_t>(entry.object + camp_text::kEntryDisplayRef)};
    if (shown.controller)
      _InterlockedIncrement(camp_text_count(shown.controller, camp_text::kStrong));
    game_function<SptextAddDisplay>(camp_text::kAddDisplay)(
        reinterpret_cast<void *>(table.object + camp_text::kDisplays), &shown, &key);
    camp_text_release(shown.controller); // As ImportStrings does (142860143): what the emplace left, if anything.
    camp_text_release(entry.controller);
  }
  void close(size_t t) {
    camp_text_release(tables[t].controller);
    tables[t] = SharedRef();
  }
};
__declspec(noinline) void sptext_body() {
  if (!game::plausible(at<uintptr_t>(base + (camps::kMallocAt - game::kImageBase))))
    return; // The calls below allocate. FMemory's calls make GMalloc when null.
  WinSptextGame g;
  const uintptr_t holder = game_function<SingletonGet>(camp_text::kManagerHolder)();
  g.manager = game::plausible(holder) ? at<uintptr_t>(holder + camp_text::kManager) : 0;
  g.registry = game_function<SingletonGet>(camp_text::kRegistry)();
  if (!game::plausible(g.manager) || !game::plausible(g.registry))
    return;
  sptext::pass(g, sptext_done);
  for (size_t t = 0; t < sptext::kTableCount; ++t)
    sptext_words[t] = sptext::pack(sptext_done.passes[t], sptext_done.added[t]);
}
void sptext_tick() {
  const uint64_t now = GetTickCount64();
  if (now < sptext_next)
    return;
  sptext_next = now + sptext::kCheckMs;
  __try {
    sptext_body();
  } __except (fault_filter(GetExceptionInformation(), sptext_fault_code, sptext_fault_rva, sptext_fault_address)) {
    if (sptext_held[1])
      LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(sptext_held[1]));
    if (sptext_held[0])
      LeaveCriticalSection(static_cast<LPCRITICAL_SECTION>(sptext_held[0]));
    sptext_faulted = true; // The keys already in stay; the worker says it once.
  }
}
} // namespace
} // namespace sbo::pose
