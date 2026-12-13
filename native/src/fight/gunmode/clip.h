// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The clips EVE plays now, by name, for gun mode (fight/gunmode/mode.lua shows her sword through a sword move). SB
// plays them by ASBCharacter::PlayCustomAnim in her custom animation slots, never as a montage (game/anim.h). Read
// only. The text Lua gets: the clip name of each slot that plays, joined by a space ('P_Eve_Sword_Normal_LinkAttack1'),
// or '-' when none plays, when there is no EVE and when a name does not read. The offsets are for Stellar Blade's Steam
// build 26123051. This part has no Windows call; tests/native/fight/gunmode/clip_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>

#include "game/anim.h"   // kSlots, kSlotCount, kSlotWeight, kSlotPlaying, kSlotName
#include "game/memory.h" // plausible
#include "game/pilot.h"  // fname

namespace sbo::gun_clip {

constexpr size_t kStride = 0x70; // One slot: PlayCustomAnim 0x1420b2d70 and StopCustomAnim 0x1420b23f0 index by it.
constexpr int32_t kMaxSlots = 8; // Slots read at most.

// The text (see the header) of character ch (0: none) into out (cap bytes, NUL-terminated); its length. pool: the
// FNamePool in the running image.
template <class Read> size_t text(Read &&read, uint64_t ch, uint64_t pool, char *out, size_t cap) {
  size_t len = 0;
  int32_t count = 0;
  uint64_t slots = 0;
  if (ch && read(ch + anim::kSlotCount, &count, sizeof count) && read(ch + anim::kSlots, &slots, sizeof slots) &&
      game::plausible(slots))
    for (int32_t k = 0; k < count && k < kMaxSlots; ++k) {
      const uint64_t slot = slots + uint64_t(k) * kStride;
      uint8_t playing = 0;
      uint32_t name[2] = {}; // The FName: its comparison index and number.
      char one[128];
      size_t n = 0;
      if (!read(slot + anim::kSlotPlaying, &playing, sizeof playing) || !playing ||
          !read(slot + anim::kSlotName, name, sizeof name) ||
          !pilot::fname(read, pool, name[0], name[1], one, sizeof one, n) || len + 1 + n + 1 > cap)
        continue;
      if (len)
        out[len++] = ' ';
      std::memcpy(out + len, one, n);
      len += n;
    }
  if (!len && cap > 1)
    out[len++] = '-';
  if (cap)
    out[len] = 0;
  return len;
}

// One character a call (sbo_gun_clip's result count, fight/gunmode/clip.lua). At a text's start it is read. 1: the same
// as the last text. Else the new text: 1 + the next character (2 to 128) a call, then 1 at its end. Lua asks each frame
// while the rifle is out: after kGapMs without a call the text is given whole again, for a new Lua load.
struct Stream {
  static constexpr uint64_t kGapMs = 250;
  char buf[512] = {}, last[512] = {};
  size_t len = 0, at = 0;
  uint64_t asked = 0;
  bool open = false, known = false;
  // fill(buf, cap) -> length.
  template <class Fill> int next(uint64_t now, Fill &&fill) {
    const bool fresh = !known || now - asked > kGapMs;
    asked = now;
    if (!open || fresh) {
      len = fill(buf, sizeof buf);
      at = 0;
      open = false;
      if (!fresh && !std::strcmp(buf, last))
        return 1;
      std::memcpy(last, buf, sizeof last);
      open = known = true;
    }
    if (at < len)
      return 1 + int(uint8_t(buf[at++]) & 0x7f);
    open = false;
    return 1;
  }
};

} // namespace sbo::gun_clip
