// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_game_shared.inc: its fault_filter.
// SBO's title movie (online/entry/movie.h): the hooks in the Bink movie streamer's Init and tick slots.
// movie_worker.inc swaps the slots and logs.
//
// SB calls Init on whichever thread plays the movie, so the hook keeps nothing of the game thread's. Its own step (the
// list read, the renames, the log text) runs under the movie's fault latch. SB's Init always runs, outside the latch:
// a fault in the step lets the call through with SB's names, the latch stays set and the worker takes the hook out.

namespace sbo::pose {
namespace {
using MovieInit = bool (*)(void *streamer, void *names, uint8_t loop); // movie::kInit 0x141515450.
using MovieTick = bool (*)(void *streamer, float dt);                  // movie::kTick 0x141515610.
using MovieClose = void (*)(void *streamer);                           // movie::kClose 0x141516c40.
std::atomic<uint64_t> movie_next{0};      // SB's Init, kept before the swap: the hook calls it from its first call.
std::atomic<uint64_t> movie_next_tick{0}; // SB's tick, the same way.
// The streamer's own list as the tick hook renamed it: the streamer, what it took. movie_own_busy guards them (the
// hooks run on SB's movie thread; a busy call skips). movie_own_renamed: names still SBO's, for the worker's undo.
std::atomic<bool> movie_own_busy{false}, movie_own_renamed{false};
void *movie_own = nullptr;
sbo::movie::Kept movie_own_kept[sbo::movie::kMaxNames];
int movie_own_count = 0;
std::atomic<bool> movie_live{false};      // Rename on: the slot swapped, before sbo off and a fault.
std::atomic<bool> movie_faulted{false};
std::atomic<uint64_t> movie_fault_code{0}, movie_fault_rva{0}, movie_fault_address{0};
// The last Init's list for the worker's log: written under movie_text_busy, its count in movie_text_seq.
std::atomic<bool> movie_text_busy{false};
std::atomic<uint32_t> movie_text_seq{0};
char movie_text[256] = {};
bool movie_text_swapped = false;

// The step under the latch: SB's names described for the log, then each stock name made SBO_Title. The streamer's
// own list as the caller's (Init then copies nothing) is left alone.
__declspec(noinline) int movie_step(void *streamer, void *names, sbo::movie::Name *&list, sbo::movie::Kept *kept) {
  namespace mv = sbo::movie; // Qualified: sbo::pose has names of its own.
  if (!names || static_cast<uint8_t *>(names) == static_cast<uint8_t *>(streamer) + mv::kOwnList)
    return 0;
  list = *static_cast<mv::Name **>(names);
  const int32_t n = *reinterpret_cast<const int32_t *>(static_cast<uint8_t *>(names) + 8); // TArray's Num.
  if (!movie_own_busy.exchange(true)) {
    if (movie_own == streamer) { // Init frees the streamer's own list: what the tick hook kept of it is gone.
      movie_own = nullptr;
      movie_own_count = 0;
      movie_own_renamed = false;
    }
    movie_own_busy = false;
  }
  const bool text = !movie_text_busy.exchange(true);
  if (text)
    mv::describe(list, n, movie_text, sizeof movie_text); // SB's names, before the renames.
  const int count = movie_live ? mv::rename(list, n, kept, mv::kMaxNames) : 0;
  if (text) {
    movie_text_swapped = count > 0;
    ++movie_text_seq;
    movie_text_busy = false;
  }
  return count;
}
__declspec(noinline) void movie_give_back(sbo::movie::Name *list, const sbo::movie::Kept *kept, int count) {
  sbo::movie::restore(list, kept, count);
}
// The tick's step under the latch. Rename on: the stock names of the streamer's own list made SBO_Title once; when
// the entry playing was one, SB's close and the index one back, so SB's tick opens it again as ours. Rename off: the
// names given back (they play from the next open).
__declspec(noinline) void movie_tick_step(void *streamer) {
  namespace mv = sbo::movie; // Qualified: sbo::pose has names of its own.
  if (movie_own_busy.exchange(true))
    return;
  auto *const s = static_cast<uint8_t *>(streamer);
  auto *const list = *reinterpret_cast<mv::Name **>(s + mv::kOwnList);
  if (movie_live && movie_own != streamer) {
    const int32_t n = *reinterpret_cast<const int32_t *>(s + mv::kOwnCount);
    char names[sizeof movie_text];
    mv::describe(list, n, names, sizeof names); // SB's names, before the renames.
    const int count = mv::rename(list, n, movie_own_kept, mv::kMaxNames);
    if (count && !movie_text_busy.exchange(true)) { // Only a list renamed here: Init's own line stays otherwise.
      std::memcpy(movie_text, names, sizeof names);
      movie_text_swapped = true;
      ++movie_text_seq;
      movie_text_busy = false;
    }
    movie_own = streamer; // Looked at once per streamer, renamed or not.
    movie_own_count = count;
    movie_own_renamed = count > 0;
    int32_t &index = *reinterpret_cast<int32_t *>(s + mv::kIndex);
    if (count && *reinterpret_cast<const uint64_t *>(s + mv::kHandle) &&
        mv::replay(movie_own_kept, count, index)) {
      reinterpret_cast<MovieClose>(base + (mv::kClose - game::kImageBase))(streamer);
      index -= 1;
    }
  } else if (!movie_live && movie_own == streamer && movie_own_count) {
    mv::restore(list, movie_own_kept, movie_own_count);
    movie_own_count = 0;
    movie_own_renamed = false;
  }
  movie_own_busy = false;
}
// The tick slot's hook: SB's streamer in rcx, dt in xmm1 (the x64 convention), passed on as they came.
bool movie_tick(void *streamer, float dt) {
  if (!movie_faulted) {
    __try {
      movie_tick_step(streamer);
    } __except (fault_filter(GetExceptionInformation(), movie_fault_code, movie_fault_rva, movie_fault_address)) {
      movie_faulted = true;
      movie_live = false;
    }
  }
  return reinterpret_cast<MovieTick>(movie_next_tick.load())(streamer, dt); // Outside the latch.
}
// The slot's hook, called by SB with the streamer in rcx, the names in rdx and loop in r8b (the x64 convention).
bool movie_init(void *streamer, void *names, uint8_t loop) {
  sbo::movie::Kept kept[sbo::movie::kMaxNames];
  sbo::movie::Name *list = nullptr;
  int count = 0;
  if (!movie_faulted) {
    __try {
      count = movie_step(streamer, names, list, kept);
    } __except (fault_filter(GetExceptionInformation(), movie_fault_code, movie_fault_rva, movie_fault_address)) {
      movie_faulted = true;
      count = 0;
    }
  }
  const bool opened = reinterpret_cast<MovieInit>(movie_next.load())(streamer, names, loop); // Outside the latch.
  if (count) {
    __try {
      movie_give_back(list, kept, count); // The caller's list as SB made it.
    } __except (fault_filter(GetExceptionInformation(), movie_fault_code, movie_fault_rva, movie_fault_address)) {
      movie_faulted = true;
    }
  }
  return opened;
}
} // namespace
} // namespace sbo::pose
