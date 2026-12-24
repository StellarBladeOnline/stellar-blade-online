// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The guard on SB's ending data (ending_guard.h): four detours written the way of the StellarBladeSetting guard
// (glue/tick/setting_guard_game.inc: its GuardPoint, guard_point and install lines). They go in once on the pinned
// build, at a frame where SB's logic task is not running. They stay for the run, after sbo off too: the game keeps the
// save name then. A detour reads one atomic and no memory of SB's, so it adds no fault and may run on any thread.

namespace sbo::pose {
namespace {
std::atomic<bool> finale_online{false}; // ending_guard.h's holds(), the worker's.
GuardPoint finale_write{}, finale_scan{}, finale_notice{}, finale_book{};
std::atomic<bool> finale_done{false}; // Every point written or refused.

// true when SB's call is skipped.
bool finale_skips(GuardPoint &g) {
  if (!finale_online)
    return false;
  ++g.point.held;
  return true;
}
void finale_write_detour(void *client, uint32_t id) {
  if (!finale_skips(finale_write))
    reinterpret_cast<void (*)(void *, uint32_t)>(finale_write.tramp)(client, id);
}
void finale_scan_detour(void *block) {
  if (!finale_skips(finale_scan))
    reinterpret_cast<void (*)(void *)>(finale_scan.tramp)(block);
}
uint8_t finale_notice_detour(void *client) {
  return finale_skips(finale_notice) ? 0 : reinterpret_cast<uint8_t (*)(void *)>(finale_notice.tramp)(client);
}
uint8_t finale_book_detour(void *client) {
  return finale_skips(finale_book) ? 0 : reinterpret_cast<uint8_t (*)(void *)>(finale_book.tramp)(client);
}
} // namespace

// Each frame on the pinned build until every point is written or refused, after sbo off too.
void finale_install() {
  namespace e = ending_guard;
  if (at<uint32_t>(base + (guard::kLogicThread - game::kImageBase)))
    return; // SB's logic task runs now: the next frame.
  guard_point(finale_write, e::kEndingWrite, e::kEndingWriteResume, e::kEndingWritePrologue,
              reinterpret_cast<uintptr_t>(&finale_write_detour));
  guard_point(finale_scan, e::kUnlockScan, e::kUnlockScanResume, e::kUnlockScanPrologue,
              reinterpret_cast<uintptr_t>(&finale_scan_detour));
  guard_point(finale_notice, e::kPlusNotice, e::kPlusNoticeResume, e::kPlusNoticePrologue,
              reinterpret_cast<uintptr_t>(&finale_notice_detour));
  guard_point(finale_book, e::kArtBook, e::kArtBookResume, e::kArtBookPrologue,
              reinterpret_cast<uintptr_t>(&finale_book_detour));
  finale_done = true;
}

void ending_guard_name(slot::Saves now, bool written) {
  finale_online = ending_guard::holds(finale_online, now, written);
}

std::vector<std::string> ending_guard_pass() {
  static bool said = false;
  static const std::pair<GuardPoint *, const char *> points[] = {{&finale_write, "ending write"},
                                                                 {&finale_scan, "Boss Challenge scan"},
                                                                 {&finale_notice, "New Game+ notice"},
                                                                 {&finale_book, "art book check"}};
  std::vector<std::string> lines;
  if (!finale_done)
    return lines;
  if (!std::exchange(said, true)) {
    std::string line = "ending guard:";
    for (const auto &[g, name] : points)
      line += std::string(g == &finale_write ? " " : ", ") + name + " " + guard::install_text(g->install);
    lines.push_back(line);
  }
  for (const auto &[g, name] : points)
    if (const uint32_t held = g->point.held; held != g->said_held) {
      g->said_held = held;
      lines.push_back(std::string("ending guard: SB's ") + name + " skipped (Online save), " + std::to_string(held) +
                      " this run");
    }
  return lines;
}

} // namespace sbo::pose
