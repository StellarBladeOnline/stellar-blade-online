// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).

namespace coop::pose {
namespace {
// ---- Spike, throwaway: coop sp bc (online/modes/sp/bc.h), the game thread's reads and SB's calls ----
// The worker hands over a request with its number; the next frame takes it with try_lock only and runs its step in
// that frame, out of line under this part's own latch. Once a request was taken, the frame also makes the status
// line's plain reads every spbc::kSnapMs and watches the way back. The first fault ends the part for the run. After
// coop off the tick is not called.
// SB's functions, each called as SB's own code calls it: the Boss Challenge entry 0x141ce4150 (spbc::kStart; RCX the
// client, RDX and R8 pointers into this frame, R9B the difficulty, as 0x141d6b77d passes them), the type-5 test
// 0x141cf7630 (client; game/sbo.h kIsType5), the difficulty of an alias 0x141cf41e0 (FName by value; kDifficultyOf)
// and the in-game reload 0x141cf2610 (client, 0, 0, D, 0, 0; kReloadSave).
using SpbcStartCall = uint8_t (*)(void *client, const uint64_t *key, const uint8_t *preset, uint8_t difficulty);
using SpbcIsType5 = uint8_t (*)(void *client);
using SpbcDifficultyOf = uint8_t (*)(uint64_t alias);
using SpbcReload = uint8_t (*)(void *client, uint64_t, uint64_t, uint8_t difficulty, uint8_t, uint8_t);
std::atomic<bool> spbc_faulted{false};
std::atomic<uint64_t> spbc_fault_code{0}, spbc_fault_rva{0}, spbc_fault_address{0};
std::mutex spbc_m;      // The worker's request.
spbc::Ask spbc_ask;     // Under spbc_m.
std::atomic<uint64_t> spbc_done{0}; // The answer to the last request handled (spbc::pack).
std::mutex spbc_view_m; // The status line's values.
spbc::Snap spbc_snap;   // Under spbc_view_m.
spbc::Steps spbc_steps; // Under spbc_view_m.
// The last list, written by the game thread before the list's answer word; the worker logs it once the word changed.
struct SpbcStage {
  uint64_t key = 0, alias = 0, first = 0;
  int32_t rows = 0;
  bool ok = false;
  char key_text[64] = {}, alias_text[64] = {}, first_text[64] = {};
};
SpbcStage spbc_stages[spbc::kMaxStages];
SpbcStage spbc_recheck[spbc::kMaxStages]; // The start's own read of the map, without texts.
std::atomic<uint32_t> spbc_stage_count{0}, spbc_stage_total{0};
// The game thread's own.
uint32_t spbc_taken = 0;
bool spbc_started = false, spbc_back_pending = false, spbc_back_seen = false;
uint64_t spbc_back_t0 = 0, spbc_snap_next = 0;
int32_t spbc_slot_before = -1;
uint8_t spbc_d = 0;

uintptr_t spbc_global(uint64_t where) { return at<uintptr_t>(base + (where - game::kImageBase)); }
uint32_t spbc_none_index() { return at<uint32_t>(base + (spbc::kNoneIndex - game::kImageBase)); }
// An FName's text from SB's pool (game/pilot.h's fname), "?" when it does not read.
void spbc_text(uint64_t name, char *out, size_t cap) {
  size_t n = 0;
  const auto read = [](uint64_t at_, void *dst, size_t size) {
    std::memcpy(dst, reinterpret_cast<const void *>(at_), size);
    return true;
  };
  if (!pilot::fname(read, base + (pilot::kNamePool - game::kImageBase), uint32_t(name), uint32_t(name >> 32), out, cap,
                    n)) {
    std::snprintf(out, cap, "?%u_%u", unsigned(uint32_t(name)), unsigned(uint32_t(name >> 32)));
  }
}
// The guards' plain reads, in one frame. 0x141cf7630 is called by the start step only, once the other guards pass.
spbc::Reads spbc_reads(uintptr_t client) {
  spbc::Reads r;
  const uintptr_t tables = spbc_global(travel::kTablesAt);
  r.ready = game::plausible(client) && game::plausible(tables);
  r.names = at<uint8_t>(base + (spbc::kNamesReady - game::kImageBase)) != 0;
  if (!r.ready)
    return r;
  const uintptr_t sub = at<uintptr_t>(tables + 0x20); // [tables+0x20]: the zone table the start tests (0x141ce4212).
  r.sub = game::plausible(sub);
  r.rows_ready = r.sub ? at<uint8_t>(sub + 0x58) : 0;   // 1 once the BC row reader 0x141ae8950 answers.
  r.flow = at<int32_t>(client + travel::kFlow);         // +0xa00: 2 in game; the reload refuses 1.
  r.slot = at<int32_t>(client + slot::kEntered);        // +0x54: the entered slot.
  r.run = at<uint8_t>(client + sbo::kBc);               // +0x3688: a run is on.
  r.retry = at<uint8_t>(client + spbc::kRetry);         // +0x36f0: StartLobby's retry.
  r.reload = at<uint8_t>(client + slot::kReloading);    // +0x2f9c: SB's reload under way.
  r.source = at<uint8_t>(client + sbo::kNoReturnA);     // +0x3fc8: the reload's other source.
  return r;
}
// The stage map client+0x3628 into out: each set element's key, its value's alias (+0x08) and row count (+0x18), the
// first row's name. Texts are made when asked (the list). Returns the stages kept.
uint32_t spbc_read_map(uintptr_t client, SpbcStage *out, bool texts) {
  const uintptr_t map = client + spbc::kStageMap;
  const uintptr_t data = at<uintptr_t>(map);
  const int32_t num = at<int32_t>(map + 0x08);
  const uintptr_t heap_bits = at<uintptr_t>(map + 0x20);
  const uintptr_t bits = heap_bits ? heap_bits : map + 0x10; // Inline bits when the heap pointer is 0.
  const int32_t numbits = at<int32_t>(map + 0x28);
  const uint32_t none = spbc_none_index();
  uint32_t kept = 0, seen = 0;
  if (!game::plausible(data) || num <= 0 || numbits <= 0 || (heap_bits && !game::plausible(heap_bits)))
    return 0;
  const int32_t n = num < numbits ? num : numbits;
  for (int32_t i = 0; i < n; ++i) {
    if (!(at<uint32_t>(bits + uintptr_t(i >> 5) * 4) >> (i & 31) & 1))
      continue;
    ++seen;
    if (kept >= spbc::kMaxStages)
      continue;
    const uintptr_t elem = data + uintptr_t(i) * spbc::kElement;
    SpbcStage &s = out[kept++];
    s.key = at<uint64_t>(elem + spbc::kElemKey);
    s.alias = at<uint64_t>(elem + spbc::kElemAlias);
    s.rows = at<int32_t>(elem + spbc::kElemRowCount);
    const uintptr_t rows = at<uintptr_t>(elem + spbc::kElemRows);
    s.first = s.rows > 0 && game::plausible(rows) ? at<uint64_t>(rows) : 0;
    s.ok = spbc::usable(s.alias, s.rows, none);
    if (texts) {
      spbc_text(s.key, s.key_text, sizeof s.key_text);
      if (spbc::is_none(s.alias, none))
        std::snprintf(s.alias_text, sizeof s.alias_text, "None");
      else
        spbc_text(s.alias, s.alias_text, sizeof s.alias_text);
      if (s.first)
        spbc_text(s.first, s.first_text, sizeof s.first_text);
      else
        std::snprintf(s.first_text, sizeof s.first_text, "-");
    }
  }
  spbc_stage_total = seen;
  return kept;
}
// The status line's plain reads.
void spbc_read_snap(uintptr_t client) {
  spbc::Snap s;
  const uintptr_t cache = spbc_global(spbc::kResourceCache);
  const uintptr_t instance = spbc_global(game::kGlobalsBlock); // [0x1470373c8]: its +0xe4 the start writes.
  s.run = at<uint8_t>(client + sbo::kBc);
  s.step = at<uint8_t>(client + spbc::kStep);
  s.diff = at<uint8_t>(client + spbc::kBcDifficulty);
  s.preset = at<uint8_t>(client + sbo::kBcPreset);
  s.diary = at<uint8_t>(client + sbo::kSkipDiary);
  s.retry = at<uint8_t>(client + spbc::kRetry);
  s.cache = game::plausible(cache) ? at<uint8_t>(cache + spbc::kCacheByte) : -1;
  s.flow = at<int32_t>(client + travel::kFlow);
  s.slot = at<int32_t>(client + slot::kEntered);
  s.reload = at<uint8_t>(client + slot::kReloading);
  s.queued = at<uint8_t>(client + spbc::kReloadQueued);
  s.ng = at<int32_t>(client + spbc::kNg);
  s.ng_instance = game::plausible(instance) ? at<int32_t>(instance + spbc::kInstanceNg) : -1;
  if (spbc_view_m.try_lock()) {
    spbc_snap = s;
    spbc_view_m.unlock();
  }
}
// coop sp bc list: the stage map with texts.
__declspec(noinline) spbc::Why spbc_list() {
  const uintptr_t client = spbc_global(travel::kClientAt);
  const spbc::Reads r = spbc_reads(client);
  if (!r.ready)
    return spbc::Why::client;
  if (!r.names)
    return spbc::Why::names;
  spbc_stage_count = spbc_read_map(client, spbc_stages, true);
  return spbc::Why::none;
}
// coop sp bc start: the guards, then SB's entry with the listed key, in this frame.
__declspec(noinline) spbc::Why spbc_start(const spbc::Ask &ask) {
  const uintptr_t client = spbc_global(travel::kClientAt);
  spbc::Reads r = spbc_reads(client);
  bool key_ok = false;
  uint64_t key = 0;
  const uint32_t listed = spbc_stage_count;
  if (r.ready && r.names && ask.stage < listed) {
    key = spbc_stages[ask.stage].key;
    // The key must be in the map now and usable: read the map again (no texts) and look for it.
    const uint32_t now = spbc_read_map(client, spbc_recheck, false);
    for (uint32_t i = 0; i < now && !key_ok; ++i)
      key_ok = spbc_recheck[i].key == key && spbc_recheck[i].ok;
  }
  // The type-5 test only once the guards before it pass (it reads the client's zone row).
  spbc::Why why = spbc::start_guard(r, true);
  if (why == spbc::Why::none || why == spbc::Why::inzone) {
    r.type5 = game_function<SpbcIsType5>(sbo::kIsType5)(reinterpret_cast<void *>(client)) != 0;
  }
  why = spbc::start_guard(r, key_ok);
  spbc::Steps t;
  t.key = ask.stage < listed ? spbc_stages[ask.stage].key_text : "-";
  t.preset = ask.preset;
  t.type5 = r.type5 ? 1 : 0;
  if (why != spbc::Why::none) {
    std::lock_guard<std::mutex> lock(spbc_view_m);
    spbc_steps = t;
    return why;
  }
  // D: the story difficulty, read once, before the start (the full save reads it the same way, 0x141ce85d3).
  const uint8_t d = game_function<SpbcDifficultyOf>(sbo::kDifficultyOf)(at<uint64_t>(client + sbo::kDifficultyAlias));
  const uintptr_t instance = spbc_global(game::kGlobalsBlock);
  t.d = d;
  t.d_now = d;
  t.slot_before = r.slot;
  t.ng_before = at<int32_t>(client + spbc::kNg);
  t.ngi_before = game::plausible(instance) ? at<int32_t>(instance + spbc::kInstanceNg) : -1;
  // The key and the preset live in this frame: the start reads both again after its warp (0x141ce4293, 0x141ce42a4).
  const uint64_t stage_key = key;
  const uint8_t preset = ask.preset;
  const uint8_t al = game_function<SpbcStartCall>(spbc::kStart)(reinterpret_cast<void *>(client), &stage_key, &preset, d);
  t.start = al;
  if (al == 1) {
    // Skip the first type-5 tick's diary and settings save (0x141cd5aca), as SBO Xion does after its warp.
    *reinterpret_cast<uint8_t *>(client + sbo::kSkipDiary) = 1;
    spbc_started = true;
    spbc_slot_before = r.slot;
    spbc_d = d;
  }
  {
    std::lock_guard<std::mutex> lock(spbc_view_m);
    spbc_steps = t;
  }
  return al == 1 ? spbc::Why::none : spbc::Why::game;
}
// coop sp bc back: the guards, the run flags put back as SB's generic exit writes them, then SB's reload, in this frame.
__declspec(noinline) spbc::Why spbc_back() {
  const uintptr_t client = spbc_global(travel::kClientAt);
  const spbc::Reads r = spbc_reads(client);
  const spbc::Why why = spbc::back_guard(r, spbc_started, spbc_slot_before);
  if (why != spbc::Why::none)
    return why;
  *reinterpret_cast<uint8_t *>(client + sbo::kBc) = 0;        // +0x3688 = 0 (0x141ce46cf, 0x141cdaad7).
  *reinterpret_cast<uint8_t *>(client + spbc::kRetry) = 0;    // +0x36f0 = 0 (StartLobby's gate 0x141cca6dd).
  *reinterpret_cast<uint16_t *>(client + spbc::kStep) = 0x0003; // +0x3696 = 3, +0x3697 = 0 (0x141cdaadd).
  *reinterpret_cast<int32_t *>(client + spbc::kNgCopy) = 0;   // +0x3b90 = 0 (0x141cdaafc).
  *reinterpret_cast<uint8_t *>(client + spbc::kLoadout) = 0;  // +0x3ec1 = 0 (0x141cdab02).
  if (const uintptr_t cache = spbc_global(spbc::kResourceCache); game::plausible(cache))
    *reinterpret_cast<uint8_t *>(cache + spbc::kCacheByte) = 0; // [rc]+0x8c1 = 0 (0x141ab4675).
  const uint8_t back = game_function<SpbcReload>(sbo::kReloadSave)(reinterpret_cast<void *>(client), 0, 0, spbc_d, 0, 0);
  {
    std::lock_guard<std::mutex> lock(spbc_view_m);
    spbc_steps.back = back;
  }
  if (back != 1)
    return spbc::Why::game;
  spbc_back_pending = true;
  spbc_back_seen = false;
  spbc_back_t0 = GetTickCount64();
  return spbc::Why::none;
}
// The way back's end: SB's reload seen under way, then done with the client in game and playing. Then the after reads.
__declspec(noinline) void spbc_watch_back(uintptr_t client) {
  const uint8_t reloading = at<uint8_t>(client + slot::kReloading);
  const int32_t flow = at<int32_t>(client + travel::kFlow);
  const int32_t phase = at<int32_t>(client + travel::kPhase);
  if (reloading)
    spbc_back_seen = true;
  const bool timed_out = GetTickCount64() - spbc_back_t0 > spbc::kBackMs;
  if (!timed_out && !(spbc_back_seen && !reloading && flow == travel::kInGame && phase == travel::kPlaying))
    return;
  spbc_back_pending = false;
  std::lock_guard<std::mutex> lock(spbc_view_m);
  if (timed_out) {
    spbc_steps.timed_out = true;
    return;
  }
  const uintptr_t instance = spbc_global(game::kGlobalsBlock);
  spbc_steps.returned = true;
  spbc_steps.slot_after = at<int32_t>(client + slot::kEntered);
  spbc_steps.ng_after = at<int32_t>(client + spbc::kNg);
  spbc_steps.ngi_after = game::plausible(instance) ? at<int32_t>(instance + spbc::kInstanceNg) : -1;
  spbc_steps.type5_after = game_function<SpbcIsType5>(sbo::kIsType5)(reinterpret_cast<void *>(client)) != 0;
  spbc_steps.d_after =
      game_function<SpbcDifficultyOf>(sbo::kDifficultyOf)(at<uint64_t>(client + sbo::kDifficultyAlias));
  spbc_started = false;
}
__declspec(noinline) void spbc_frame(const spbc::Ask &ask, bool fresh, spbc::Answer &a) {
  if (fresh)
    a.why = ask.verb == spbc::Verb::list ? spbc_list() : ask.verb == spbc::Verb::start ? spbc_start(ask) : spbc_back();
  const uintptr_t client = spbc_global(travel::kClientAt);
  if (!game::plausible(client))
    return;
  if (spbc_back_pending)
    spbc_watch_back(client);
  if (const uint64_t now = GetTickCount64(); now >= spbc_snap_next) {
    spbc_snap_next = now + spbc::kSnapMs;
    spbc_read_snap(client);
  }
}
// Each frame on the pinned build before coop off until the latch, once any request came: a new request runs once,
// then the reads of the status line and the watch of the way back.
void spbc_tick() {
  spbc::Ask ask;
  if (spbc_m.try_lock()) {
    ask = spbc_ask;
    spbc_m.unlock();
  } else {
    ask.asks = spbc_taken; // Busy: no new request this frame.
  }
  if (!ask.asks)
    return;
  const bool fresh = ask.asks != spbc_taken;
  spbc_taken = ask.asks;
  spbc::Answer a;
  a.asks = ask.asks, a.verb = ask.verb, a.why = spbc::Why::fault; // What a fault leaves.
  __try {
    spbc_frame(ask, fresh, a);
  } __except (fault_filter(GetExceptionInformation(), spbc_fault_code, spbc_fault_rva, spbc_fault_address)) {
    spbc_faulted = true;
  }
  if (fresh || spbc_faulted)
    spbc_done = spbc::pack(a);
}
} // namespace
} // namespace coop::pose
