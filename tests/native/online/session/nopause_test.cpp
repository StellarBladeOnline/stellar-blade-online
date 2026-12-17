// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/session/nopause.h: the detour's step (menu adds swallowed in a Coop session, the allowed tags and every remove
// passed), the shadow set, the patch decision and the patch and trampoline bytes.
#include "online/session/nopause.h"
#include "link/protocol.h" // solo_zone, sbo_zone: what steam.cpp hands nopause_pass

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
  // The sanction card's hold (online.saves' kCardTag) is allowed too: the card freezes the game with no_pause on.
  assert(kAllowed == 8 && kMade == 7 && kPhotoMode == 1);
  const wchar_t *const made[kMade] = {L"PhotoMode", L"LoadingBarrierVolumeBlock", L"Movie", L"BossChallengeExitPopup",
                                      L"NikkeStagePausePopup", L"BossChallengeFinsihPause", L"SBOSanctionCard"};
  for (size_t i = 0; i < kMade; ++i)
    assert(std::wcscmp(kMadeTexts[i], made[i]) == 0);
  {
    const uint64_t exit = 0x55, nikke = 0x66, finish = 0x77, card = 0x88;
    const uint64_t all[kAllowed] = {freeze, photo, barrier, movie, exit, nikke, finish, card};
    Shadow g;
    for (uint64_t tag : {exit, nikke, finish, card})
      assert(!step(g, true, tag, true, all, kAllowed, all[kPhotoMode]) && !g.held());
    assert(step(g, true, menu, true, all, kAllowed, all[kPhotoMode]) && g.held());
  }

  // The pause menu closed for photo mode: SB's close keeps GameMenu in its set for photo mode (no remove), photo mode's
  // refusal removes it only after a look in SB's set. The close hook drops GameMenu from the shadow; another held
  // tag stays. No GameMenu name made yet (0): nothing changes.
  {
    Shadow m;
    assert(step(m, true, menu, true, names, 4) && step(m, true, equip, true, names, 4) && m.size() == 2);
    menu_closed(m, menu);
    assert(m.size() == 1 && m.held());
    step(m, false, equip, true, names, 4);
    assert(!m.held());
    assert(step(m, true, menu, true, names, 4));
    menu_closed(m, 0);
    assert(m.held());
    menu_closed(m, menu);
    menu_closed(m, menu); // Its own remove went through already: nothing to drop.
    assert(!m.held());
  }
  assert(kHookCount == 3 && kHookSlots[0].at == 0x145c26780 && kHookSlots[0].game == 0x141d90ee0);
  // The input pass's two slots: SB's paused flag, set too while a swallowed menu is held, so its keys never reach EVE.
  assert(kHookSlots[1].at == 0x145ccd738 && kHookSlots[2].at == 0x145cd9a38 && kHookSlots[1].game == 0x1423c9f70 &&
         kHookSlots[2].game == kInputPass);
  assert(input_paused(false, true) && input_paused(true, false) && input_paused(true, true) &&
         !input_paused(false, false));
  // The move axes go to 0 after a pass our hook held paused, never after SB's own paused pass or a free one: the
  // stick held when the menu opened is no input direction while the world runs.
  assert(release_move(false, true) && !release_move(true, true) && !release_move(true, false) &&
         !release_move(false, false));
  assert(kInputHandler == 0x668 && kMoveAxes[0] == 0x1a4 && kMoveAxes[1] == 0x1a8 && kMoveAxes[2] == 0x1c4 &&
         kMoveAxes[3] == 0x1c8);
  assert(kMenuClose.at == 0x145c266f8 + 17 * 8 && std::wcscmp(kGameMenuText, L"GameMenu") == 0);
  // A slot swaps from what it holds (SB's function or another hook), never from 0 or from our own hook.
  assert(may_swap(0x141d90ee0, 0x7ff600001000) && may_swap(0x7ff700002000, 0x7ff600001000));
  assert(!may_swap(0, 0x7ff600001000) && !may_swap(0x7ff600001000, 0x7ff600001000));

  // The want: never in a solo area of ours (a Boss Challenge, a NIKKE stage, a training room...), never unlinked.
  assert(wanted(true, true, false, true, true, false, false));
  assert(!wanted(true, true, true, true, true, false, false));
  assert(!wanted(true, false, false, true, true, false, false));
  assert(!wanted(false, true, false, true, true, false, false));
  assert(!wanted(true, true, false, false, true, false, false));
  assert(!wanted(true, true, false, true, false, false, false));
  assert(!wanted(true, true, false, true, true, true, false) && !wanted(true, true, false, true, true, false, true));
  // A solo area: a zone type SB plays alone with Link::solo_pair holding (not the pair's SP run), never a match lobby
  // and never one of SBO's own zones. Their rows carry type 5 (Zone_BossChallenge) as a guard: SBO Xion, the hall
  // lobbies and the Online arrival keep the world running. Xion's training room (type 2) is the lobby without the hall
  // pak: a match lobby there keeps it running too.
  for (const char *own : {"Zone_SBO_Xion", "Zone_SBO_Online", "Zone_SBO_Hotel", "Zone_SBO_Foyer"}) {
    assert(sbo::sbo_zone(own) && sbo::solo_zone(5));
    assert(!solo_area(false, sbo::sbo_zone(own), sbo::solo_zone(5), true));
    assert(wanted(true, true, solo_area(false, sbo::sbo_zone(own), sbo::solo_zone(5), true), true, true, false, false));
  }
  for (const char *sb : {"Zone_NK_Boss_Scarlet", "Zone_Xion_Boss_Mann", "none", "", "Zone_SBO", "zone_SBO_Xion"})
    assert(!sbo::sbo_zone(sb));
  assert(solo_area(false, sbo::sbo_zone("Zone_NK_Boss_Scarlet"), sbo::solo_zone(5), true)); // SB's own Boss Challenge.
  assert(!solo_area(true, sbo::sbo_zone("Zone_Xion_Boss_Mann"), sbo::solo_zone(2), true)); // The lobby, no hall pak.
  assert(solo_area(false, false, sbo::solo_zone(2), true));   // A training room out of a match lobby.
  assert(!solo_area(false, false, sbo::solo_zone(5), false)); // The pair's same SP run in its arena.
  assert(!solo_area(false, false, sbo::solo_zone(1), true) && !solo_area(false, false, sbo::solo_zone(0), true));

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

  // The pinned bytes: FUN_1422b07b0's 15 prologue bytes; the 8 int3 bytes before it; the entry's two bytes and the
  // hop that replaces them, a jmp short from 0x1422b07b2 back to 0x1422b07a8.
  const uint8_t pinned[15] = {0x40, 0x56, 0x57, 0x41, 0x54, 0x41, 0x57, 0x48, 0x83, 0xec, 0x48, 0x45, 0x0f, 0xb6, 0xf8};
  assert(kPauseTag == 0x1422b07b0 && kPauseTag % 16 == 0 && kPrologueSize == 15);
  assert(std::memcmp(kPrologue, pinned, 15) == 0);
  assert(kPad == 0x1422b07a8 && kPadSize == 8 && kResume == 0x1422b07b2);
  {
    uint8_t entry[2], hop[2];
    std::memcpy(entry, &kEntry, 2);
    std::memcpy(hop, &kHop, 2);
    assert(entry[0] == 0x40 && entry[1] == 0x56 && hop[0] == 0xeb && hop[1] == 0xf6);
    assert(kPauseTag + 2 + int8_t(hop[1]) == kPad); // The short jump's target: the pad.
  }
  // The relay's jump: "mov rax, imm64; jmp rax".
  uint8_t j[kJumpSize];
  jump(j, 0x1122334455667788ull);
  const uint8_t want_jump[12] = {0x48, 0xb8, 0x88, 0x77, 0x66, 0x55, 0x44, 0x33, 0x22, 0x11, 0xff, 0xe0};
  assert(std::memcmp(j, want_jump, 12) == 0);
  // The trampoline: push rsi, then the jump to 0x1422b07b2.
  uint8_t t[kTrampolineSize];
  trampoline(t, 0x1422b07b2);
  const uint8_t back[12] = {0x48, 0xb8, 0xb2, 0x07, 0x2b, 0x42, 0x01, 0x00, 0x00, 0x00, 0xff, 0xe0};
  assert(kTrampolineSize == 14 && t[0] == 0x40 && t[1] == 0x56 && std::memcmp(t + 2, back, 12) == 0);
  // The relay, inside the 15 int3 bytes 0x1422afac1 to 0x1422afacf: free, ours, or anything else (refused).
  {
    uint8_t r[kRel32Size], relay[kJumpSize];
    assert(kRelay > 0x1422afac0 && kRelay + kJumpSize == 0x1422afad0 && rel32(r, kPad, kRelay));
    std::memset(relay, 0xcc, kJumpSize);
    assert(padding_ready(relay, kJumpSize, j, kJumpSize));
    relay[11] = 0x40;
    assert(!padding_ready(relay, kJumpSize, j, kJumpSize));
    std::memcpy(relay, j, kJumpSize);
    assert(padding_ready(relay, kJumpSize, j, kJumpSize));
    relay[2] ^= 1; // Another detour's jump.
    assert(!padding_ready(relay, kJumpSize, j, kJumpSize));
  }
  // The pad's jmp rel32: to a place below or above within 2 GB, refused past it.
  {
    uint8_t r[kRel32Size];
    assert(rel32(r, kPad, kPad - 0x10000000) && r[0] == 0xe9);
    int32_t d = 0;
    std::memcpy(&d, r + 1, 4);
    assert(kPad + kRel32Size + int64_t(d) == kPad - 0x10000000);
    assert(rel32(r, kPad, kPad + 0x1000) && !rel32(r, kPad, kPad - 0x90000000ull) &&
           !rel32(r, kPad, kPad + 0x90000000ull));
    // The pad: free (8 int3), ours (our jump then int3), or anything else (refused).
    uint8_t pad[kPadSize];
    std::memset(pad, 0xcc, kPadSize);
    assert(padding_ready(pad, kPadSize, r, kRel32Size));
    std::memcpy(pad, r, kRel32Size);
    assert(padding_ready(pad, kPadSize, r, kRel32Size));
    pad[kRel32Size] = 0x90;
    assert(!padding_ready(pad, kPadSize, r, kRel32Size));
    std::memset(pad, 0xcc, kPadSize);
    pad[7] = 0x00;
    assert(!padding_ready(pad, kPadSize, r, kRel32Size));
    uint8_t other[kRel32Size];
    assert(rel32(other, kPad, kPad - 0x20000000));
    std::memset(pad, 0xcc, kPadSize);
    std::memcpy(pad, other, kRel32Size);
    assert(!padding_ready(pad, kPadSize, r, kRel32Size));
  }
  // The refusal's cause in the worker's line: one text for each check, which names the check's step.
  {
    const Refusal causes[] = {Refusal::prologue,   Refusal::reach, Refusal::pad,   Refusal::relay,
                              Refusal::trampoline, Refusal::write, Refusal::entry, Refusal::overwritten};
    for (const Refusal a : causes) {
      assert(*refusal_text(a) != '\0');
      for (const Refusal b : causes)
        assert(a == b || std::strcmp(refusal_text(a), refusal_text(b)) != 0);
    }
    assert(std::strstr(refusal_text(Refusal::prologue), "0x1422b07b0's first 15 bytes"));
    assert(std::strstr(refusal_text(Refusal::reach), "rel32"));
    assert(std::strstr(refusal_text(Refusal::pad), "the 8 bytes before 0x1422b07b0"));
    assert(std::strstr(refusal_text(Refusal::relay), "the 12 bytes at 0x1422afac4"));
    assert(std::strstr(refusal_text(Refusal::trampoline), "trampoline"));
    assert(std::strstr(refusal_text(Refusal::write), "VirtualProtect"));
    assert(std::strstr(refusal_text(Refusal::entry), "compare-and-swap"));
    assert(std::strstr(refusal_text(Refusal::overwritten), "another hook"));
  }

  std::puts("nopause_test: ok");
  return 0;
}
