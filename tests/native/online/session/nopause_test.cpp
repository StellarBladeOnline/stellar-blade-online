// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/session/nopause.h: the detour's step (menu adds swallowed in a Coop session, the allowed tags and every remove
// passed), the shadow set, the patch decision and the patch and trampoline bytes.
#include "online/session/nopause.h"

#include <cassert>
#include <cstdio>
#include <cstring>
#include <cwchar>
#include <initializer_list>

using namespace sbo::nopause;

int main() {
  // Fake FNames: StellarCoopFreeze, PhotoMode, LoadingBarrierVolumeBlock, Movie; then GameMenu and ItemEquip.
  const uint64_t freeze = 0x0000000000001234, photo = 0x22, barrier = 0x33, movie = 0x44;
  const uint64_t menu = 0x0000000100000555, equip = 0x666;
  const uint64_t names[4] = {freeze, photo, barrier, movie};

  // A Coop session: a menu's add is swallowed and held; its remove reaches SB and lets go.
  Shadow s;
  assert(step(s, true, menu, true, names, 4) && s.held());
  assert(!step(s, false, menu, true, names, 4) && !s.held());
  // Solo play (no want): every add reaches SB, nothing held.
  assert(!step(s, true, menu, false, names, 4) && !s.held());
  assert(!step(s, true, equip, false, names, 4) && !s.held());
  // The allowed tags pause the world in a Coop session too; None (0) is SB's own and reaches SB.
  for (uint64_t tag : {freeze, photo, barrier, movie, uint64_t(0)})
    assert(!step(s, true, tag, true, names, 4) && !s.held());
  // freeze_name not made yet (0): it matches nothing else, so a menu is still swallowed.
  const uint64_t early[4] = {0, photo, barrier, movie};
  assert(step(s, true, menu, true, early, 4) && s.held());
  s.clear();
  assert(!s.held() && s.size() == 0);
  // A remove always reaches SB, held or not, wanted or not.
  assert(!step(s, false, equip, true, names, 4) && !step(s, false, freeze, false, names, 4));

  // The shadow: deduped, a remove takes only its tag, capped at kShadowMax, cleared.
  assert(step(s, true, menu, true, names, 4) && step(s, true, menu, true, names, 4) && s.size() == 1);
  assert(step(s, true, equip, true, names, 4) && s.size() == 2);
  step(s, false, menu, true, names, 4);
  assert(s.size() == 1 && s.held());
  step(s, false, menu, true, names, 4); // An absent tag's remove changes nothing.
  assert(s.size() == 1);
  step(s, false, equip, true, names, 4);
  assert(!s.held());
  for (uint64_t t = 1; t <= kShadowMax + 4; ++t)
    assert(step(s, true, 0x1000 + t, true, names, 4)); // Swallowed past the cap too.
  assert(s.size() == kShadowMax && s.held());
  s.clear();
  assert(!s.held());

  // GameMenu swallowed, its remove never sent (SB looks in its own set first, FUN_142382210): photo mode's end (the
  // PhotoMode remove, the reset tag) lets go of every tag. The PhotoMode add itself reaches SB.
  assert(step(s, true, menu, true, names, 4, photo) && step(s, true, equip, true, names, 4, photo) && s.held());
  assert(!step(s, true, photo, true, names, 4, photo) && s.held());
  assert(!step(s, false, photo, true, names, 4, photo) && !s.held() && s.size() == 0);
  // No reset tag made yet (0): None's remove empties nothing.
  assert(step(s, true, menu, true, names, 4, 0) && !step(s, false, 0, true, names, 4, 0) && s.held());
  s.clear();
  // A map change lets go too: the first hash, a new one; the same hash keeps the tags.
  s.map(7);
  assert(step(s, true, menu, true, names, 4) && s.held());
  s.map(7);
  assert(s.held());
  s.map(8);
  assert(!s.held());

  // The stage pause popups SB removes only after a look in its own set (the Boss Challenge's exit and finish, the NIKKE
  // stage's pause) are allowed: they reach SB's set, so their removes come and nothing stays held.
  assert(kAllowed == 7 && kMade == 6 && kPhotoMode == 1);
  const wchar_t *const made[kMade] = {L"PhotoMode", L"LoadingBarrierVolumeBlock", L"Movie", L"BossChallengeExitPopup",
                                      L"NikkeStagePausePopup", L"BossChallengeFinsihPause"};
  for (size_t i = 0; i < kMade; ++i)
    assert(std::wcscmp(kMadeTexts[i], made[i]) == 0);
  {
    const uint64_t exit = 0x55, nikke = 0x66, finish = 0x77;
    const uint64_t all[kAllowed] = {freeze, photo, barrier, movie, exit, nikke, finish};
    Shadow g;
    for (uint64_t tag : {exit, nikke, finish})
      assert(!step(g, true, tag, true, all, kAllowed, all[kPhotoMode]) && !g.held());
    assert(step(g, true, menu, true, all, kAllowed, all[kPhotoMode]) && g.held());
  }

  // The restore's check: the first 12 bytes are our jump, or another hook's.
  {
    uint8_t at[kJumpSize];
    jump(at, 0x7ff612345678ull);
    assert(ours(at, 0x7ff612345678ull) && !ours(at, 0x7ff612345679ull));
    assert(!ours(kPrologue, 0x7ff612345678ull));
  }

  // The patch decision: in while wanted before sbo off, a fault or a refusal; out once one of them holds and no
  // swallowed menu is held. A held menu keeps it in past the want and sbo off, never past a fault or a refusal.
  for (int bits = 0; bits < 64; ++bits) {
    const bool want = bits & 1, blocked = bits & 2, faulted = bits & 4, refused = bits & 8, patched = bits & 16,
               held = bits & 32;
    const bool on = want && !blocked && !faulted && !refused;
    const Patch p = patch(want, blocked, faulted, refused, patched, held);
    if (patched && !on && held && !faulted && !refused)
      assert(p == Patch::keep);
    else
      assert(p == (on == patched ? Patch::keep : on ? Patch::write : Patch::restore));
  }
  assert(patch(true, false, false, false, false, false) == Patch::write);
  assert(patch(true, true, false, false, true, false) == Patch::restore);
  assert(patch(true, false, true, false, true, false) == Patch::restore);
  assert(patch(false, false, false, false, true, false) == Patch::restore);
  assert(patch(true, false, false, true, false, false) == Patch::keep);
  // The menu still open when the link ends, the setting goes off or at sbo off: the patch stays; a fault: out.
  assert(patch(false, false, false, false, true, true) == Patch::keep);
  assert(patch(true, true, false, false, true, true) == Patch::keep);
  assert(patch(false, false, true, false, true, true) == Patch::restore);
  assert(patch(false, false, false, true, true, true) == Patch::restore);

  // The pinned bytes and the jump back: FUN_1422b07b0's 15 prologue bytes, resumed at 0x1422b07bf.
  const uint8_t pinned[15] = {0x40, 0x56, 0x57, 0x41, 0x54, 0x41, 0x57, 0x48, 0x83, 0xec, 0x48, 0x45, 0x0f, 0xb6, 0xf8};
  assert(kPauseTag == 0x1422b07b0 && kResume == 0x1422b07bf && kPrologueSize == 15);
  assert(std::memcmp(kPrologue, pinned, 15) == 0);
  uint8_t j[kJumpSize];
  jump(j, 0x1122334455667788ull);
  const uint8_t want_jump[12] = {0x48, 0xb8, 0x88, 0x77, 0x66, 0x55, 0x44, 0x33, 0x22, 0x11, 0xff, 0xe0};
  assert(std::memcmp(j, want_jump, 12) == 0);
  uint8_t t[kTrampolineSize];
  trampoline(t, 0x1422b07bf);
  const uint8_t back[12] = {0x48, 0xb8, 0xbf, 0x07, 0x2b, 0x42, 0x01, 0x00, 0x00, 0x00, 0xff, 0xe0};
  assert(kTrampolineSize == 27 && std::memcmp(t, pinned, 15) == 0 && std::memcmp(t + 15, back, 12) == 0);

  std::puts("nopause_test: ok");
  return 0;
}
