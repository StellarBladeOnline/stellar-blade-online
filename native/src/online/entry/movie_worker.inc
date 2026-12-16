// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight_worker_shared.inc: its swap_slot,
// slot_value and fault_where.
// SBO's title movie, the worker's side (online/entry/movie.h): the Init and tick slots swapped once a run on the
// pinned build before sbo off, when SBO's movie file is there. At sbo off and after a fault the Init slot goes back at
// once; the tick slot once its hook has given the streamer's own names back (at the streamer's next tick). Each list a
// hook renames in the log, so a test shows which movie SB asked for.

namespace sbo::pose {

namespace {
bool movie_tried = false, movie_on = false, movie_tick_on = false, movie_fault_logged = false;
uint32_t movie_logged_seq = 0;
uint64_t movie_sb_init() { return base + (sbo::movie::kInit - game::kImageBase); }
uint64_t movie_hook() { return reinterpret_cast<uintptr_t>(&movie_init); }
uint64_t movie_sb_tick() { return base + (sbo::movie::kTick - game::kImageBase); }
uint64_t movie_tick_hook() { return reinterpret_cast<uintptr_t>(&movie_tick); }
void movie_install() {
  movie_tried = true;
  wchar_t exe[MAX_PATH];
  const DWORD length = GetModuleFileNameW(nullptr, exe, MAX_PATH);
  const std::wstring path = sbo::movie::movie_path(std::wstring(exe, length && length < MAX_PATH ? length : 0));
  if (path.empty() || GetFileAttributesW(path.c_str()) == INVALID_FILE_ATTRIBUTES) {
    say("title movie off: SB/Content/Movies/SBO_Title.bk2 not found; SB's own title movie plays");
    return;
  }
  const uint64_t init = movie_sb_init(), tick = movie_sb_tick();
  movie_next = init; // Before the swaps: the hooks call them from their first call.
  movie_next_tick = tick;
  movie_live = true;
  uint64_t held = 0;
  if (!swap_slot(sbo::movie::kInitSlot, init, movie_hook(), held) || held != init) {
    movie_live = false;
    say("title movie refused: 0x145ab9e48 holds " + slot_value(held) +
        ", not the Bink streamer's Init (another mod's hook?); left as it is, SB's own title movie plays");
    return;
  }
  movie_on = true;
  if (!swap_slot(sbo::movie::kTickSlot, tick, movie_tick_hook(), held) || held != tick) {
    say("title movie: 0x145ab9e58 holds " + slot_value(held) +
        ", not the Bink streamer's tick (another mod's hook?); left as it is, a movie SB started before this pass "
        "stays SB's");
  } else {
    movie_tick_on = true;
  }
  say(std::string("title movie on: 0x145ab9e48 swapped from the Bink streamer's Init to our hook") +
      (movie_tick_on ? " and 0x145ab9e58 from its tick" : "") + "; SB's title movies play SBO_Title.bk2");
}
} // namespace

// The slot back to SB's Init by a compare-and-swap from our hook only, at sbo off and after a fault. A slot that
// would not swap keeps the hook, which then passes SB's names through (no movie_live).
void movie_undo(const char *why) {
  movie_live = false;
  if (!movie_on)
    return;
  movie_on = false;
  uint64_t held = 0;
  const bool back = swap_slot(sbo::movie::kInitSlot, movie_hook(), movie_sb_init(), held) && held == movie_hook();
  say(std::string("title movie off (") + why + "): " +
      (back ? "0x145ab9e48 holds the Bink streamer's Init again" : "our hook stays in 0x145ab9e48, passing SB's names") +
      (movie_tick_on ? "; 0x145ab9e58 goes back once the streamer has SB's names again" : ""));
}
// The tick slot back by a compare-and-swap from our hook only, once rename is off and the hook gave the names back.
void movie_tick_undo() {
  if (!movie_tick_on || movie_live || movie_own_renamed)
    return;
  movie_tick_on = false;
  uint64_t held = 0;
  const bool back = swap_slot(sbo::movie::kTickSlot, movie_tick_hook(), movie_sb_tick(), held) && held == movie_tick_hook();
  say(back ? "title movie: 0x145ab9e58 holds the Bink streamer's tick again"
           : "title movie: our hook stays in 0x145ab9e58, passing SB's tick");
}

// Every pass: the fault, said once; the slot swapped once a run; each new Init list in the log.
void movie_pass() {
  if (movie_faulted && !movie_fault_logged) {
    movie_fault_logged = true;
    char text[200];
    std::snprintf(text, sizeof text, "title movie fault 0x%08llx in %s reading 0x%llx: SB's own title movie plays for the run",
                  static_cast<unsigned long long>(movie_fault_code.load()), fault_where(movie_fault_rva).c_str(),
                  static_cast<unsigned long long>(movie_fault_address.load()));
    say(text);
    movie_undo("a fault");
  }
  if (!movie_tried && game_pinned && !blocked && !movie_faulted)
    movie_install();
  movie_tick_undo();
  if (movie_text_seq == movie_logged_seq || movie_text_busy.exchange(true))
    return;
  movie_logged_seq = movie_text_seq;
  const std::string list = movie_text;
  const bool swapped = movie_text_swapped;
  movie_text_busy = false;
  say("title movie: SB plays " + (list.empty() ? std::string("no name") : list) +
      (swapped ? " (SB's title names played as SBO_Title)" : ""));
}

} // namespace sbo::pose
