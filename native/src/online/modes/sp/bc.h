// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Spike, throwaway (branch bc-start-spike, never pushed): a Boss Challenge run started from the loaded save and the way
// back to that save, for coop sp bc (online/modes/sp/commands.lua, which asks for a co-op save first). The native half,
// free of Windows: the guards, the stage map's walk, the arrival and return tests, the answer word and
// coop-status.txt's spbc line. online/modes/sp/bc_game.inc makes the reads and SB's calls on the game thread under its
// own SEH latch, bc_worker.inc takes Lua's requests. tests/native/online/modes/sp/bc_test.cpp checks this file on the
// build machine. Its request, answer and latch pattern follows world/maps/sboxion/sboxion.h, written fresh here.
//
// The start is SB's own Boss Challenge entry 0x141ce4150 (client, &stage key, &preset byte, difficulty byte), as SB's
// Boss Challenge screen calls it at 0x141d6b77d: it looks the key up in the client's stage map (+0x3628), queues SB's
// URL warp into the stage's zone and returns 1, or 0 with no warp. The way back is SB's in-game reload 0x141cf2610
// (client, 0, 0, D, 0, 0) of the entered slot, after six writes taken from SB's own exits: +0x3688 = 0 (0x141cdaad7),
// +0x36f0 = 0 (StartLobby's gate 0x141cca6dd), word +0x3696 = 3 (0x141cdaadd), +0x3b90 = 0 (0x141cdaafc), +0x3ec1 = 0
// (0x141cdab02) and the resource cache's +0x8c1 = 0 (0x141ab4675, inside 0x141ab4620). SB's generic exit 0x141cdaa70
// also zeroes client +0xa4 (0x141cdaaeb) and [0x1470373c8]+0xe4 (0x141cdaaf6); those two are left to the reload's
// apply 0x141cd98a0, which writes both from the save once it loaded. Facts: Bridge
// SBO_survival_protocol/SPIKE_BC_FACTS_2026-12-02.md, re-read with spike_bc_facts.json. Addresses are for Stellar
// Blade's Steam build 26123051.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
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
constexpr uint64_t kCacheByte = 0x8c1;  // u8 of the resource cache the start sets (0x141ab4675 clears it).
constexpr uint64_t kInstanceNg = 0xe4;  // int of the object at [0x1470373c8] the start writes.
// ---- The stage map: TMap data pointer +0, element count +8, inline bits +0x10, heap bits +0x20, bit count +0x28;
// each element 0x48 bytes: key FName +0, value's alias FName +0x10 (value +8), rows pointer +0x18 (value +0x10),
// row count +0x20 (value +0x18).
constexpr size_t kMapNum = 0x08, kMapInlineBits = 0x10, kMapHeapBits = 0x20, kMapNumBits = 0x28;
constexpr size_t kElement = 0x48, kElemKey = 0x00, kElemAlias = 0x10, kElemRows = 0x18, kElemRowCount = 0x20;
constexpr size_t kMaxStages = 64;       // The list keeps this many; more are counted, not listed.
constexpr uint64_t kBackMs = 60000;     // After this long the way back shows as late; the watch goes on.
constexpr uint64_t kSnapMs = 500;       // The status line's plain reads, this often.
constexpr int32_t kInGame = 2, kPlaying = 0xe; // Client +0xa00 in game, +0xb9c playing (game/travel.h's values).

// A pointer that may be read (game/memory.h's plausible, copied: this header stays free of game/).
inline bool ptr_ok(uint64_t p) { return p >= 0x10000 && p < 0x7fffffff0000 && !(p & 7); }

enum class Verb : uint8_t { none, list, start, back };
inline const char *verb_word(Verb v) {
  static const char *const kWords[] = {"none", "list", "start", "back"};
  return size_t(v) < std::size(kWords) ? kWords[size_t(v)] : "?";
}

// Why a request did nothing. off: coop off. build: not the pinned build. fault: this part's latch. client: the
// client or the tables are not made. names: the FName pool is not made. bcrows: the Boss Challenge rows are not ready
// ([[tables+0x20]+0x58] != 1). flow: client +0xa00 is not 2 (in game). phase: +0xb9c is not 0xe (playing). warp: a
// warp is written (+0xa20). camp: the death screen's camp request waits (+0xb60). slot: no entered slot, or another
// slot than at the start (back). run: a Boss Challenge run is on (+0x3688, start). retry: SB's retry is armed
// (+0x36f0). reload: SB's reload runs (+0x2f9c). logic: our EVE is not in the world's actor map. theater: a cutscene
// or talk plays, or its read stopped. photo: SB's photo mode is active. inzone: already in a type-5 zone (start).
// key: no such stage in the list, or not usable. nostart: back with no accepted start. pending: a way back is still
// watched. notrun: back while +0x3688 is 0 (the run is not on). notarena: back outside a type-5 zone (not arrived).
// source: the reload would load from another source than the slot file (+0x3fc8). game: SB's start returned 0.
// stuck: SB's reload returned 0 after the six writes, which stay: quit without saving.
enum class Why : uint8_t { none, off, build, fault, client, names, bcrows, flow, phase, warp, camp, slot, run, retry,
                           reload, logic, theater, photo, inzone, key, nostart, pending, notrun, notarena, source, game,
                           stuck };
inline const char *why_word(Why w) {
  static const char *const kWords[] = {"none",   "off",     "build",  "fault",   "client",  "names",    "bcrows",
                                       "flow",   "phase",   "warp",   "camp",    "slot",    "run",      "retry",
                                       "reload", "logic",   "theater", "photo",  "inzone",  "key",      "nostart",
                                       "pending", "notrun", "notarena", "source", "game",   "stuck"};
  static_assert(std::size(kWords) == size_t(Why::stuck) + 1);
  return size_t(w) < std::size(kWords) ? kWords[size_t(w)] : "?";
}

// What the game thread read in the frame of a step. ready: client and tables made; sub: [tables+0x20] not null;
// rows_ready: byte [[tables+0x20]+0x58]; names: the pool byte. flow +0xa00, phase +0xb9c, warp +0xa20, camp +0xb60,
// slot +0x54, run +0x3688, retry +0x36f0, reload +0x2f9c, source +0x3fc8; logic: our EVE in the actor map; theater:
// the theater read says one plays, or it stopped; photo: SB's photo mode active; type5: 0x141cf7630's answer, called
// only once every guard before it passed.
struct Reads {
  bool ready = false, sub = false, names = false, logic = false, theater = false, photo = false, type5 = false;
  uint8_t rows_ready = 0, run = 0, retry = 0, reload = 0, source = 0, warp = 0, camp = 0;
  int32_t flow = 0, phase = 0, slot = -1;
};

// The guards both steps share before their own: in game, playing, nothing queued, EVE there, no theater, no photo.
inline Why common_guard(const Reads &r) {
  if (r.flow != kInGame)
    return Why::flow;
  if (r.phase != kPlaying)
    return Why::phase;
  if (r.warp)
    return Why::warp;
  if (r.camp)
    return Why::camp;
  if (r.reload)
    return Why::reload;
  if (!r.logic)
    return Why::logic;
  if (r.theater)
    return Why::theater;
  if (r.photo)
    return Why::photo;
  return Why::none;
}
// The first guard of coop sp bc start that fails before the type-5 test, or Why::none. pending: a way back is watched.
inline Why start_plain_guard(const Reads &r, bool pending) {
  if (pending)
    return Why::pending;
  if (!r.ready)
    return Why::client;
  if (!r.names)
    return Why::names;
  if (!r.sub || r.rows_ready != 1)
    return Why::bcrows;
  if (r.slot < 0)
    return Why::slot;
  if (r.run)
    return Why::run;
  if (r.retry)
    return Why::retry;
  return common_guard(r);
}
// The first guard of coop sp bc start that fails, or Why::none. key_ok: the asked stage is in the map now and usable.
inline Why start_guard(const Reads &r, bool pending, bool key_ok) {
  if (const Why w = start_plain_guard(r, pending); w != Why::none)
    return w;
  if (r.type5)
    return Why::inzone;
  if (!key_ok)
    return Why::key;
  return Why::none;
}
// The first guard of coop sp bc back that fails before the type-5 test, or Why::none. started: an accepted start whose
// run the game has not left; slot_before: client +0x54 as the start read it.
inline Why back_plain_guard(const Reads &r, bool started, bool pending, int32_t slot_before) {
  if (!started)
    return Why::nostart;
  if (pending)
    return Why::pending;
  if (!r.ready)
    return Why::client;
  if (r.slot < 0 || r.slot != slot_before)
    return Why::slot;
  if (const Why w = common_guard(r); w != Why::none)
    return w;
  if (r.source)
    return Why::source;
  if (r.run != 1)
    return Why::notrun;
  return Why::none;
}
// The first guard of coop sp bc back that fails, or Why::none: in the arena only.
inline Why back_guard(const Reads &r, bool started, bool pending, int32_t slot_before) {
  if (const Why w = back_plain_guard(r, started, pending, slot_before); w != Why::none)
    return w;
  if (!r.type5)
    return Why::notarena;
  return Why::none;
}

// An FName as SB stores it: comparison index in the low dword, number in the high dword. None is NAME_None's index
// with number 0.
inline bool is_none(uint64_t name, uint32_t none_index) { return uint32_t(name) == none_index && !(name >> 32); }
// A stage of the map is usable when its value names a row alias or holds rows (0x141aba250 takes the alias at value+8,
// else the first row of the array at value+0x10).
inline bool usable(uint64_t alias, int32_t rows, uint32_t none_index) { return !is_none(alias, none_index) || rows > 0; }

// One set element of the stage map: its key, its value's alias, row count and first row, and whether it is usable.
struct Stage {
  uint64_t key = 0, alias = 0, first = 0;
  int32_t rows = 0;
  bool ok = false;
};
// The stage map at map into out (cap at most), read through read(address, out, size) -> bool. seen: the set elements
// counted, cap or not. Returns the stages kept; 0 when the data or the heap bits are no pointer, or a read fails.
template <class Read>
size_t walk_map(Read &&read, uint64_t map, uint32_t none_index, Stage *out, size_t cap, uint32_t &seen) {
  seen = 0;
  uint64_t data = 0, heap_bits = 0;
  int32_t num = 0, numbits = 0;
  if (!read(map, &data, sizeof data) || !read(map + kMapNum, &num, sizeof num) ||
      !read(map + kMapHeapBits, &heap_bits, sizeof heap_bits) || !read(map + kMapNumBits, &numbits, sizeof numbits))
    return 0;
  if (!ptr_ok(data) || num <= 0 || numbits <= 0 || (heap_bits && !ptr_ok(heap_bits)))
    return 0;
  const uint64_t bits = heap_bits ? heap_bits : map + kMapInlineBits; // Inline bits when the heap pointer is 0.
  const int32_t n = num < numbits ? num : numbits;
  size_t kept = 0;
  for (int32_t i = 0; i < n; ++i) {
    uint32_t word = 0;
    if (!read(bits + uint64_t(i >> 5) * 4, &word, sizeof word))
      return kept;
    if (!(word >> (i & 31) & 1))
      continue;
    ++seen;
    if (kept >= cap)
      continue;
    const uint64_t elem = data + uint64_t(i) * kElement;
    Stage s;
    uint64_t rows_at = 0;
    if (!read(elem + kElemKey, &s.key, sizeof s.key) || !read(elem + kElemAlias, &s.alias, sizeof s.alias) ||
        !read(elem + kElemRowCount, &s.rows, sizeof s.rows) || !read(elem + kElemRows, &rows_at, sizeof rows_at))
      return kept;
    if (s.rows > 0 && ptr_ok(rows_at) && !read(rows_at, &s.first, sizeof s.first))
      s.first = 0;
    s.ok = usable(s.alias, s.rows, none_index);
    out[kept++] = s;
  }
  return kept;
}

// The arrival in the arena after an accepted start: the client left playing (the warp's phases; its flow may stay 2),
// then is in game and playing again with EVE there.
inline bool arrived(bool saw_travel, int32_t flow, int32_t phase, bool logic) {
  return saw_travel && flow == kInGame && phase == kPlaying && logic;
}
// The way back after SB's reload was queued: done once the reload was seen under way and is over, with the client in
// game, playing and EVE there; late once kBackMs passed without that (the watch goes on).
enum class Back : uint8_t { wait, done, late };
inline Back back_state(bool seen, bool reloading, int32_t flow, int32_t phase, bool logic, uint64_t elapsed_ms) {
  if (seen && !reloading && flow == kInGame && phase == kPlaying && logic)
    return Back::done;
  return elapsed_ms > kBackMs ? Back::late : Back::wait;
}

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

// The values the status line shows, from the game thread's plain reads (every kSnapMs once asked).
struct Snap {
  int32_t run = -1, step = -1, diff = -1, preset = -1, diary = -1, retry = -1, cache = -1, flow = -1, slot = -1,
          reload = -1, reload_step = -1, ng = -1, ng_instance = -1;
};
// What the steps found: the start's key text, its preset and D, SB's answers, the arrival, the before and after
// values. left: the game left the run on its own (its death screen or result exit, a quit), with no back.
struct Steps {
  std::string key;
  int32_t preset = -1, d = -1, start = -1, back = -1, type5 = -1, d_now = -1, type5_arena = -1;
  int32_t slot_before = -1, ng_before = -1, ngi_before = -1;
  int32_t slot_after = -1, ng_after = -1, ngi_after = -1, d_after = -1, type5_after = -1;
  uint64_t alias_before = 0, alias_after = 0;
  bool arrived = false, returned = false, late = false, left = false;
};

inline std::string num(int32_t v) { return v < 0 ? std::string("-") : std::to_string(v); }
inline std::string hex(uint64_t v) {
  char text[24];
  std::snprintf(text, sizeof text, "%llx", static_cast<unsigned long long>(v));
  return text;
}
// The way back's word: stuck (SB refused the reload), wait, late (past kBackMs, still watched), 1 (done) or late1 (done
// late). The line leaves it out while no back was asked.
inline std::string returned_word(const Steps &t) {
  if (t.back == 0)
    return "stuck";
  if (t.returned)
    return t.late ? "late1" : "1";
  return t.late ? "late" : "wait";
}
// coop-status.txt's spbc line (online/modes/sp/commands.lua shows it):
//   spbc=off                                     (never asked this game run)
//   spbc=fault asks=<a> where=<text>
//   spbc=<verb> asks=<a> why=<word> key=<text> P=<p> D=<d> start=<al> arrived=<0|1> type5arena=<> dnow=<> left=<0|1>
//        on=<> step=<> diff=<> preset=<> diary=<> retry=<> cache=<> flow=<> slot=<> reload=<>/<> a4=<> e4=<>
//        type5=<>[ back=<al> returned=<word> slot=<before>/<after> D=<before>/<after> alias=<before>/<after>
//        a4=<before>/<after> e4=<before>/<after> type5after=<>]
// One line. "-" is a value not read; the aliases are the raw FNames in hex.
inline std::string status_line(uint64_t word, bool faulted, const std::string &where, const Snap &s, const Steps &t) {
  const Answer a = unpack(word);
  const std::string asks = " asks=" + std::to_string(a.asks);
  if (faulted)
    return "spbc=fault" + asks + " where=" + where;
  if (!a.asks)
    return "spbc=off";
  std::string line = std::string("spbc=") + verb_word(a.verb) + asks + " why=" + why_word(a.why) + " key=" +
                     (t.key.empty() ? std::string("-") : t.key) + " P=" + num(t.preset) + " D=" + num(t.d) +
                     " start=" + num(t.start) + " arrived=" + (t.arrived ? "1" : "0") + " type5arena=" +
                     num(t.type5_arena) + " dnow=" + num(t.d_now) + " left=" + (t.left ? "1" : "0") + " on=" +
                     num(s.run) + " step=" + num(s.step) + " diff=" + num(s.diff) + " preset=" + num(s.preset) +
                     " diary=" + num(s.diary) + " retry=" + num(s.retry) + " cache=" + num(s.cache) + " flow=" +
                     num(s.flow) + " slot=" + num(s.slot) + " reload=" + num(s.reload) + "/" + num(s.reload_step) +
                     " a4=" + num(s.ng) + " e4=" + num(s.ng_instance) + " type5=" + num(t.type5);
  if (t.back >= 0)
    line += " back=" + num(t.back) + " returned=" + returned_word(t) + " slot=" + num(t.slot_before) + "/" +
            num(t.slot_after) + " D=" + num(t.d) + "/" + num(t.d_after) + " alias=" + hex(t.alias_before) + "/" +
            (t.returned ? hex(t.alias_after) : std::string("-")) + " a4=" + num(t.ng_before) + "/" +
            num(t.ng_after) + " e4=" + num(t.ngi_before) + "/" + num(t.ngi_after) + " type5after=" +
            num(t.type5_after);
  return line;
}

// One listed stage for the log: "spbc list <n>: <key> alias=<alias> rows=<count> first=<row> usable=<0|1>".
inline std::string list_line(size_t n, const std::string &key, const std::string &alias, int32_t rows,
                             const std::string &first, bool ok) {
  return "spbc list " + std::to_string(n) + ": " + key + " alias=" + alias + " rows=" + std::to_string(rows) +
         " first=" + first + " usable=" + (ok ? "1" : "0");
}

} // namespace coop::spbc
