// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online flow's loading screen (online/entry/title.h) on the build machine: the tag-Load blacks of a fake auto list
// (their FGuids, their lift), a widget found by FGuid among the loading controller's elements, the kept tip counts;
// the UI manager read at title.h's offsets inside its 0x588 bytes, never at a name of the glue's namespace.
#include "online/entry/title.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <vector>

using namespace sbo::title;

namespace {
void black(std::vector<uint8_t> &list, int i, const Guid &g, uint8_t tag, float life) {
  uint8_t *e = list.data() + size_t(i) * kEntry;
  std::memcpy(e, &g, sizeof g);
  std::memcpy(e + kLife, &life, sizeof life);
  e[kTag] = tag;
}
float life_of(const std::vector<uint8_t> &list, int i) {
  float f;
  std::memcpy(&f, list.data() + size_t(i) * kEntry + kLife, sizeof f);
  return f;
}

void test_blacks() {
  std::vector<uint8_t> list(3 * kEntry, 0);
  black(list, 0, {1, 2, 3, 4}, kLoad, 30.0f);
  black(list, 1, {5, 6, 7, 8}, 0, 30.0f); // SB's own black, tag None: never ours.
  black(list, 2, {9, 9, 9, 9}, kLoad, 30.0f);
  Guid out[4];
  assert(loads(list.data(), 3, out, 4) == 2);
  assert((out[0] == Guid{1, 2, 3, 4}) && (out[1] == Guid{9, 9, 9, 9}));
  assert(loads(list.data(), 3, out, 1) == 1);
  assert(loads(list.data(), -1, out, 4) == -1 && loads(list.data(), kMaxEntries + 1, out, 4) == -1);
  assert(lift(list.data(), 3) == 2);
  assert(life_of(list, 0) == 0.0f && life_of(list, 1) == 30.0f && life_of(list, 2) == 0.0f);
  assert(lift(list.data(), kMaxEntries + 1) == -1);
}

void test_widgets() {
  std::vector<uint8_t> elements(3 * kWidgetEntry, 0);
  const Guid a{1, 2, 3, 4}, b{5, 6, 7, 8};
  std::memcpy(elements.data() + kWidgetEntry, &a, sizeof a);
  std::memcpy(elements.data() + 2 * kWidgetEntry, &b, sizeof b);
  assert(widget_of(elements.data(), 3, a) == 1 && widget_of(elements.data(), 3, b) == 2);
  assert(widget_of(elements.data(), 3, Guid{7, 7, 7, 7}) == -1);
  assert(widget_of(elements.data(), 2, b) == -1); // Past the count: not read.
  assert(widget_of(elements.data(), kMaxWidgets + 1, a) == -1);
  Quiet q;
  assert(q.keep(a, 12) && !q.keep(a, 0)); // A black's count is kept once: the second would keep our 0.
  assert(q.find(a) == 0 && q.count[0] == 12 && q.find(b) == -1);
  for (uint32_t i = 0; i < Quiet::kMax - 1; ++i)
    assert(q.keep(Guid{i + 100, 0, 0, 0}, 1));
  assert(!q.keep(b, 1)); // Full.
  q.clear();
  assert(q.n == 0 && q.find(a) == -1);
}

} // namespace

// The glue's namespace has a kController of its own (the photo pause's controller getter): the UI manager's reads
// must keep title.h's offsets there. The fault of 0xc0000005 at m + 0x142321f00 came from that name.
namespace sbo::pose_like {
constexpr uint64_t kController = 0x142321ee0;
void test_manager_reads() {
  const uintptr_t m = 0x354b3400;
  assert(kController == 0x142321ee0);
  assert(sbo::title::auto_list_at(m) == m + 0x3b0 && sbo::title::auto_count_at(m) == m + 0x3b8);
  assert(sbo::title::widgets_at(m) == m + 0x2b0 && sbo::title::widget_count_at(m) == m + 0x2b8);
  for (const uintptr_t at : {sbo::title::auto_list_at(m), sbo::title::auto_count_at(m), sbo::title::widgets_at(m),
                             sbo::title::widget_count_at(m)})
    assert(at >= m && at + sizeof(int32_t) <= m + sbo::title::kUiManagerSize);
}
} // namespace sbo::pose_like

int main() {
  test_blacks();
  test_widgets();
  sbo::pose_like::test_manager_reads();
  std::puts("title_test: ok");
  return 0;
}
