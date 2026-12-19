// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The StellarBladeSetting guard, free of Windows: tests/native/game/setting_guard_test.cpp checks it on the build
// machine against fake memory; glue/tick/setting_guard_game.inc holds its detours. SB writes one option file,
// StellarBladeSetting, for every save slot. It holds the Boss Challenge block, whose equipment diary copies EVE's
// equipped items. An ItemTable alias SBO adds (rows/rows.h's item_aliases: SBOTeam_, SP's items and every later batch
// item) must not reach that file: a game without SBO's rows would load an alias with no row (issue #243). Two detours
// on SB's Steam build 26123051 (Ghidra, read twice: decompile, disassembly and bytes):
//
// Point A, FUN_141ab6e10(diary RCX, FSBActor RDX, p3 R8, preset R9B), void: copies EVE's equipped map (FSBActor
// +0x3e8) into the diary's preset record and its +0x50 record, then saves the block (its call of FUN_141cf0210 at
// 0x141ab7119). Its callers: the client tick in a type-5 zone (0x141cd5b31), the result, death and pause screens
// through FUN_141ce4560 (0x141ce45ee) and the exit through FUN_141ab4620 (0x141ab4630); none reads RAX after it.
// Skipped while any slot of the equipped map holds an SBO alias and the diary holds none: the diary and the file keep
// what the last clean call wrote. A diary that already holds one (the entry's copy, below) lets it run: point B holds
// its save, and SB dresses EVE from that diary again at a retry (FUN_141ce4560 calls point A, then FUN_141cda420
// sets the zone to BeginDestoryZone; every type-5 zone load runs FUN_141c21d10 through FUN_141c17870). RDX 0 (the
// client has no actor logic) runs it unchanged.
//
// Point B, FUN_141cf0210(client RCX), void: converts the Boss Challenge block at client +0x3628 (FUN_141ab17d0; its
// diary at block +0x570, client +0x3b98, through FUN_14b993bb0: the preset map's records, then the records at +0x50,
// +0x108 and +0x1c0) and saves the option file. 14 call sites: 10 calls that read no RAX after it, 4 tail jumps from
// the void Execute of delegate instances. Skipped while one of those records holds an SBO alias. The Boss Challenge
// entry (FUN_141ce4150) copies the newest save's equipment into +0x108, +0x1c0 and +0x50 with no call of point A. On
// the coop save a worn SBO item reaches the diary there. B then holds the whole block in memory (stage records,
// unlocks, the diary): the next save made with a clean diary writes it. A game closed before that loses it (decided on
// 2026-12-19). The entry's own copy is left alone: SB dresses EVE in a Boss Challenge run from that diary.
//
// A walk that faults, or meets a map that does not read as SB's, turns its point off for the run: SB's call then runs
// as if no detour were there and the log says "StellarBladeSetting exposed".
#pragma once

#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>

#include "rows/rows.h" // item_aliases

namespace sbo::setting_guard {

// Point A: FUN_141ab6e10's first 13 bytes, whole instructions with no RIP-relative operand (push rbp, push rbx,
// push rsi, push r12, push r14, lea rbp,[rsp-0x60]); nothing jumps into them; RAX is first written at 0x141ab6e24.
// The 12-byte jump ends inside the lea: one NOP fills the rest, the trampoline goes back to 0x141ab6e1d.
constexpr uint64_t kDiaryCopy = 0x141ab6e10, kDiaryCopyResume = 0x141ab6e1d;
constexpr uint8_t kDiaryCopyPrologue[13] = {0x40, 0x55, 0x53, 0x56, 0x41, 0x54, 0x41,
                                           0x56, 0x48, 0x8d, 0x6c, 0x24, 0xa0};
// Point B: FUN_141cf0210's first 19 bytes (mov [rsp+0x10],rbx; mov [rsp+0x18],rdi; push rbp; lea rbp,[rsp-0x130]),
// the same way: nothing jumps into them, RAX is first written at 0x141cf022a, the trampoline goes back to 0x141cf0223.
constexpr uint64_t kBlockSave = 0x141cf0210, kBlockSaveResume = 0x141cf0223;
constexpr uint8_t kBlockSavePrologue[19] = {0x48, 0x89, 0x5c, 0x24, 0x10, 0x48, 0x89, 0x7c, 0x24, 0x18,
                                            0x55, 0x48, 0x8d, 0xac, 0x24, 0xd0, 0xfe, 0xff, 0xff};
// DAT_1470683b0: the thread ID of SB's logic task while it runs FUN_141accf80, 0 otherwise (FUN_141add2f0 writes
// GetCurrentThreadId() before the call and 0 after it). The detours go in at a frame where it reads 0.
constexpr uint64_t kLogicThread = 0x1470683b0;

// SB's TSet header (FUN_141a87e50 on FSBActor +0x3e8, FUN_141ab6e10 on the diary): the elements, their count with the
// free ones, the free count (empty when the two are equal), the inline hash or the hash pointer when not null, the
// hash size (a power of two). A bucket's chain goes through each element's next index (-1 ends it).
constexpr size_t kCount = 8, kFree = 0x34, kHashInline = 0x38, kHashPtr = 0x40, kHashSize = 0x48;
// FSBActor's equipped map, TMap<int32 ESBEquipType, FSBItemInstance>: 0x160 bytes an element, the slot at +0, the
// instance at +8 with its ItemAlias FName at instance +0x20, the next index at +0x158 (FUN_141a87e50; FUN_141bdc870
// reads the alias at instance +0x20). The diary's records hold the same elements (FUN_141ab57a0 reads +0x28).
constexpr size_t kEquipped = 0x3e8, kItem = 0x160, kItemAlias = 0x28, kItemNext = 0x158;
// The Boss Challenge diary at client +0x3b98 (block +0x570): the preset map at +0 (0xc8 bytes an element, its key
// byte at +0, its record at +8, the next index at +0xc0), then three records at +0x50, +0x108 and +0x1c0. A record
// holds its item map at +8.
constexpr size_t kDiary = 0x3b98, kPreset = 0xc8, kPresetRecord = 8, kPresetNext = 0xc0, kRecordMap = 8;
constexpr size_t kRecords[] = {0x50, 0x108, 0x1c0};
// Bounds of a map the walk believes; above them it reads as not SB's.
constexpr int32_t kMaxElements = 1 << 16, kMaxHash = 1 << 16;
constexpr size_t kMaxAliases = 256; // The set's room; rows/rows.h's batches add 25 items today.

enum class Verdict : uint8_t { clean, held, bad };
// What a check found: held with the set's index of the alias and where it sat (0 the equipped map; 1 the diary's
// preset records; 2, 3, 4 its records at +0x50, +0x108, +0x1c0).
struct Found {
  Verdict verdict = Verdict::clean;
  int32_t alias = -1, where = -1;
};
inline const char *where_text(int32_t where) {
  switch (where) {
  case 0:
    return "the equipped map";
  case 1:
    return "the diary's preset records";
  case 2:
    return "the diary's +0x50 record";
  case 3:
    return "the diary's +0x108 record";
  case 4:
    return "the diary's +0x1c0 record";
  default:
    return "?";
  }
}

// The set's index of alias, or -1.
inline int32_t match(const uint64_t *names, size_t n, uint64_t alias) {
  for (size_t k = 0; k < n; ++k)
    if (names[k] == alias)
      return int32_t(k);
  return -1;
}

// Every element of the TSet at set (stride bytes an element, its next index at next), bucket by bucket the way
// FUN_141a87e50 walks one bucket. each(element) answers clean to go on. bad: a read failed, or the set does not read
// as one (its counts, its hash, an index out of range, more or fewer elements in the chains than it holds).
template <class Read, class Each> Verdict walk(Read &read, uint64_t set, size_t stride, size_t next, Each &&each) {
  int32_t count = 0, free = 0, size = 0;
  if (!read(set + kCount, &count, sizeof count) || !read(set + kFree, &free, sizeof free))
    return Verdict::bad;
  if (count == free)
    return Verdict::clean;
  uint64_t data = 0, hash = 0;
  if (count < 0 || free < 0 || free > count || count > kMaxElements || !read(set, &data, sizeof data) || !data ||
      !read(set + kHashPtr, &hash, sizeof hash) || !read(set + kHashSize, &size, sizeof size) || size <= 0 ||
      size > kMaxHash || (size & (size - 1)))
    return Verdict::bad;
  if (!hash)
    hash = set + kHashInline;
  int32_t seen = 0;
  for (int32_t b = 0; b < size; ++b) {
    int32_t i = -1;
    if (!read(hash + 4 * uint64_t(b), &i, sizeof i))
      return Verdict::bad;
    while (i != -1) {
      if (i < 0 || i >= count || ++seen > count - free)
        return Verdict::bad;
      const uint64_t e = data + uint64_t(i) * stride;
      if (const Verdict v = each(e); v != Verdict::clean)
        return v;
      if (!read(e + next, &i, sizeof i))
        return Verdict::bad;
    }
  }
  return seen == count - free ? Verdict::clean : Verdict::bad;
}

// The item map at map: held at the first element whose alias is in the set.
template <class Read>
Verdict items(Read &read, uint64_t map, const uint64_t *names, size_t n, int32_t where, Found &f) {
  return walk(read, map, kItem, kItemNext, [&](uint64_t e) {
    uint64_t alias = 0;
    if (!read(e + kItemAlias, &alias, sizeof alias))
      return Verdict::bad;
    if (const int32_t k = match(names, n, alias); k >= 0) {
      f.alias = k;
      f.where = where;
      return Verdict::held;
    }
    return Verdict::clean;
  });
}

// Point A's check: EVE's equipped map at FSBActor actor (0: SB's call runs unchanged).
template <class Read> Found copy_check(Read &read, uint64_t actor, const uint64_t *names, size_t n) {
  Found f;
  if (actor)
    f.verdict = items(read, actor + kEquipped, names, n, 0, f);
  return f;
}

// The diary at diary: its preset records first, then its three records.
template <class Read> Found diary_check(Read &read, uint64_t diary, const uint64_t *names, size_t n) {
  Found f;
  f.verdict = walk(read, diary, kPreset, kPresetNext,
                   [&](uint64_t e) { return items(read, e + kPresetRecord + kRecordMap, names, n, 1, f); });
  for (int32_t k = 0; k < 3 && f.verdict == Verdict::clean; ++k)
    f.verdict = items(read, diary + kRecords[k] + kRecordMap, names, n, 2 + k, f);
  return f;
}

// Point B's check: the diary of the client at client.
template <class Read> Found save_check(Read &read, uint64_t client, const uint64_t *names, size_t n) {
  return diary_check(read, client + kDiary, names, n);
}

// Point A's whole check: copy_check, then the diary it copies into. Its three callers pass client +0x3b98 (0x141cd5b1d
// and 0x141ce45e1 LEA RCX,[RDI+0x3b98]; FUN_141ab4620 adds 0x570 to client +0x3628). Held only while the diary is
// clean: a diary that already holds an SBO alias lets SB's copy run, so a retry dresses EVE in her current gear.
template <class Read> Found copy_gate(Read &read, uint64_t diary, uint64_t actor, const uint64_t *names, size_t n) {
  const Found f = copy_check(read, actor, names, n);
  if (f.verdict != Verdict::held)
    return f;
  const Found d = diary_check(read, diary, names, n);
  return d.verdict == Verdict::clean ? f : d.verdict == Verdict::bad ? d : Found{};
}

// One detour's state, shared by the thread SB calls it on and the worker's log.
struct Point {
  std::atomic<bool> off{false}, faulted{false};
  std::atomic<uint32_t> held{0};
  std::atomic<int32_t> alias{-1}, where{-1};
  // After one call's check (fault: the walk faulted): true when SB's call runs. A fault or a bad map latches the point
  // off: SB's call then always runs.
  bool pass(const Found &f, bool fault) {
    if (off)
      return true;
    if (fault || f.verdict == Verdict::bad) {
      faulted = fault;
      off = true;
      return true;
    }
    if (f.verdict == Verdict::clean)
      return true;
    alias = f.alias;
    where = f.where;
    ++held;
    return false;
  }
};

// Whether the bytes at a point are the pinned build's prologue.
template <size_t N> bool pinned(const uint8_t *bytes, const uint8_t (&prologue)[N]) {
  return !std::memcmp(bytes, prologue, N);
}
// The 12-byte "mov rax, imm64; jmp rax" to target into out, then NOPs up to n bytes (n at least 12).
inline void patch(uint8_t *out, size_t n, uint64_t target) {
  const uint8_t jump[12] = {0x48, 0xb8, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xe0};
  std::memcpy(out, jump, sizeof jump);
  std::memcpy(out + 2, &target, 8);
  std::memset(out + 12, 0x90, n - 12);
}

// How a point's install went.
enum class Install : uint8_t { wait, on, bytes, write, names };
inline const char *install_text(Install s) {
  switch (s) {
  case Install::on:
    return "on";
  case Install::bytes:
    return "refused: SB's bytes there are not build 26123051's";
  case Install::write:
    return "refused: the detour could not be written";
  case Install::names:
    return "refused: the alias set was not made";
  default:
    return "not written yet";
  }
}
// The line logged once both points are written or refused: their state and the set's size.
inline std::string install_line(Install copy, Install save, size_t aliases) {
  return std::string("StellarBladeSetting guard: point A (FUN_141ab6e10) ") + install_text(copy) +
         ", point B (FUN_141cf0210) " + install_text(save) + ", " + std::to_string(aliases) + " SBO aliases";
}
// The line for a point's held calls: how many this run, the last one's alias (its row name) and where it sat.
inline std::string held_line(char point, uint32_t held, const char *alias, int32_t where) {
  char text[300];
  std::snprintf(text, sizeof text,
                "StellarBladeSetting guard: point %c kept SB from writing the file %u time%s this run, the last "
                "while %s held %s",
                point, unsigned(held), held == 1 ? "" : "s", where_text(where), alias ? alias : "?");
  return text;
}

} // namespace sbo::setting_guard
