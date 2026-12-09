// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After nopause_game.inc and
// fight_worker_shared.inc: its flags and fault_where.
// SB's own pauses in a Coop session (online/session/nopause.h, nopause_game.inc): Lua's ask, the want the game thread
// reads and the log lines.

namespace sbo::pose {
namespace {
std::atomic<bool> nopause_asked{true}; // Lua's no_pause on or off (on until Lua says off).
bool nopause_patched_logged = false, nopause_refused_logged = false, nopause_faulted_logged = false,
     nopause_foreign_logged = false, nopause_waiting_logged = false;
} // namespace

// sbo off: the game thread takes the patch out at its next frame, or once no swallowed menu is held.
void nopause_block() { nopause_want = false; }

// Each worker pass (steam.cpp, beside options_pass): the want from linked (a peer past the handshake), the setting and
// a loaded save; a line for each change the game thread made. Returns the fault's line for the screen, once.
std::string nopause_pass(bool linked) {
  nopause_want = nopause_asked && linked && pinned && lua_state().world && !blocked && !nopause_faulted;
  if (const bool p = nopause_patched; p != nopause_patched_logged) {
    nopause_patched_logged = p;
    say(p ? std::string("nopause: patched 0x1422b07b0, SB's menus no longer pause the world in this Coop session")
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
    say(on ? std::string("nopause: asked on, SB's menus do not pause the world in a Coop session")
           : std::string("nopause: asked off, SB's menus pause the world as in solo play"));
}
} // namespace sbo::pose
