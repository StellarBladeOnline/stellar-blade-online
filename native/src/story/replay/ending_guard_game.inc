// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The guard on SB's ending data (ending_guard.h): four detours written the way of the StellarBladeSetting guard
// (glue/tick/setting_guard_game.inc: its GuardPoint, guard_point and install lines). They go in once on the pinned
// build, at a frame where SB's logic task is not running. They stay for the run, after sbo off too: the game keeps the
// save name then. A detour reads one atomic and no memory of SB's, so it adds no fault and may run on any thread.
// The slot of SB's ending screen is swapped in the same frame and stays too. Its hook and the hold run on the game
// thread under finale_exit's latch: after a fault SB's own way out runs for the rest of the run.

namespace sbo::pose {
namespace {
std::atomic<bool> finale_online{false}; // ending_guard.h's holds(), the worker's.
GuardPoint finale_write{}, finale_scan{}, finale_notice{}, finale_book{};
GuardPoint finale_exit{};             // The ending screen's slot: held counts the title returns skipped.
std::atomic<uint64_t> finale_at{0};   // When the hold began (GetTickCount64), 0 for none.
std::atomic<bool> finale_left{false}; // The hold ended in SB's return to the title, for the log.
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
// kFinishSlot's hook. SB calls it once for a screen it closed.
void finale_exit_hook(void *screen) {
  using Finish = void (*)(void *);
  if (finale_at)
    return;
  if (blocked || finale_exit.point.off || !finale_skips(finale_exit)) {
    game_function<Finish>(ending_guard::kFinish)(screen);
    return;
  }
  __try {
    game_function<Finish>(ending_guard::kFinishDown)(screen);
  } __except (fault_filter(GetExceptionInformation(), finale_exit.code, finale_exit.rva, finale_exit.address)) {
    finale_exit.point.faulted = true, finale_exit.point.off = true; // The hold leaves in the next frame.
  }
  finale_at = GetTickCount64();
}
__declspec(noinline) void finale_hold_body() {
  namespace e = ending_guard;
  const uintptr_t client = at<uintptr_t>(base + (travel::kClientAt - game::kImageBase));
  if (!game::plausible(client))
    return;
  const e::Held what = e::held(finale_at, GetTickCount64(), at<int32_t>(client + travel::kFlow),
                               at<uint8_t>(client + slot::kReloading) != 0, blocked || finale_exit.point.off);
  if (what == e::Held::wait)
    return;
  finale_at = 0;
  if (what == e::Held::leave) {
    finale_left = true;
    game_function<void (*)(void *)>(e::kFinishLeave)(reinterpret_cast<void *>(client));
  }
}
} // namespace

// Each frame while an ending screen is held, after sbo off too.
void finale_hold_tick() {
  __try {
    finale_hold_body();
  } __except (fault_filter(GetExceptionInformation(), finale_exit.code, finale_exit.rva, finale_exit.address)) {
    finale_exit.point.faulted = true, finale_exit.point.off = true;
    finale_at = 0;
  }
}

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
  uint64_t was = 0;
  const uint64_t sb = base + (e::kFinish - game::kImageBase);
  finale_exit.install = !swap_slot(e::kFinishSlot, sb, reinterpret_cast<uint64_t>(&finale_exit_hook), was)
                            ? guard::Install::write
                        : was == sb ? guard::Install::on
                                    : guard::Install::bytes;
  finale_done = true;
}

bool ending_held() { return finale_at != 0; }

bool ending_guard_on() {
  for (const GuardPoint *g : {&finale_write, &finale_scan, &finale_notice, &finale_book, &finale_exit})
    if (!ending_guard::guards(g->install, g->point.off))
      return false;
  return true;
}

void ending_guard_name(slot::Saves now, bool written, bool listing) {
  finale_online = ending_guard::holds(finale_online, now, written, listing);
}

std::vector<std::string> ending_guard_pass() {
  static bool said = false;
  static const std::pair<GuardPoint *, const char *> points[] = {{&finale_write, "ending write"},
                                                                 {&finale_scan, "Boss Challenge scan"},
                                                                 {&finale_notice, "New Game+ notice"},
                                                                 {&finale_book, "art book check"},
                                                                 {&finale_exit, "title return after the ending"}};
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
  if (finale_left.exchange(false))
    lines.push_back("ending guard: the way home did not come: SB's return to the title started");
  if (finale_exit.point.faulted && !std::exchange(finale_exit.said_off, true)) {
    char text[300];
    std::snprintf(text, sizeof text,
                  "ending guard: fault 0x%08llx in %s reading 0x%llx: SB's own way out of the ending for this run",
                  static_cast<unsigned long long>(finale_exit.code.load()), fault_where(finale_exit.rva).c_str(),
                  static_cast<unsigned long long>(finale_exit.address.load()));
    lines.push_back(text);
  }
  return lines;
}

} // namespace sbo::pose
