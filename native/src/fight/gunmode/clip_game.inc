// The way to our EVE (gun_is_eve, gun_eve) is this module's copy of eve/anim_game.inc's.
// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The clips EVE plays now (fight/gunmode/clip.h) for sbo_gun_clip, on the game thread (Lua calls the export there),
// behind this part's SEH latch. Each text finds EVE anew from the player controller, so a map change reads '-' while she
// is gone. A cutscene or photo mode changes nothing (a plain read). After sbo off or the part's fault the export
// answers off before any read. Nothing is written to the game.

namespace sbo::pose {
namespace {
std::atomic<bool> gun_clip_faulted{false}; // The latch: off for the run after a fault of the reads.
std::atomic<uint64_t> gun_clip_fault_code{0}, gun_clip_fault_rva{0}, gun_clip_fault_address{0};
sbo::gun_clip::Stream gun_clip_stream; // Game thread only.

bool gun_is_eve(uint64_t object) {
  uint64_t cls = 0;
  return anim_read(base + (pilot::kCharacterClassAt - game::kImageBase), &cls, sizeof cls) &&
         pilot::is_a(anim_read, object, cls);
}
uint64_t gun_eve() {
  int32_t index = 0, serial = 0;
  return anim::eve(anim_read, anim_live, gun_is_eve, game_function<Controller>(kController)(), index, serial);
}
// Out of line with plain values in and out: the __try below catches a fault only in a function it calls.
__declspec(noinline) size_t gun_clip_body(char *out, size_t cap) {
  const auto read = [](uint64_t at, void *to, size_t size) {
    std::memcpy(to, reinterpret_cast<const void *>(at), size);
    return true;
  };
  return sbo::gun_clip::text(read, gun_eve(), base + (pilot::kNamePool - game::kImageBase), out, cap);
}
size_t gun_clip_fill(char *out, size_t cap) {
  size_t n = 0;
  __try {
    n = gun_clip_body(out, cap);
  } __except (fault_filter(GetExceptionInformation(), gun_clip_fault_code, gun_clip_fault_rva,
                           gun_clip_fault_address)) {
    gun_clip_faulted = true;
    n = 0;
  }
  return n;
}
// sbo_gun_clip's answer: the stream's, 0 off.
int gun_clip_next(uint64_t now) {
  if (gun_clip_faulted)
    return 0;
  const int r = gun_clip_stream.next(now, gun_clip_fill);
  return gun_clip_faulted ? 0 : r;
}
} // namespace
} // namespace sbo::pose
