// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). After fight/classes/wheel_game.inc and
// fight_worker_shared.inc: its flags and fault_where.
// The class wheel's worker side (fight/classes/wheel/hold.h, wheel/grenade.h): Lua's tool requests, the log lines of
// the detour and the tool status line.

namespace sbo::pose {

// "tool on <pad bits> <key> <key>", "tool off" and "tool grenade <index>" (link/protocol.h's Request::tool 1 to 3).
// Returns the line for the log, empty for an on or off that changed nothing.
std::string ask_tool(const sbo::Request &request) {
  if (!game_pinned || blocked || tool_faulted)
    return std::string("tool: refused ") +
           (blocked ? "after sbo off" : !game_pinned ? "off the pinned build" : "after its fault");
  if (request.tool == 3) {
    tool_pick = static_cast<int>(request.number);
    return "tool: grenade " + std::to_string(request.number);
  }
  if (request.tool == 2)
    return tool_on.exchange(false) ? "tool: off" : "";
  const bool same = tool_pad.exchange(request.tool_pad) == request.tool_pad &&
                    tool_keys[0].exchange(request.tool_keys[0]) == request.tool_keys[0] &&
                    tool_keys[1].exchange(request.tool_keys[1]) == request.tool_keys[1];
  if (tool_on.exchange(true) && same)
    return "";
  return "tool: on, pad " + std::to_string(request.tool_pad) + ", keys " + std::to_string(request.tool_keys[0]) + " " +
         std::to_string(request.tool_keys[1]);
}

// Each worker pass: a line for each change the game thread made, the refusal and the fault said once.
void tool_pass() {
  static bool patched_logged = false, refused_logged = false, fault_logged = false;
  if (const bool p = tool_patched; p != patched_logged) {
    patched_logged = p;
    say(p ? std::string("tool: patched 0x141e34d00, the held grenade button opens the class wheel")
          : "tool: restored 0x141e34d00 (" + std::to_string(tool_taken.load()) + " holds taken this run)");
  }
  if (tool_refused && !std::exchange(refused_logged, true))
    say("tool refused: 0x141e34d00's first 32 bytes or the 8 int3 bytes before them are not build 26123051's, another "
        "hook holds it or no block near the game's image was free; the grenade button stays SB's for this run");
  if (!tool_faulted || std::exchange(fault_logged, true))
    return;
  char text[300];
  std::snprintf(text, sizeof text, "tool: fault 0x%08llx at %s reading 0x%llx, off until the game restarts",
                static_cast<unsigned long long>(tool_fault_code.load()), fault_where(tool_fault_rva).c_str(),
                static_cast<unsigned long long>(tool_fault_address.load()));
  say(text);
}

// sbo-status.txt's tool line (wheel/grenade.h's status_line).
std::string tool_status() {
  const char *state = tool_faulted ? "fault" : tool_refused ? "refused" : tool_patched ? "armed" : "off";
  std::lock_guard<std::mutex> lock(tool_m);
  return sbo::class_wheel::status_line(state, tool_on ? tool_selected : -1, tool_on ? tool_items : std::string());
}
} // namespace sbo::pose
