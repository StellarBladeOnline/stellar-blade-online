// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The worker's side of the replay save's quest: its word for the game thread, its log lines and its status fields. The
// files are ask.h's, from glue/steam.cpp.

namespace sbo::pose {

void replay_allow(bool loaded, bool session) {
  replay_session = session;
  replay_allowed = loaded ? GetTickCount64() : 0;
}

bool replay_read() { return replay_faulted || (replay_word & kReplayRead); }

int replay_quests() {
  const uint32_t word = replay_word;
  if (replay_faulted)
    return -1;
  if (word & kReplayRead)
    return 1;
  return replay::Quest(word & 0xff) == replay::Quest::other ? 0 : -1;
}

std::vector<std::string> replay_pass() {
  static uint32_t said = 0;
  static bool told = false;
  std::vector<std::string> lines;
  if (replay_faulted && !std::exchange(told, true)) {
    char text[300];
    std::snprintf(text, sizeof text,
                  "replay save fault 0x%08llx in %s reading 0x%llx: its quest is not asked for until the game restarts",
                  static_cast<unsigned long long>(replay_fault_code.load()), fault_where(replay_fault_rva).c_str(),
                  static_cast<unsigned long long>(replay_fault_address.load()));
    lines.push_back(text);
  }
  const uint32_t word = replay_word & ~kReplayRead;
  if (word != said) {
    said = word;
    const replay::Start *const start = replay::start_of(replay::mission_in_play); // Null once it is not in play.
    lines.push_back("replay save: " +
                    (start ? "mission " + std::to_string(start->mission) + ", quest " + std::to_string(start->quest)
                           : std::string("quest")) +
                    " " + replay::kQuestWords[word & 0xff] + ", asks " + std::to_string(word >> 8));
  }
  return lines;
}

std::string replay_status() {
  const uint32_t word = replay_word & ~kReplayRead;
  return std::string("quest=") + (replay_faulted ? "fault" : blocked ? "off" : replay::kQuestWords[word & 0xff]) +
         " asks=" + std::to_string(word >> 8);
}

} // namespace sbo::pose
