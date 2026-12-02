// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Spike, throwaway (branch bc-start-spike, never pushed): a Boss Challenge run started from a loaded co-op save and the
// way back to that save, for coop sp bc (online/modes/sp/commands.lua). The native half, free of Windows: the guards,
// the stage list's rows, the answer word and coop-status.txt's spbc line. online/modes/sp/bc_game.inc makes the reads
// and SB's calls on the game thread under its own SEH latch, bc_worker.inc takes Lua's requests.
// tests/native/online/modes/sp/bc_test.cpp checks this file on the build machine. Its layout follows
// world/maps/sboxion/sboxion.h (the same request, answer and latch pattern), written fresh for this module.
//
// The start is SB's own Boss Challenge entry 0x141ce4150 (client, &stage key, &preset byte, difficulty byte), as SB's
// Boss Challenge screen calls it at 0x141d6b77d: it looks the key up in the client's stage map (+0x3628), queues SB's
// URL warp into the stage's zone and returns 1, or 0 with no warp. The way back is SB's in-game reload 0x141cf2610
// (client, 0, 0, D, 0, 0) of the entered slot, after the run flags are put back as SB's generic exit 0x141cdaa70
// writes them (0x141cdaad7 .. 0x141cdab02). Facts: Bridge SBO_survival_protocol/SPIKE_BC_FACTS_2026-12-02.md, re-read
// with spike_bc_facts.json. Addresses are for Stellar Blade's Steam build 26123051.
#pragma once

#include <cstddef>
#include <cstdint>
#include <iterator>
#include <string>

namespace coop::spbc {

// ---- SB's functions and globals, this spike's own (image addresses) ----
constexpr uint64_t kStart = 0x141ce4150;      // Boss Challenge entry: (client, const FName *key, const u8 *preset, u8 D).
constexpr uint64_t kNamesReady = 0x146fb0aaa; // Byte: the FName pool is made once it is not 0.
constexpr uint64_t kNoneIndex = 0x147017b00;  // u32: NAME_None's comparison index at runtime (0 in the image).
constexpr uint64_t kResourceCache = 0x147037418; // The resource cache singleton; its +0x8c1 byte the start sets.
// ---- Client fields (client = u64 [0x1470373f8]) ----
constexpr uint64_t kStageMap = 0x3628;  // TMap stage key -> stage value (data +0, num +8, bits +0x20 or +0x10, numbits +0x28).
constexpr uint64_t kNg = 0xa4;          // int: the newest save's value the start copies here (and to [0x1470373c8]+0xe4).
constexpr uint64_t kStep = 0x3696;      // u8: ESBBossChallengeStep (1 RequestEnter, 3 after a clear); +0x3697 next to it.
constexpr uint64_t kBcDifficulty = 0x3694; // u8: the difficulty the start stored.
constexpr uint64_t kRetry = 0x36f0;     // u8: StartLobby re-enters a run while +0x3688 and this are 1 (0x141cca6dd).
constexpr uint64_t kNgCopy = 0x3b90;    // int: the start's copy of the newest save's value; the generic exit zeroes it.
constexpr uint64_t kLoadout = 0x3ec1;   // u8: the generic exit zeroes it (0x141cdab02).
constexpr uint64_t kReloadQueued = 0x2f98; // u8: SB's reload step.
constexpr uint64_t kCacheByte = 0x8c1;  // u8 of the resource cache the start sets (0x141ab4675 clears it).
constexpr uint64_t kInstanceNg = 0xe4;  // int of the object at [0x1470373c8] the start writes.
// ---- The stage map's element (0x48 bytes) ----
constexpr size_t kElement = 0x48, kElemKey = 0x00, kElemAlias = 0x10, kElemRows = 0x18, kElemRowCount = 0x20;
constexpr size_t kMaxStages = 64;       // The list keeps this many; more are not listed.
constexpr uint64_t kBackMs = 60000;     // The way back is watched this long.
constexpr uint64_t kSnapMs = 500;       // The status line's plain reads, this often.

enum class Verb : uint8_t { none, list, start, back };
inline const char *verb_word(Verb v) {
  static const char *const kWords[] = {"none", "list", "start", "back"};
  return size_t(v) < std::size(kWords) ? kWords[size_t(v)] : "?";
}

// Why a request did nothing. off: coop off. build: not the pinned build. fault: this part's latch. client: the
// client or the tables are not made. names: the FName pool is not made. bcrows: the Boss Challenge rows are not ready
// ([[tables+0x20]+0x58] != 1). flow: client +0xa00 is not 2 (in game). slot: no entered slot, or another slot than
// at the start (back). run: a Boss Challenge run is on (+0x3688). retry: SB's retry is armed (+0x36f0). reload: SB's
// reload runs (+0x2f9c). inzone: already in a type-5 zone. key: no such stage in the list, or not usable. nostart:
// back with no accepted start. source: the reload would load from another source than the slot file (+0x3fc8).
// game: SB's call returned 0.
enum class Why : uint8_t { none, off, build, fault, client, names, bcrows, flow, slot, run, retry, reload, inzone, key,
                           nostart, source, game };
inline const char *why_word(Why w) {
  static const char *const kWords[] = {"none", "off",   "build",  "fault", "client", "names",  "bcrows",  "flow", "slot",
                                       "run",  "retry", "reload", "inzone", "key",   "nostart", "source", "game"};
  static_assert(std::size(kWords) == size_t(Why::game) + 1);
  return size_t(w) < std::size(kWords) ? kWords[size_t(w)] : "?";
}

// What the game thread read in the frame of a step. ready: client and tables made; sub: [tables+0x20] not null;
// rows_ready: byte [[tables+0x20]+0x58]; names: the pool byte. flow +0xa00, slot +0x54, run +0x3688, retry +0x36f0,
// reload +0x2f9c, source +0x3fc8; type5: 0x141cf7630's answer (start only).
struct Reads {
  bool ready = false, sub = false, names = false, type5 = false;
  uint8_t rows_ready = 0, run = 0, retry = 0, reload = 0, source = 0;
  int32_t flow = 0, slot = -1;
};

// The first guard of coop sp bc start that fails, or Why::none. key_ok: the asked stage is in the map now and usable.
inline Why start_guard(const Reads &r, bool key_ok) {
  if (!r.ready)
    return Why::client;
  if (!r.names)
    return Why::names;
  if (!r.sub || r.rows_ready != 1)
    return Why::bcrows;
  if (r.flow != 2)
    return Why::flow;
  if (r.slot < 0)
    return Why::slot;
  if (r.run)
    return Why::run;
  if (r.retry)
    return Why::retry;
  if (r.reload)
    return Why::reload;
  if (r.type5)
    return Why::inzone;
  if (!key_ok)
    return Why::key;
  return Why::none;
}
// The first guard of coop sp bc back that fails, or Why::none. started: an accepted start this game run; slot_before:
// client +0x54 as the start read it.
inline Why back_guard(const Reads &r, bool started, int32_t slot_before) {
  if (!started)
    return Why::nostart;
  if (!r.ready)
    return Why::client;
  if (r.flow != 2)
    return Why::flow;
  if (r.slot < 0 || r.slot != slot_before)
    return Why::slot;
  if (r.reload)
    return Why::reload;
  if (r.source)
    return Why::source;
  return Why::none;
}

// An FName as SB stores it: comparison index in the low dword, number in the high dword. None is NAME_None's index
// with number 0.
inline bool is_none(uint64_t name, uint32_t none_index) { return uint32_t(name) == none_index && !(name >> 32); }
// A stage of the map is usable when its value names a row alias or holds rows (0x141aba250 takes the alias at value+8,
// else the first row of the array at value+0x10).
inline bool usable(uint64_t alias, int32_t rows, uint32_t none_index) { return !is_none(alias, none_index) || rows > 0; }

// A request as the worker hands it to the game thread.
struct Ask {
  uint32_t asks = 0;
  Verb verb = Verb::none;
  uint32_t stage = 0; // start: the stage's number in the last list.
  uint8_t preset = 0; // start: 0 LastSaveSlot, 1 Maximum, 2 MaximumWithNewGamePlus, 3 Minimum.
};
// The answer to the last request handled, one word: asks 32-63, verb 8-15, why 0-7.
struct Answer {
  uint32_t asks = 0;
  Verb verb = Verb::none;
  Why why = Why::none;
};
inline uint64_t pack(const Answer &a) { return uint64_t(a.asks) << 32 | uint64_t(a.verb) << 8 | uint64_t(a.why); }
inline Answer unpack(uint64_t w) {
  Answer a;
  a.asks = uint32_t(w >> 32), a.verb = Verb(w >> 8 & 0xff), a.why = Why(w & 0xff);
  return a;
}

// The values the status line shows, from the game thread's plain reads (every kSnapMs once asked) and the step reads.
struct Snap {
  int32_t run = -1, step = -1, diff = -1, preset = -1, diary = -1, retry = -1, cache = -1, flow = -1, slot = -1,
          reload = -1, queued = -1, ng = -1, ng_instance = -1;
};
// What the steps found: the start's key text, its preset and D, SB's answers, the before and after values.
struct Steps {
  std::string key;
  int32_t preset = -1, d = -1, start = -1, back = -1, type5 = -1, d_now = -1;
  int32_t slot_before = -1, ng_before = -1, ngi_before = -1;
  int32_t slot_after = -1, ng_after = -1, ngi_after = -1, d_after = -1, type5_after = -1;
  bool returned = false, timed_out = false;
};

inline std::string num(int32_t v) { return v < 0 ? std::string("-") : std::to_string(v); }
// coop-status.txt's spbc line (online/modes/sp/commands.lua shows it):
//   spbc=off                                     (never asked this game run)
//   spbc=fault asks=<a> where=<text>
//   spbc=<verb> asks=<a> why=<word> key=<text> P=<p> D=<d> start=<al> on=<> step=<> diff=<> preset=<> diary=<>
//        retry=<> cache=<> flow=<> slot=<> reload=<>/<> a4=<> e4=<> type5=<> dnow=<>[ back=<al> returned=<0|1>
//        slot=<before>/<after> D=<before>/<after> a4=<before>/<after> e4=<before>/<after> type5after=<>]
// One line. "-" is a value not read.
inline std::string status_line(uint64_t word, bool faulted, const std::string &where, const Snap &s, const Steps &t) {
  const Answer a = unpack(word);
  const std::string asks = " asks=" + std::to_string(a.asks);
  if (faulted)
    return "spbc=fault" + asks + " where=" + where;
  if (!a.asks)
    return "spbc=off";
  std::string line = std::string("spbc=") + verb_word(a.verb) + asks + " why=" + why_word(a.why) +
                     " key=" + (t.key.empty() ? std::string("-") : t.key) + " P=" + num(t.preset) + " D=" + num(t.d) +
                     " start=" + num(t.start) + " on=" + num(s.run) + " step=" + num(s.step) + " diff=" + num(s.diff) +
                     " preset=" + num(s.preset) + " diary=" + num(s.diary) + " retry=" + num(s.retry) +
                     " cache=" + num(s.cache) + " flow=" + num(s.flow) + " slot=" + num(s.slot) + " reload=" +
                     num(s.reload) + "/" + num(s.queued) + " a4=" + num(s.ng) + " e4=" + num(s.ng_instance) +
                     " type5=" + num(t.type5) + " dnow=" + num(t.d_now);
  if (t.back >= 0)
    line += " back=" + num(t.back) + " returned=" + (t.timed_out ? std::string("timeout") : num(int32_t(t.returned))) +
            " slot=" + num(t.slot_before) + "/" + num(t.slot_after) + " D=" + num(t.d) + "/" + num(t.d_after) +
            " a4=" + num(t.ng_before) + "/" + num(t.ng_after) + " e4=" + num(t.ngi_before) + "/" + num(t.ngi_after) +
            " type5after=" + num(t.type5_after);
  return line;
}

// One listed stage for the log: "spbc list <n>: <key> alias=<alias> rows=<count> first=<row> usable=<0|1>".
inline std::string list_line(size_t n, const std::string &key, const std::string &alias, int32_t rows,
                             const std::string &first, bool ok) {
  return "spbc list " + std::to_string(n) + ": " + key + " alias=" + alias + " rows=" + std::to_string(rows) +
         " first=" + first + " usable=" + (ok ? "1" : "0");
}

} // namespace coop::spbc
