// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SB's own pauses in a Coop session (the no_pause setting): SB pauses the world through one function, FUN_1422b07b0
// (Ghidra, build 26123051), void(char add, FName *tag, char notify). It adds or removes the tag in a set at
// game instance +0x1e8 (count +0x1f0, free count +0x21c). The first tag in calls the player controller's SetPause
// (vtable +0xae0) with 1, the last tag out calls it with 0. So an add that never reaches the set never pauses. The
// remove of an absent tag changes nothing. online/session/nopause_game.inc puts a detour on the function's entry while
// a peer is linked: it swallows the add of every tag but the allowed ones and keeps each swallowed tag in a shadow set,
// so Lua still learns that an SB menu is up. Removes always reach SB.
// Some of SB's removes come only after a look in SB's set (FUN_140f38b80 on +0x1e8). A swallowed tag is never in SB's
// set, so those removes never come. The seven such removes on build 26123051 (every call of FUN_140f38b80 on the game
// instance's +0x1e8 read in Ghidra): GameMenu in FUN_142382210 (0x142382255, photo mode's end from FUN_142374870 and
// its refusal from FUN_1422af080) and in FUN_141fc9660 (0x141fc9899, photo mode refused); BossChallengeFinsihPause
// (SB's spelling) in FUN_141cd2f50 (0x141cd4895); BossChallengeExitPopup in FUN_141d5e540 (0x141d5e58c) and
// FUN_141d5e760 (0x141d5ea31); NikkeStagePausePopup in FUN_141f04940 (0x141f0498c) and FUN_141f04c10 (0x141f04f2d). The
// last three are the Boss Challenge's and NIKKE stage's own pause popups: they are allowed, so SB's set holds them and
// their removes come. The shadow forgets every tag at photo mode's end (the PhotoMode remove, FUN_1423820e0) and at
// each map change. The allowed tags: SBO's photo-sync pause (StellarCoopFreeze), SB's PhotoMode (SB's photo mode start,
// FUN_142381f90, starts only when the world is paused), LoadingBarrierVolumeBlock (a streaming wait), Movie (a
// full-screen video), the three stage popups above and SBO's sanction card (SBOSanctionCard: online.saves' card hold
// freezes the game while a staff kick's card shows, in Online too). This part has no Windows call;
// tests/native/online/session/nopause_test.cpp checks it.
// SB also reads its set to decide what to do, at four more places (the other lookups of FUN_140f38b80 on +0x1e8).
// FUN_141cd5f30 (0x141cd6338) goes on only while NikkeStagePausePopup is absent, as photo mode's start asks it
// (FUN_141fc9660). FUN_142371060 (0x142371130) refuses photo mode while Movie is in the set (FUN_142370fd0). Both tags
// are allowed, so both reads work. The two others look for Guide (FUN_141e204d0 adds it), which stays swallowed like
// SB's other screens. FUN_141e67e40 (0x141e67ef8) closes the ItemEquip quick select while Guide is in the set: a Guide
// over it leaves it open. FUN_141e31990 (0x141e31cc4), the HUD's item shortcut (Item_UseHeal), resets its hold state
// while Guide is in the set: it keeps that state while a Guide shows. The input pass hold below keeps every press from
// both while the Guide is held.
#pragma once

#include <cstddef>
#include <cstdint>
#include <climits>
#include <cstring>

namespace sbo::nopause {

constexpr uint64_t kPauseTag = 0x1422b07b0; // FUN_1422b07b0: SB's pause-tag add and remove, 16-byte aligned.
// Its first 15 bytes, read before the first write as the build check: push rsi (40 56); push rdi (57); push r12
// (41 54); push r15 (41 57); sub rsp,0x48 (48 83 ec 48); movzx r15d,r8b (45 0f b6 f8). None reads rax; the first
// read of rax comes after the call of 0x141a98bc0 at 0x1422b07c6, which sets it. No jump of the function lands
// inside them (its targets: 0x1422b085e and later).
constexpr size_t kPrologueSize = 15;
constexpr uint8_t kPrologue[kPrologueSize] = {0x40, 0x56, 0x57, 0x41, 0x54, 0x41, 0x57, 0x48,
                                              0x83, 0xec, 0x48, 0x45, 0x0f, 0xb6, 0xf8};
// The 8 bytes before it, 0x1422b07a8 to 0x1422b07af: int3 padding (cc). FUN_1422b00c0's body ends at 0x1422b07a7 with
// a jmp rel32 at 0x1422b07a3.
constexpr uint64_t kPad = kPauseTag - 8;
constexpr size_t kPadSize = 8;
// The patch, as Windows hot-patches a function: first the relay gets the jump to the detour and the pad "jmp rel32"
// (e9) to the relay, while no thread runs them; then one locked 2-byte compare-and-swap turns the entry's push rsi
// (40 56), a whole instruction, into "jmp short kPad" (eb f6, from 0x1422b07b2 back 10 bytes). A thread entering the
// function runs either the old two bytes or the new two bytes, never a mix. A thread already past them runs SB's
// bytes, which stay as they are. The restore swaps 40 56 back the same way. The two jumps stay: a thread between them
// still reaches the detour, which passes its call on.
constexpr uint16_t kEntry = 0x5640, kHop = 0xf6eb; // 40 56 and eb f6 as little-endian 16-bit values.
constexpr size_t kRel32Size = 5;
// The relay: "mov rax, imm64; jmp rax" to the detour, in the last 12 of the 15 int3 bytes between the ret at
// 0x1422afac0 and FUN_1422afad0. Nothing refers to them. It is in the game's own code as memory within rel32 reach of
// the pad can be taken whole: a run on 14 December 2026 had no free 64 KB block there. The trampoline, 14 bytes
// anywhere in memory: push rsi (40 56), then the same jump to kResume, 0x1422b07b2 (push rdi), so SB's function runs
// whole when the detour lets a call through.
constexpr size_t kJumpSize = 12, kTrampolineSize = 2 + kJumpSize;
constexpr uint64_t kAfterRelay = 0x1422afad0; // FUN_1422afad0, 16-byte aligned: the int3 bytes end at it.
constexpr uint64_t kRelay = kAfterRelay - kJumpSize; // 0x1422afac4.
constexpr uint64_t kResume = kPauseTag + 2;
inline void jump(uint8_t *out, uint64_t target) {
  const uint8_t head[2] = {0x48, 0xb8}, tail[2] = {0xff, 0xe0};
  std::memcpy(out, head, 2);
  std::memcpy(out + 2, &target, 8);
  std::memcpy(out + 10, tail, 2);
}
inline void trampoline(uint8_t *out, uint64_t resume) {
  std::memcpy(out, kPrologue, 2);
  jump(out + 2, resume);
}
// The pad's "jmp rel32" at from to to, false when to is out of rel32 reach.
inline bool rel32(uint8_t *out, uint64_t from, uint64_t to) {
  const int64_t delta = static_cast<int64_t>(to - (from + kRel32Size));
  if (delta < INT32_MIN || delta > INT32_MAX)
    return false;
  const int32_t d = static_cast<int32_t>(delta);
  out[0] = 0xe9;
  std::memcpy(out + 1, &d, 4);
  return true;
}
// The pad (size kPadSize, n kRel32Size) and the relay (both kJumpSize) before a write: int3 bytes alone, or our n bytes
// (mine) from an earlier write in this run with int3 after them.
inline bool padding_ready(const uint8_t *at, size_t size, const uint8_t *mine, size_t n) {
  bool free = true, ours = std::memcmp(at, mine, n) == 0;
  for (size_t i = 0; i < size; ++i) {
    free = free && at[i] == 0xcc;
    ours = ours && (i < n || at[i] == 0xcc);
  }
  return free || ours;
}
// The allowed names nopause_game.inc makes with FName's MakeWithNumber, number 0 (none has a number suffix), in this
// order after freeze_name: PhotoMode (FUN_142381f90), LoadingBarrierVolumeBlock (FUN_141cfd300), Movie (FUN_14c976090),
// BossChallengeExitPopup (FUN_140719ae0 makes DAT_146f4aa48), NikkeStagePausePopup (FUN_140747720 makes DAT_146f4fa38)
// and BossChallengeFinsihPause (FUN_141ce4720 makes DAT_147108320); then SBOSanctionCard, SBO's own name. That text is
// online.session's copy of online.saves' kCardTag (online/saves/play.h): the card hold adds it with the same MakeName
// call, so both make the same FName. kPhotoMode: PhotoMode's index among the allowed names, whose remove empties the
// shadow.
constexpr size_t kMade = 7, kAllowed = kMade + 1, kPhotoMode = 1;
constexpr const wchar_t *kMadeTexts[kMade] = {L"PhotoMode", L"LoadingBarrierVolumeBlock", L"Movie",
                                              L"BossChallengeExitPopup", L"NikkeStagePausePopup",
                                              L"BossChallengeFinsihPause", L"SBOSanctionCard"};

// The swallowed tags (FName ComparisonIndex and Number as one u64). Game thread only. shortcut: a 17th distinct tag
// is swallowed without a slot (held() is already true then); raise kShadowMax if a log ever shows a full set.
constexpr size_t kShadowMax = 16;
class Shadow {
public:
  void add(uint64_t tag) {
    for (size_t i = 0; i < n_; ++i)
      if (tags_[i] == tag)
        return;
    if (n_ < kShadowMax)
      tags_[n_++] = tag;
  }
  void remove(uint64_t tag) {
    for (size_t i = 0; i < n_; ++i)
      if (tags_[i] == tag) {
        tags_[i] = tags_[--n_];
        return;
      }
  }
  void clear() { n_ = 0; }
  // The map's hash (main sends it, 0 until then): a new one forgets every tag.
  void map(uint32_t hash) {
    if (hash != map_)
      clear();
    map_ = hash;
  }
  bool held() const { return n_ != 0; } // An SB menu would have paused the world.
  size_t size() const { return n_; }

private:
  uint64_t tags_[kShadowMax] = {};
  size_t n_ = 0;
  uint32_t map_ = 0;
};

// The vtable slots online/session swaps once a run, each by a compare-and-swap from the value it holds then (SB's
// function or another mod's hook, which our hook calls on), as ui/pause_tab_worker.inc swaps its slot. A slot that
// holds 0 or our hook already is left alone. Our hooks pass every call on and add their part only while the patch
// holds a swallowed tag.
struct HookSlot {
  uint64_t at, game; // The slot (.rdata) and the function SB keeps in it.
};
inline bool may_swap(uint64_t held, uint64_t hook) { return held != 0 && held != hook; }
// The pause menu's close: the GameMenu logic's vtable 0x145c266f8 (ui/pause_tab.h's kLogic), slot 17 at 0x145c26780,
// holds FUN_141d90ee0 (logic in rcx, no other argument). Slot 6 holds its open, FUN_141d8fdd0, which adds GameMenu
// (DAT_146f4b1b8, made from "GameMenu" by FUN_140720970). The close removes GameMenu unless the logic's +0x19c byte is
// set: SB keeps the tag for photo mode, whose start removes it without a look (FUN_142370fd0) and whose refusal
// removes it only after a look in the set (FUN_142382210, FUN_141fc9660). Our hook runs SB's close, then drops GameMenu
// from the shadow: the pause menu is shut, whatever photo mode does next.
constexpr HookSlot kMenuClose = {0x145c26780, 0x141d90ee0};
// The player controller's input pass, FUN_1423c9f70 (pc in rcx, dt in xmm1, paused in r8b), in slots 0x145ccd738 and
// 0x145cd9a38 of two player controller vtables (the slots eve/debug_keys.h's level flight swaps too). With paused set
// (TEST R8B at 0x1423c9f96) it skips SB's own input step FUN_1423cdec0, which reads the keys held from the
// PlayerInput at pc+0x3f0 into the InputHandler at pc+0x668. It hands the flag to PlayerInput's ProcessInputStack
// (vtable +0x290, called at 0x1423ca27d), which then runs only the bindings that run while paused. That flag is the
// only gate between SB's menus and EVE: SB's screens set the input mode through FUN_1425bbbb0, whose mode with a
// screen up (vtable 0x145d2db68, ApplyInputMode FUN_1423c9290) writes 0 to the viewport client's +0x359 (ignore
// input), so a key no screen takes still reaches PlayerInput. SB's own UI actions come through PlayerInput's bindings
// too (closet/equip_hold.h: UI_RightStick_XAxis bound by FUN_1425002f0). With the world running, a menu's keys would
// reach EVE. Our hook passes paused while the shadow holds a tag: the input pass runs as in SB's paused world, the
// screens' bindings work and EVE's do not. As in that world, SB's input step keeps the flags of the frame before the
// menu: a button held while the menu opens counts as held until it closes.
constexpr uint64_t kInputPass = 0x1423c9f70;
constexpr size_t kHookCount = 3;
constexpr HookSlot kHookSlots[kHookCount] = {kMenuClose, {0x145ccd738, kInputPass}, {0x145cd9a38, kInputPass}};
inline bool input_paused(bool paused, bool held) { return paused || held; }
// The move axes the skipped step leaves behind. The pass hands SB's input step the InputHandler from pc+0x668 (MOV RCX
// at 0x1423c9fa7). The step writes MoveForward's and MoveRight's values there: smoothed at +0x1a4 and +0x1a8
// (0x1423ced76, 0x1423ced6e), raw at +0x1c4 and +0x1c8 (0x1423ced82, 0x1423ced8b). SB's input direction reads them
// back: FUN_14228d4a0 (0x14228d50e, 0x14228d520) and its camera-relative FUN_1423cf3c0. FUN_141a59970 calls the first
// four times (0x141a5af91 to 0x141a5afe4) and keeps the results in its rcx actor (+0xaf8 to +0xb24). In SB's paused
// world nothing moves on them. With the world running, the stick held when the menu opened would stay EVE's input
// direction until it closes. Our hook writes 0 to the four while it holds the pass paused (release_move): the stick
// let go, as SB's own step writes it then. SB's step fills them again at the first frame after the menu.
constexpr size_t kInputHandler = 0x668;
constexpr size_t kMoveAxes[4] = {0x1a4, 0x1a8, 0x1c4, 0x1c8};
inline bool release_move(bool paused, bool held) { return held && !paused; }
constexpr const wchar_t *kGameMenuText = L"GameMenu";
inline void menu_closed(Shadow &s, uint64_t game_menu) {
  if (game_menu)
    s.remove(game_menu);
}

// Whether a tag may pause the world: None (0, SB's own null name) and each of the n allowed names. An allowed name
// that is still 0 (not made yet) matches nothing else.
inline bool allowed(uint64_t tag, const uint64_t *names, size_t n) {
  if (!tag)
    return true;
  for (size_t i = 0; i < n; ++i)
    if (names[i] == tag)
      return true;
  return false;
}
// The detour's step for one call: true when SB's function must not run (an add swallowed and kept in s). A remove
// always reaches SB and leaves the shadow. The remove of reset (PhotoMode, when made) empties the shadow.
inline bool step(Shadow &s, bool add, uint64_t tag, bool want, const uint64_t *names, size_t n, uint64_t reset = 0) {
  if (add && want && !allowed(tag, names, n)) {
    s.add(tag);
    return true;
  }
  if (!add && reset && tag == reset)
    s.clear();
  else if (!add)
    s.remove(tag);
  return false;
}

// The worker's want: Lua's ask, a peer linked, our world shared, the pinned build, a loaded save, before sbo off and a
// fault. Lua asks on only while the setting is on and a member past the handshake stands on our map, or in Online
// (online/session/nopause.lua). solo_area (below): our own zone is one SB plays alone. Nothing is shared there, so SB's
// pauses work as in solo play. A member in a solo area elsewhere leaves ours as it is: other members may share our
// world.
inline bool wanted(bool asked, bool linked, bool solo_area, bool pinned, bool world, bool blocked, bool faulted) {
  return asked && linked && !solo_area && pinned && world && !blocked && !faulted;
}
// solo_area: our zone's type is one SB plays alone (link/protocol.h's solo_zone: a training room, the Matrix 11 demo
// room, a test zone, a Boss Challenge, a NIKKE stage) and Link::solo_pair holds, so the pair's same SP run there still
// counts as shared. Never in a match lobby: its members share the lobby, which is Xion's training room without the hall
// pak. Never in SBO's own zones (sbo_zone: SBO Xion, the hall lobbies, the Online arrival): their rows carry type 5 as
// a guard, while players share them in Coop and in Online.
inline bool solo_area(bool match, bool sbo_zone, bool solo_zone, bool solo_pair) {
  return !match && !sbo_zone && solo_zone && solo_pair;
}

// What the game thread's tick does with the patch this frame. held: the shadow holds a swallowed tag. SB never got
// that tag's add, so taking the patch out then would leave its menu open over a running world with nothing held. The
// patch stays after the want ends (the link gone, the setting off, sbo off) until the shadow is empty: the menu's
// remove or the next map change. New adds reach SB meanwhile (step's want is off). A fault or a refusal takes it out
// at once.
enum class Patch : uint8_t { keep, write, restore };
inline Patch patch(bool want, bool blocked, bool faulted, bool refused, bool patched, bool held) {
  const bool on = want && !blocked && !faulted && !refused;
  if (patched && !on && held && !faulted && !refused)
    return Patch::keep;
  return on == patched ? Patch::keep : on ? Patch::write : Patch::restore;
}

// Which check refused the patch for the run, set by nopause_game.inc where that check fails, in the order it runs
// them: the prologue, the pad's rel32 reach to the relay, the pad, the relay, the trampoline's memory, the three writes
// (VirtualProtect), the entry's compare-and-swap. overwritten: at a restore the entry held another hook's bytes.
enum class Refusal : uint8_t { none, prologue, reach, pad, relay, trampoline, write, entry, overwritten };
constexpr const char *kRefusalTexts[] = {
    "no cause recorded",
    "0x1422b07b0's first 15 bytes are not build 26123051's",
    "the relay at 0x1422afac4 is out of rel32 reach of the 8 bytes before 0x1422b07b0",
    "the 8 bytes before 0x1422b07b0 hold neither int3 padding nor our jump",
    "the 12 bytes at 0x1422afac4 hold neither int3 padding nor our jump",
    "VirtualAlloc gave no memory for the trampoline",
    "VirtualProtect would not make the relay, the pad or the entry at 0x1422b07b0 writable",
    "the compare-and-swap found other bytes than push rsi at 0x1422b07b0",
    "another hook's bytes replaced our jump at 0x1422b07b0 and stay there"};
static_assert(sizeof kRefusalTexts / sizeof *kRefusalTexts == size_t(Refusal::overwritten) + 1);
// The cause the worker's "nopause refused" line names.
inline const char *refusal_text(Refusal why) { return kRefusalTexts[size_t(why)]; }
} // namespace sbo::nopause
