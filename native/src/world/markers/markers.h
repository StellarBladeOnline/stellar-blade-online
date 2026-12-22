// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SBO's targets in SB's own list of quest targets (world.markers), so SB draws them: the marker over the place with its
// metres, and the mark on the compass, by SB's own rules. No Windows types.
//
// The list is the quest manager's (game/quests/engine.h's kManagerGlobal): a TArray of 0x84-byte entries at +0x150.
// SB rebuilds it at eight events, the scan among them (FUN_141c624d0), and drops each entry whose second name is no
// objective of a tracked quest. So step() looks each frame and puts back what is missing. The HUD's tracking set
// (FUN_141edc530) is bound to the manager's delegates at +0x180: a call of them makes it read the list again. It shows
// itself after a scan (+0x145) or a tracking update (+0x146), and only then in a zone of type 3 or 5, SBO Xion's
// (FUN_141ee1a90). step() asks for the second when Lua does.
//
// The set keeps its own copy of each entry by its two names. For a name it knows it never reads the place or the type
// again (FUN_141ee0920, 0x141ee0c00 to 0x141ee0c2f). So a target's name is made of its place and type (number()).
//
// Ghidra, build 26123051, 2026-12-21. Nothing of this list is saved: SB writes its custom targets (+0x160) and pins
// (+0x170).
#pragma once

#include <charconv>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

#include "game/memory.h"        // plausible(), kImageBase
#include "game/quests/engine.h" // kManagerGlobal, kLogicThread, kNoneName

namespace sbo::markers {

// SB's add (a target with the same two names is replaced), called with manager +0xd0 and an entry on 16 bytes (it reads
// with MOVAPS); the call of every binding of a delegate; the tracking set's binding (+0x144 = 1, read the list again).
constexpr uint64_t kAdd = 0x141c66f90, kTell = 0x140e4bc70, kRefresh = 0x141edda40;
// The manager: what kAdd takes, the list {data, count, max}, the names of the world and the zone it was built for, the
// delegates {data, count, max}.
constexpr size_t kTracker = 0xd0, kList = 0x150, kWorldName = 0x198, kZoneName = 0x1a0, kBindings = 0x180;
// A delegate's element {binding *, size} and the binding's object and method (FUN_14c109ef0 fills them).
constexpr size_t kElement = 0x10, kObject = 0x18, kMethod = 0x20;
// The tracking set's bytes: read the list again, a scan to show, a tracking update to show, shown, not to be shown.
constexpr size_t kFlags = 0x144, kUpdated = 0x146, kFlagCount = 5;
constexpr int32_t kMaxEntries = 256, kMaxBindings = 64;

constexpr size_t kMaxMarks = 8;
// Our entries' names: None with the kNumbers numbers from kFirst on, which no table row has (number()).
constexpr int32_t kFirst = 77001, kNumbers = int32_t(kMaxMarks) << 24;

// SB's entry. type: 0 the main quest's icon, 1 a side quest's, 2 a request's.
struct alignas(16) Entry {
  int32_t name[2], objective[2];
  float at[3];
  uint32_t guid[4];
  int32_t id;
  int32_t type;
  int32_t marker = 1;    // 1 a target, 2 a portal.
  int32_t tracking = 4;  // 4 a path node: no trace for a wall in front of it.
  int32_t container = 3; // Only 1 makes SB look for a live actor. With 3 it keeps the place written here.
  int32_t state;
  uint32_t valid = 1; // A byte in SB's.
  int32_t rest[9];
  int32_t world[2], zone[2], portal[2];
};
constexpr size_t kEntry = 0x84;
static_assert(offsetof(Entry, at) == 0x10 && offsetof(Entry, id) == 0x2c && offsetof(Entry, type) == 0x30 &&
              offsetof(Entry, container) == 0x3c && offsetof(Entry, valid) == 0x44 &&
              offsetof(Entry, world) == 0x6c && offsetof(Entry, portal) == 0x7c);

struct Mark {
  int32_t type = 0;
  float at[3] = {};
};
using Marks = std::vector<Mark>;
// The name's number of target k: another place or type is another name.
inline int32_t number(size_t k, const Mark &m) {
  uint32_t hash = 2166136261u; // FNV-1a over the words.
  const auto mix = [&hash](uint32_t word) {
    for (int b = 0; b < 4; ++b)
      hash = (hash ^ (word >> 8 * b & 0xff)) * 16777619u;
  };
  mix(uint32_t(m.type));
  for (const float v : m.at)
    mix(uint32_t(int32_t(v)));
  return kFirst + int32_t(((hash >> 24 ^ hash) & 0xffffff) * uint32_t(kMaxMarks) + uint32_t(k));
}

// "<type 0-2>:<x>:<y>:<z>" words with one space between, 1 to kMaxMarks of them, in whole cm.
inline bool parse(std::string_view text, Marks &out) {
  Marks marks;
  const char *p = text.data(), *const end = p + text.size();
  for (;;) {
    int32_t v[4] = {};
    for (size_t i = 0; i < 4; ++i) {
      if (i && (p == end || *p++ != ':'))
        return false;
      const auto [next, error] = std::from_chars(p, end, v[i]);
      if (error != std::errc())
        return false;
      p = next;
    }
    if (marks.size() == kMaxMarks || v[0] < 0 || v[0] > 2)
      return false;
    marks.push_back({v[0], {float(v[1]), float(v[2]), float(v[3])}});
    if (p == end)
      break;
    if (*p++ != ' ')
      return false;
  }
  out = std::move(marks);
  return true;
}

struct Step {
  bool read = false;    // The manager and its list were there.
  int32_t ours = 0;     // Our entries in the list after the step.
  int32_t all = 0;      // Every entry in it.
  bool changed = false; // An entry went in or out, and SB was told.
  bool shown = false;   // The tracking set was asked to show.
  uint32_t set = 0;     // The tracking set's kFlagCount bytes as bits, bit 5 on: found.
};

// One look on the game thread with no logic task in flight. want: the targets, none takes ours out. show: ask the
// tracking set to show, as after a tracking update. Game: read(address, out, n), write(address, in, n),
// move(to, from, n), add(tracker, entry) and tell(delegates).
template <class Game> Step step(Game &g, uint64_t base, const Marks &want, bool show) {
  const auto get = [&g](uint64_t at, auto &out) { return g.read(at, &out, sizeof out); };
  const auto global = [base](uint64_t address) { return base + (address - game::kImageBase); };
  Step s;
  uint64_t manager = 0, data = 0;
  int32_t none = 0, count = 0;
  if (!get(global(quest::kManagerGlobal), manager) || !game::plausible(manager) ||
      !get(global(quest::kNoneName), none) || !get(manager + kList, data) || !get(manager + kList + 8, count) ||
      count < 0 || count > kMaxEntries || (count && !game::plausible(data)))
    return s;
  s.read = true;
  bool have[kMaxMarks] = {};
  for (int32_t i = 0; i < count;) {
    const uint64_t at = data + kEntry * uint64_t(i);
    int32_t name[2] = {};
    if (!get(at, name))
      return {};
    if (name[0] != none || name[1] < kFirst || name[1] - kFirst >= kNumbers) {
      ++i;
      continue;
    }
    const size_t k = size_t(name[1] - kFirst) % kMaxMarks;
    if (k < want.size() && !have[k] && number(k, want[k]) == name[1]) {
      have[k] = true;
      ++i;
      continue;
    }
    // Out as SB takes one out (FUN_141c624d0): the ones after it move down, the count goes down.
    if (const int32_t after = count - i - 1; after > 0)
      g.move(at, at + kEntry, kEntry * size_t(after));
    --count;
    g.write(manager + kList + 8, &count, sizeof count);
    s.changed = true;
  }
  for (size_t k = 0; k < want.size() && k < kMaxMarks; ++k) {
    if (have[k])
      continue;
    Entry e{};
    e.name[0] = e.objective[0] = e.portal[0] = none;
    e.name[1] = e.objective[1] = number(k, want[k]);
    std::memcpy(e.at, want[k].at, sizeof e.at);
    e.type = want[k].type;
    if (!get(manager + kWorldName, e.world) || !get(manager + kZoneName, e.zone))
      return {};
    g.add(manager + kTracker, e);
    s.changed = true;
  }
  if (!get(manager + kList + 8, s.all))
    return {};
  s.ours = int32_t(want.size());
  if (s.changed)
    g.tell(manager + kBindings);
  uint64_t bindings = 0;
  int32_t bound = 0;
  if (!get(manager + kBindings, bindings) || !get(manager + kBindings + 8, bound) || bound < 0 ||
      bound > kMaxBindings || (bound && !game::plausible(bindings)))
    return s;
  for (int32_t i = 0; i < bound; ++i) {
    uint64_t binding = 0, method = 0, object = 0;
    if (!get(bindings + kElement * uint64_t(i), binding) || !game::plausible(binding) ||
        !get(binding + kMethod, method) || method != global(kRefresh) || !get(binding + kObject, object) ||
        !game::plausible(object))
      continue;
    uint8_t flags[kFlagCount] = {};
    if (!get(object + kFlags, flags))
      return s;
    for (size_t b = 0; b < kFlagCount; ++b)
      s.set |= uint32_t(flags[b] != 0) << b;
    s.set |= 1u << kFlagCount;
    if (show) {
      const uint8_t on = 1;
      g.write(object + kUpdated, &on, 1);
      s.shown = true;
    }
  }
  return s;
}

// sbo-status.txt's line: markers=<on, off, build or fault> held=<0 or 1> all=<entries> set=<the flags' digits, or ->.
inline std::string status_line(const char *why, bool held, int32_t all, uint32_t set) {
  std::string line = std::string("markers=") + why + " held=" + (held ? "1" : "0") + " all=" + std::to_string(all) +
                     " set=";
  if (!(set >> kFlagCount & 1))
    return line + "-";
  for (size_t b = 0; b < kFlagCount; ++b)
    line += char('0' + (set >> b & 1));
  return line;
}

} // namespace sbo::markers
