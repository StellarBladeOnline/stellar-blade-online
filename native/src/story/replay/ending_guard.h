// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The guard on SB's ending data, free of Windows: tests/native/story/replay/ending_guard_test.cpp checks it on the
// build machine; ending_guard_game.inc holds its detours. A mission of the story's end played on the Online save must
// leave no trace in the player's own files. SB's ending data can reach them at four points (Ghidra, build 26123051:
// disassembly, bytes and callers, read twice). Each detour skips SB's call while the save name is StellarBladeOnln. On
// the player's own saves and on the coop saves it runs SB's code.
//
// kEndingWrite, FUN_141cee800(client RCX, id EDX), void: the New Game+ data and the ending's time into the slot, the
// ending options 0x5c and 0xa2 into StellarBladeSetting.sav, which every save slot shares. Its one caller (0x141b1c9ee)
// reads no RAX after it.
// kUnlockScan, FUN_141ab0d80(client +0x3628 RCX), void: opens every save file of the current name, unlocks the Boss
// Challenge stages their achievements earned and saves StellarBladeSetting.sav. SB runs it at the title and at each
// reload in the game. A skipped scan leaves the block as her own saves last filled it; the next title fills it again.
// kPlusNotice, FUN_141cf7cf0(client RCX), AL: whether the title offers the New Game+ notice. Its Yes writes into other
// slots. 0 is SB's own answer for a slot without an ending (its callers 0x141cf849d and 0x141cceba6 test AL).
// kArtBook, FUN_141cfc930(client RCX), AL: whether an ending was reached (option 0x5c, or a listed save with one). 0 is
// SB's own answer for no. The scan (0x141ab15f9) stores it. The art book's check FUN_141cd1520 (0x141cd174c) returns
// it: with 1 the title shows a popup whose close writes option 0x9d into StellarBladeSetting.sav. SB's load
// FUN_141cd8230 (0x141cd87fc) takes it where it loads no file: 1 with a new game gives the after-ending start items.
//
// The way out of SB's ending screen. All three endings close in the screen class FinishEve2 (type 0x7e), the film
// paused. SB takes a closed screen out of its list, then calls the vtable slot kFinishSlot (+0x88 of 0x145c268e0) once
// (0x141fc9470). It holds kFinish, FUN_141d8a5d0(screen RCX): kFinishDown, FUN_141d89cb0(screen), gives input and HUD
// back. This class sets no pause reason (+0xa0 is 0x140e43a70: 0). Then kFinishLeave, FUN_141cdaa70(client), writes the
// difficulty and the time into the entered slot and starts SB's return to the title. On the Online save the hook runs
// kFinishDown alone and holds: story.escalation's way home reloads the save from there. A hold with no reload ends in
// kFinishLeave (held()).
// kFinish has relative calls in its first 12 bytes, so its slot is swapped and not its code.
#pragma once

#include <cstdint>
#include <string>

#include "game/setting_guard.h" // Install
#include "game/slot.h"          // Saves

namespace sbo::ending_guard {

// Each point's first bytes, 12 or more for the 12-byte jump: whole instructions with no RIP-relative operand. No code
// refers into them. RAX is first written after each resume.
// mov [rsp+0x18],rbx; push rbp, rsi, rdi, r12, r13.
constexpr uint64_t kEndingWrite = 0x141cee800, kEndingWriteResume = 0x141cee80c;
constexpr uint8_t kEndingWritePrologue[12] = {0x48, 0x89, 0x5c, 0x24, 0x18, 0x55, 0x56, 0x57, 0x41, 0x54, 0x41, 0x55};
// mov [rsp+0x10],rbx; mov [rsp+0x18],rsi; mov [rsp+0x20],rdi.
constexpr uint64_t kUnlockScan = 0x141ab0d80, kUnlockScanResume = 0x141ab0d8f;
constexpr uint8_t kUnlockScanPrologue[15] = {0x48, 0x89, 0x5c, 0x24, 0x10, 0x48, 0x89, 0x74,
                                             0x24, 0x18, 0x48, 0x89, 0x7c, 0x24, 0x20};
// mov [rsp+8],rcx; push rbp, rdi, r15; mov rbp,rsp.
constexpr uint64_t kPlusNotice = 0x141cf7cf0, kPlusNoticeResume = 0x141cf7cfc;
constexpr uint8_t kPlusNoticePrologue[12] = {0x48, 0x89, 0x4c, 0x24, 0x08, 0x55, 0x57, 0x41, 0x57, 0x48, 0x8b, 0xec};
// mov [rsp+8],rbx; push rdi; sub rsp,0x20; mov rbx,rcx.
constexpr uint64_t kArtBook = 0x141cfc930, kArtBookResume = 0x141cfc93d;
constexpr uint8_t kArtBookPrologue[13] = {0x48, 0x89, 0x5c, 0x24, 0x08, 0x57, 0x48,
                                          0x83, 0xec, 0x20, 0x48, 0x8b, 0xd9};

constexpr uint64_t kFinishSlot = 0x145c26968, kFinish = 0x141d8a5d0;
constexpr uint64_t kFinishDown = 0x141d89cb0, kFinishLeave = 0x141cdaa70;

constexpr uint64_t kHoldMs = 75'000; // Above story/escalation/online.lua's LEAVE (40 s) and its next try.
constexpr int32_t kTitleFlow = 1;    // Client +0xa00 at the title, kFinishLeave's own test.
// What a hold taken at at_ms (0: none) does now: nothing yet, SB's return to the title, or its end with no call, since
// SB reloads the save or shows the title already. off: sbo off or a fault in the hook.
enum class Held { none, wait, leave, drop };
inline Held held(uint64_t at_ms, uint64_t now_ms, int32_t flow, bool reloading, bool off) {
  if (!at_ms)
    return Held::none;
  if (reloading || flow == kTitleFlow)
    return Held::drop;
  return off || now_ms - at_ms >= kHoldMs ? Held::leave : Held::wait;
}

// Whether a point does its part: written, and not off after a fault in its hook. SB's own way out runs then.
inline bool guards(setting_guard::Install install, bool off) { return install == setting_guard::Install::on && !off; }

// Whether the detours skip SB's calls after the save name read as now (written: a switch to StellarBladeOnln wrote it).
// Sticky: after a failed read the game may still use the Online save, so only her own or the coop name ends it. listing:
// SB has not read its slot list again since the name went back. kArtBook would still find the Online save in it.
inline bool holds(bool was, slot::Saves now, bool written = false, bool listing = false) {
  return now == slot::Saves::online || written ||
         (was && (listing || (now != slot::Saves::main && now != slot::Saves::coop)));
}
// Whether swap_online's refusal (game/slot.h) came after its write: the name may read StellarBladeOnln then.
inline bool wrote(const std::string &why) { return why.rfind("the save name was written", 0) == 0; }
// The name after the switch back (saves_back's answer why, the name read then): a name written and not read back reads
// unread for the rest of the run, so the one written counts.
inline slot::Saves went(const std::string &why, slot::Saves read, bool coop) {
  return !wrote(why) ? read : coop ? slot::Saves::coop : slot::Saves::main;
}

} // namespace sbo::ending_guard
