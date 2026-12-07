// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online flow's title stage (online/entry/title.h): the game calls of sbo_title_loading_quiet,
// sbo_title_loading_lift, sbo_title_studio_enter, sbo_title_studio_leave, sbo_title_studio_state, sbo_title_memory,
// sbo_title_fade and sbo_tick's title pass, on the game thread, behind the title's own fault latch.

namespace sbo::pose {
namespace {
using TitleTag = uint64_t *(*)(uint64_t *out); // title::kStudioTagName, FUN_141fcfc70.
using TitleScanWorld = int32_t (*)(uintptr_t world, void *array); // title::kScanWorld, FUN_14231d150.
using TitleFree = void (*)(void *);                              // title::kFree, FMemory::Free.
using TitleStudioCall = void (*)(uintptr_t studio);              // title::kEnter, title::kExit.
using TitleHlod = void (*)(uint8_t value, int32_t priority);     // title::kHlod.
using TitleScan = void (*)(uintptr_t object, int32_t mode, bool on, bool flag, float time); // title::kScan.
using TitleRegistry = uintptr_t (*)();                           // title::kRegistry.
using TitleWeakGet = uintptr_t (*)(const void *weak);            // title::kWeakGet.
using TitlePlayer = uintptr_t (*)();                             // title::kPlayer.
sbo::title::Stage title_stage; // The game thread's only.
sbo::title::Quiet title_quiet; // Likewise.
std::atomic<bool> title_faulted{false};
std::atomic<uint32_t> title_repairs{0};
std::atomic<uint64_t> title_fault_code{0}, title_fault_address{0}, title_fault_rva{0};
// sbo_title_memory's last read for the worker's line: its number (0: none yet), working set and private bytes in MB.
std::atomic<uint32_t> title_memory_seq{0}, title_memory_ws{0}, title_memory_private{0};
// sbo_title_fade's last line for the worker: its number (0: none yet) and its text under title_fade_m.
std::atomic<uint32_t> title_fade_seq{0};
std::mutex title_fade_m;
std::string title_fade_text;
uint64_t title_next_ms = 0;
struct TitleArray {
  uintptr_t *data = nullptr;
  int32_t num = 0, max = 0;
};
struct TitleGame {
  uintptr_t world() { return at<uintptr_t>(base + (sbo::title::kWorld - game::kImageBase)); }
  // The studio of the tag in the world, through SB's own scan, the array freed as the registry's scan frees it.
  // Every title fact is named with sbo::title:: here: under a using-directive, sbo::pose's own names stand in for
  // title's (its kController did, see title.h's widget_count_at).
  uintptr_t studio() {
    const uintptr_t w = world();
    if (!game::plausible(w))
      return 0;
    uint64_t tag = 0;
    game_function<TitleTag>(sbo::title::kStudioTagName)(&tag);
    if (!tag)
      return 0;
    TitleArray list;
    game_function<TitleScanWorld>(sbo::title::kScanWorld)(w, &list);
    uintptr_t found = 0;
    for (int32_t i = 0; i < list.num && !found; ++i)
      if (game::plausible(list.data[i]) && at<uint64_t>(list.data[i] + sbo::title::kStudioTag) == tag)
        found = list.data[i];
    if (list.data)
      game_function<TitleFree>(sbo::title::kFree)(list.data);
    return found;
  }
  sbo::title::Studio look() {
    const uintptr_t s = studio();
    if (!s)
      return {};
    return {true, at<int32_t>(s + sbo::title::kState), at<int32_t>(s + sbo::title::kRemain)};
  }
  void enter() {
    if (const uintptr_t s = studio())
      game_function<TitleStudioCall>(sbo::title::kEnter)(s);
  }
  void exit() {
    if (const uintptr_t s = studio())
      game_function<TitleStudioCall>(sbo::title::kExit)(s);
  }
  void hlod() { game_function<TitleHlod>(sbo::title::kHlod)(1, 0); }
  // The finalizer's count-out (characters/stage_game.inc's scan): the registry owner and its object, each skipped
  // when null as SB does.
  void scan() {
    const uintptr_t one = game_function<TitleRegistry>(sbo::title::kRegistry)();
    const uintptr_t owner = game::plausible(one) ? at<uintptr_t>(one + sbo::title::kOwner) : 0;
    const uintptr_t object = game::plausible(owner) ? at<uintptr_t>(owner + sbo::title::kScanOwner) : 0;
    if (game::plausible(object))
      game_function<TitleScan>(sbo::title::kScan)(object, sbo::title::kScanMode, false, false, 0.0f);
  }
  // The UI manager from its global, or 0 when the global is not set or its object is not the UI manager (its vtable).
  uintptr_t ui() {
    const uintptr_t m = at<uintptr_t>(base + (sbo::title::kUiManager - game::kImageBase));
    if (!game::plausible(m) || at<uintptr_t>(m) != base + (sbo::title::kUiManagerVtable - game::kImageBase))
      return 0;
    return m;
  }
  // The widget of black guid through the loading controller, or 0.
  uintptr_t widget(const sbo::title::Guid &guid) {
    const uintptr_t m = ui();
    if (!m)
      return 0;
    const int32_t count = at<int32_t>(sbo::title::widget_count_at(m));
    const uintptr_t elements = at<uintptr_t>(sbo::title::widgets_at(m));
    if (count <= 0 || !game::plausible(elements))
      return 0;
    const int i = sbo::title::widget_of(reinterpret_cast<const uint8_t *>(elements), count, guid);
    if (i < 0)
      return 0;
    const uintptr_t w = game_function<TitleWeakGet>(sbo::title::kWeakGet)(reinterpret_cast<const void *>(
        elements + size_t(i) * sbo::title::kWidgetEntry + sbo::title::kWidgetWeak));
    return game::plausible(w) ? w : 0;
  }
  // The auto list's tag-kLoad blacks: their count, -1 when the list does not read, -2 without a UI manager.
  int loads(sbo::title::Guid *out, int max) {
    const uintptr_t m = ui();
    if (!m)
      return -2;
    const int32_t n = at<int32_t>(sbo::title::auto_count_at(m));
    const uintptr_t list = at<uintptr_t>(sbo::title::auto_list_at(m));
    if (n > 0 && !game::plausible(list))
      return -1;
    return sbo::title::loads(reinterpret_cast<const uint8_t *>(list), n, out, max);
  }
};
enum class TitleOp : uint8_t { quiet, lift, enter, leave, state, memory, fade, tick };
// The camera manager's fades and the world settings' env state read into one line for the worker: on; missing
// without a controller or camera manager; busy while the worker copies the last line (this read is dropped, never
// waited for).
sbo::title::Answer title_fade_run() {
  using sbo::title::Answer;
  const uintptr_t pc = game_function<TitlePlayer>(sbo::title::kPlayer)();
  const uintptr_t pcm = game::plausible(pc) ? at<uintptr_t>(pc + sbo::title::kCamera) : 0;
  if (!game::plausible(pcm))
    return Answer::missing;
  const int32_t n = at<int32_t>(pcm + sbo::title::kFadeCount);
  const uintptr_t list = at<uintptr_t>(pcm + sbo::title::kFades);
  const uint8_t *entries = game::plausible(list) ? reinterpret_cast<const uint8_t *>(list) : nullptr;
  std::string line = sbo::title::fade_line(reinterpret_cast<const uint8_t *>(pcm), entries, n);
  const uintptr_t world = TitleGame{}.world();
  const uintptr_t level = game::plausible(world) ? at<uintptr_t>(world + sbo::title::kLevel) : 0;
  const uintptr_t ws = game::plausible(level) ? at<uintptr_t>(level + sbo::title::kSettings) : 0;
  line += sbo::title::env_line(game::plausible(ws) ? reinterpret_cast<const uint8_t *>(ws) : nullptr);
  if (!title_fade_m.try_lock())
    return Answer::busy;
  title_fade_text.swap(line);
  title_fade_m.unlock();
  ++title_fade_seq;
  return Answer::on;
}
// Each black's widget with game tips: its count kept, then 0 (TextBlock_Tip keeps Lua's line). on when one widget or
// more is quiet, missing when none is.
sbo::title::Answer title_quiet_run(TitleGame &g) {
  using sbo::title::Answer, sbo::title::Guid, sbo::title::Quiet;
  Guid blacks[Quiet::kMax];
  const int n = g.loads(blacks, Quiet::kMax);
  bool any = false;
  for (int i = 0; i < n; ++i) {
    if (title_quiet.find(blacks[i]) >= 0) {
      any = true;
      continue;
    }
    const uintptr_t w = g.widget(blacks[i]);
    if (!w)
      continue;
    const int32_t tips = at<int32_t>(w + sbo::title::kTipCount);
    if (!title_quiet.keep(blacks[i], tips))
      continue;
    const int32_t zero = 0;
    std::memcpy(reinterpret_cast<void *>(w + sbo::title::kTipCount), &zero, sizeof zero);
    any = true;
  }
  return any ? Answer::on : Answer::missing;
}
// The kept tip counts back on the widgets still there, then every tag-kLoad black ends at SB's next tick.
sbo::title::Answer title_lift_run(TitleGame &g) {
  using sbo::title::Answer;
  for (int i = 0; i < title_quiet.n; ++i)
    if (const uintptr_t w = g.widget(title_quiet.guid[i]))
      std::memcpy(reinterpret_cast<void *>(w + sbo::title::kTipCount), &title_quiet.count[i], sizeof(int32_t));
  title_quiet.clear();
  const uintptr_t m = g.ui();
  if (!m)
    return Answer::idle;
  const int32_t n = at<int32_t>(sbo::title::auto_count_at(m));
  const uintptr_t list = at<uintptr_t>(sbo::title::auto_list_at(m));
  if (n > 0 && !game::plausible(list))
    return Answer::idle;
  return sbo::title::lift(reinterpret_cast<uint8_t *>(list), n) > 0 ? Answer::on : Answer::idle;
}
// Out of line: the guard's __try catches a fault only in a function it calls.
__declspec(noinline) sbo::title::Answer title_run(TitleOp op) {
  TitleGame g;
  sbo::title::Answer answer = sbo::title::Answer::idle;
  switch (op) {
  case TitleOp::quiet: answer = title_quiet_run(g); break;
  case TitleOp::lift: answer = title_lift_run(g); break;
  case TitleOp::enter: answer = title_stage.enter(g, blocked); break;
  case TitleOp::leave: answer = title_stage.leave(g); break;
  case TitleOp::state: answer = title_stage.state(g); break;
  case TitleOp::tick: title_stage.tick(g, blocked); break;
  case TitleOp::fade: answer = title_fade_run(); break;
  case TitleOp::memory: {
    PROCESS_MEMORY_COUNTERS_EX use{};
    if (K32GetProcessMemoryInfo(GetCurrentProcess(), reinterpret_cast<PROCESS_MEMORY_COUNTERS *>(&use), sizeof use)) {
      title_memory_ws = uint32_t(use.WorkingSetSize >> 20), title_memory_private = uint32_t(use.PrivateUsage >> 20);
      ++title_memory_seq;
      answer = sbo::title::Answer::on;
    }
    break;
  }
  }
  title_repairs = title_stage.repairs();
  return answer;
}
// Each call under the title's latch: the first fault turns it off for the run.
sbo::title::Answer title_call(TitleOp op) {
  if (title_faulted)
    return sbo::title::Answer::off;
  sbo::title::Answer answer = sbo::title::Answer::off;
  __try {
    answer = title_run(op);
  } __except (fault_filter(GetExceptionInformation(), title_fault_code, title_fault_rva, title_fault_address)) {
    title_faulted = true;
  }
  if (title_faulted)
    title_stage.fault();
  return title_faulted ? sbo::title::Answer::off : answer;
}
bool title_holding() { return title_stage.holding(); }
// sbo_tick's pass, each kTickMs while the title stage is entered: the repair after a map change; after sbo off the
// exit once the view switch is done.
void title_tick() {
  if (!title_stage.holding())
    return;
  const uint64_t now = GetTickCount64();
  if (now < title_next_ms)
    return;
  title_next_ms = now + sbo::title::kTickMs;
  title_call(TitleOp::tick);
}
} // namespace
} // namespace sbo::pose
