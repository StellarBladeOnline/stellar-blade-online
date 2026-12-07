// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The Online flow's loading screen (online/entry/title.h): the game calls of sbo_title_loading_quiet and
// sbo_title_loading_lift, on the game thread, behind the title's own fault latch.

namespace sbo::pose {
namespace {
using TitleWeakGet = uintptr_t (*)(const void *weak); // title::kWeakGet.
sbo::title::Quiet title_quiet; // The game thread's only.
std::atomic<bool> title_faulted{false};
std::atomic<uint64_t> title_fault_code{0}, title_fault_address{0}, title_fault_rva{0};
// Every title fact is named with sbo::title:: here: under a using-directive, sbo::pose's own names stand in for
// title's (its kController did, see title.h's widget_count_at).
struct TitleGame {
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
enum class TitleOp : uint8_t { quiet, lift };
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
  return op == TitleOp::quiet ? title_quiet_run(g) : title_lift_run(g);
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
  return title_faulted ? sbo::title::Answer::off : answer;
}
} // namespace
} // namespace sbo::pose
