// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// Raid bosses, the worker's side (world/raids/raid.h): Lua's raid spawn, raid drop and the raid status line, on
// raid_game.inc's raid_core under raid_m. A spawn or a drop sets raid_wants, so the game thread arms the job on SB's
// logic thread, which spawns, watches and despawns (raid_game.inc). The world of a spawn is raid_game.inc's map-load
// count at the ask. After a fault of the game half the core latches (raid.h's fault).

namespace sbo::pose {

namespace {
// Under raid_m: off with sbo off or off the pinned build, and the game half's fault latched.
void raid_sync() {
  raid_core.set_off(blocked || !game_pinned);
  if (raid_faulted && raid_core.state() != raids::State::fault)
    raid_core.fault();
}
} // namespace

// "raid spawn <ten fields>" (Request::raid 1, the fields in Request::text) and "raid drop" (2). Returns the log line.
std::string ask_raid(const sbo::Request &request) {
  std::lock_guard<std::mutex> lock(raid_m);
  raid_sync();
  if (request.raid == 2) {
    raid_core.drop();
    raid_wants = true;
    return std::string("raid drop: ") + raids::state_word(raid_core.state());
  }
  raids::Spawn s;
  if (!raids::parse_spawn(request.text, s))
    return "raid spawn: refused, a field is out of bounds";
  if (!raid_core.ask_spawn(s, raid_epoch))
    return std::string("raid spawn: refused while ") + raids::state_word(raid_core.state());
  raid_wants = true;
  return "raid spawn: asked, char " + std::to_string(s.char_id) + " tier " + std::to_string(s.tier);
}

// sbo-status.txt's raid line (world/raids/raid.h's status_line), then ch=<hex>,<hex>: each boss's ASBCharacter from
// raid_game.inc's raid_look (0 with none), for world/raids/zones/paint.lua; off after sbo off and off the pinned build.
// Each worker pass asks for it, so raid_look's lines go to the log here.
std::string raid_status() {
  std::vector<std::string> lines;
  {
    std::lock_guard<std::mutex> lock(raid_said_m);
    lines.swap(raid_said);
  }
  for (const std::string &line : lines)
    say(line);
  std::lock_guard<std::mutex> lock(raid_m);
  raid_sync();
  char ch[48];
  std::snprintf(ch, sizeof ch, " ch=%llx,%llx", static_cast<unsigned long long>(raid_character[0].load()),
                static_cast<unsigned long long>(raid_character[1].load()));
  return raid_core.status_line() + ch + " latch=" + raid_beat.why();
}

} // namespace sbo::pose
