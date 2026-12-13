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
std::string raid_warm_first; // The worker's: the last raid warm's first path, for the status line.
} // namespace

// "raid spawn <ten fields>" (Request::raid 1, the fields in Request::text), "raid drop" (2) and "raid warm" (3, its
// words in Request::text), which the game thread takes (raid_game.inc's raid_warm_step). Returns the log line.
std::string ask_raid(const sbo::Request &request) {
  if (request.raid == 3) {
    std::vector<std::string> paths;
    if (!raids::parse_warm(request.text, paths))
      return "raid warm: refused, not off or 1 to " + std::to_string(raids::kMaxWarm) + " object paths";
    const bool off = blocked || !game_pinned || raid_faulted || raid_warm_faulted; // No game thread takes it.
    std::lock_guard<std::mutex> lock(raid_warm_m);
    raid_warm_first = paths.empty() ? "" : paths[0];
    raid_warm_state = paths.empty() ? raids::Warm::none : off ? raids::Warm::failed : raids::Warm::loading;
    raid_warm_ask = std::move(paths);
    raid_warm_new = true;
    return off ? "raid warm: refused, the native part is off" : "raid warm: " + request.text;
  }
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
// Each worker pass asks for it, so raid_look's lines go to the log here. Then raid.h's warm_line on a line of its own:
// zones/flow.lua takes any change of the raid line for the answer to its spawn.
std::string raid_status() {
  std::vector<std::string> lines;
  {
    std::lock_guard<std::mutex> lock(raid_said_m);
    lines.swap(raid_said);
  }
  for (const std::string &line : lines)
    say(line);
  raids::Warm warm;
  {
    std::lock_guard<std::mutex> lock(raid_warm_m);
    warm = raid_warm_state;
  }
  std::lock_guard<std::mutex> lock(raid_m);
  raid_sync();
  char ch[48];
  std::snprintf(ch, sizeof ch, " ch=%llx,%llx", static_cast<unsigned long long>(raid_character[0].load()),
                static_cast<unsigned long long>(raid_character[1].load()));
  return raid_core.status_line() + ch + " latch=" + raid_beat.why() + "\n" +
         raids::warm_line(warm, raid_warm_first);
}

} // namespace sbo::pose
