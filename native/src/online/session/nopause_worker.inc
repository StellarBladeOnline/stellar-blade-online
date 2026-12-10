// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After nopause_game.inc and
// fight_worker_shared.inc: its flags and fault_where.
// SB's own pauses in a Coop session (online/session/nopause.h, nopause_game.inc): Lua's ask, the want the game thread
// reads and the log lines.

namespace sbo::pose {
namespace {
// Lua's ask, on until Lua says off: no_pause on and a member on our map, or Online (online/session/nopause.lua).
std::atomic<bool> nopause_asked{true};
bool nopause_patched_logged = false, nopause_refused_logged = false, nopause_faulted_logged = false,
     nopause_foreign_logged = false, nopause_waiting_logged = false;
// nopause.h's kHookSlots: swapped once a run, the first time the patch is wanted, before the game thread writes it;
// undone at sbo off and after a fault once the patch is out. The patch is never written without them.
Filter nopause_slots_state = Filter::untried;
uint64_t nopause_hook(size_t i) {
  return i == 0   ? reinterpret_cast<uintptr_t>(&nopause_menu_close)
         : i == 1 ? reinterpret_cast<uintptr_t>(&nopause_input<1>)
                  : reinterpret_cast<uintptr_t>(&nopause_input<2>);
}
std::string nopause_slot_at(uint64_t at) {
  char text[24];
  std::snprintf(text, sizeof text, "0x%llx", static_cast<unsigned long long>(at));
  return text;
}
void nopause_slots_install() {
  namespace np = sbo::nopause; // Qualified: sbo::pose has names of its own (pick_game.inc's kSlotCount).
  size_t done = 0;
  for (; done < np::kHookCount; ++done) {
    const uint64_t at = base + (np::kHookSlots[done].at - game::kImageBase);
    const uint64_t held = *reinterpret_cast<const volatile uint64_t *>(at);
    uint64_t got = 0;
    if (!np::may_swap(held, nopause_hook(done))) {
      say("nopause refused: " + nopause_slot_at(np::kHookSlots[done].at) + " holds " + slot_value(held) +
          "; left as it is, SB's menus pause the world for this run");
      break;
    }
    nopause_next[done] = held; // Before the swap: the hook calls it from its first call.
    if (!swap_slot(np::kHookSlots[done].at, held, nopause_hook(done), got) || got != held) {
      say("nopause refused: " + nopause_slot_at(np::kHookSlots[done].at) + " would not swap (error " +
          std::to_string(GetLastError()) + "); SB's menus pause the world for this run");
      break;
    }
  }
  for (size_t i = done; done < np::kHookCount && i-- > 0;) { // A slot refused: the ones swapped go back.
    uint64_t got = 0;
    swap_slot(np::kHookSlots[i].at, nopause_hook(i), nopause_next[i], got);
  }
  nopause_slots_state = done == np::kHookCount ? Filter::on : Filter::refused;
}
// Each slot back to what it held before ours by a compare-and-swap from our hook only. A slot that will not swap
// (another mod swapped in after us) keeps our hook, which passes every call on.
void nopause_slots_undo(const char *why) {
  namespace np = sbo::nopause; // Qualified: sbo::pose has names of its own (pick_game.inc's kSlotCount).
  nopause_slots_state = Filter::off;
  int back = 0;
  for (size_t i = 0; i < np::kHookCount; ++i) {
    uint64_t got = 0;
    back += swap_slot(np::kHookSlots[i].at, nopause_hook(i), nopause_next[i], got) && got == nopause_hook(i);
  }
  say(std::string("nopause slots off (") + why + "): " + std::to_string(back) + " of " +
      std::to_string(np::kHookCount) + " hold what they held before ours");
}
} // namespace

// sbo off: the game thread takes the patch out at its next frame, or once no swallowed menu is held.
void nopause_block() { nopause_want = false; }

// Each worker pass (steam.cpp, beside options_pass): the want from linked (a peer past the handshake), the reads of
// nopause.h's solo_area (a match lobby, our zone one of SBO's own, our zone's type one SB plays alone and
// Link::solo_pair), the setting and a loaded save; a line for each change the game thread made. Returns the fault's
// line for the screen, once.
std::string nopause_pass(bool linked, bool match, bool sbo_zone, bool solo_zone, bool solo_pair) {
  namespace np = sbo::nopause; // Qualified: sbo::pose has names of its own (pick_game.inc's kSlotCount).
  const bool want = np::wanted(nopause_asked, linked, np::solo_area(match, sbo_zone, solo_zone, solo_pair), pinned,
                               lua_state().world, blocked, nopause_faulted);
  if (want && nopause_slots_state == Filter::untried)
    nopause_slots_install();
  nopause_want = want && nopause_slots_state == Filter::on;
  if (nopause_slots_state == Filter::on && (blocked || nopause_faulted) && !nopause_patched)
    nopause_slots_undo(blocked ? "sbo off" : "a fault");
  if (const bool p = nopause_patched; p != nopause_patched_logged) {
    nopause_patched_logged = p;
    say(p ? std::string("nopause: patched 0x1422b07b0, SB's menus no longer pause the world while linked")
          : "nopause: restored 0x1422b07b0, SB's menus pause the world again (" +
                std::to_string(nopause_swallowed.load()) + " pauses skipped, " +
                std::to_string(nopause_foreign.load()) + " calls off the game thread passed this run)");
  }
  // The want gone while a swallowed menu is held: the patch stays until it closes (nopause.h's patch()).
  if (const bool waiting = nopause_patched && !nopause_want && nopause_held; waiting != nopause_waiting_logged) {
    nopause_waiting_logged = waiting;
    if (waiting)
      say("nopause: off asked while an SB menu is up; the patch stays until that menu closes or the map changes");
  }
  if (nopause_refused && !nopause_refused_logged) {
    nopause_refused_logged = true;
    say(nopause_overwritten
            ? std::string("nopause refused: another hook replaced the jump at 0x1422b07b0; its bytes stay and SB's "
                          "menus pause the world for this run")
            : std::string("nopause refused: 0x1422b07b0's first 15 bytes or the 8 int3 bytes before them are not "
                          "build 26123051's, no block near the game's image was free or the patch could not be "
                          "written; SB's menus pause the world for this run"));
  }
  if (nopause_foreign && !nopause_foreign_logged) {
    nopause_foreign_logged = true;
    say("nopause: SB's pause function was called off the game thread; such calls reach SB unchanged (" +
        std::to_string(nopause_foreign.load()) + " so far)");
  }
  if (nopause_faulted && !nopause_faulted_logged) {
    nopause_faulted_logged = true;
    char text[300];
    std::snprintf(text, sizeof text,
                  "nopause fault 0x%08llx in %s reading 0x%llx: off for this run; SB's menus pause the world again",
                  static_cast<unsigned long long>(nopause_fault_code.load()), fault_where(nopause_fault_rva).c_str(),
                  static_cast<unsigned long long>(nopause_fault_address.load()));
    say(text);
    return text;
  }
  return std::string();
}

// Lua's no_pause on or off (Command::nopause). A change is logged.
void ask_nopause(bool on) {
  if (nopause_asked.exchange(on) != on)
    say(on ? std::string("nopause: asked on, SB's menus do not pause the world while linked outside solo areas")
           : std::string("nopause: asked off, SB's menus pause the world as in solo play"));
}
} // namespace sbo::pose
