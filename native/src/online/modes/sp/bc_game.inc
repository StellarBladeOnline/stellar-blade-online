// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).

namespace coop::pose {
namespace {
// ---- Spike, throwaway: coop sp bc (online/modes/sp/bc.h), the game thread's reads and SB's calls ----
// The worker hands over a request with its number; the next frame takes it with try_lock only and runs its step in
// that frame, out of line under this part's own latch. Once a request was taken, each frame also watches the arrival,
// the game leaving the run on its own and the way back. Every spbc::kSnapMs it makes the status line's plain reads.
// Every game read and SB call goes into locals first; spbc_view_m is taken only to copy them (no game read under it,
// so a fault never leaves it held). The first fault ends the part for the run. After coop off the tick is not called.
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
std::mutex spbc_view_m; // The status line's values: copies only.
spbc::Snap spbc_snap;   // Under spbc_view_m.
spbc::Steps spbc_steps; // Under spbc_view_m.
// The last list with its texts, written by the game thread before the list's answer word; the worker logs it once the
// word changed (the next list is asked only after that line).
struct SpbcStage {
  spbc::Stage s;
  char key_text[64] = {}, alias_text[64] = {}, first_text[64] = {};
};
SpbcStage spbc_stages[spbc::kMaxStages];
spbc::Stage spbc_recheck[spbc::kMaxStages]; // The start's own read of the map, without texts.
std::atomic<uint32_t> spbc_stage_count{0}, spbc_stage_total{0};
// The game thread's own.
uint32_t spbc_taken = 0;
spbc::Steps spbc_mine; // The game thread's Steps; copied to spbc_steps after each change.
bool spbc_started = false, spbc_arrive_pending = false, spbc_saw_travel = false;
bool spbc_back_pending = false, spbc_back_seen = false;
// Set while SB's start or the way back's writes and reload run: a fault then may leave the run flags half written.
std::atomic<bool> spbc_writing{false};
uint64_t spbc_back_t0 = 0, spbc_snap_next = 0;
int32_t spbc_slot_before = -1;
uint8_t spbc_d = 0;

uintptr_t spbc_global(uint64_t where) { return at<uintptr_t>(base + (where - game::kImageBase)); }
uint32_t spbc_none_index() { return at<uint32_t>(base + (spbc::kNoneIndex - game::kImageBase)); }
// A plain read for spbc::walk_map and pilot::fname: a fault is the latch's.
bool spbc_read(uint64_t from, void *out, size_t n) {
  std::memcpy(out, reinterpret_cast<const void *>(from), n);
  return true;
}
// An FName's text from SB's pool (game/pilot.h's fname), ?<index>_<number> when it does not read.
void spbc_text(uint64_t name, char *out, size_t cap) {
  size_t n = 0;
  if (!pilot::fname(spbc_read, base + (pilot::kNamePool - game::kImageBase), uint32_t(name), uint32_t(name >> 32), out,
                    cap, n))
    std::snprintf(out, cap, "?%u_%u", unsigned(uint32_t(name)), unsigned(uint32_t(name >> 32)));
}
// Our EVE in the world's actor map, found as SB's save 0x141ce8050 finds her (sboxion_reads does the same).
bool spbc_logic(uintptr_t client) {
  const uintptr_t world = spbc_global(travel::kWorldAt);
  if (!game::plausible(world))
    return false;
  const uintptr_t actors = at<uintptr_t>(world + travel::kActors); // World +0xc8: the actor manager.
  return game::plausible(actors) && game_function<FindFsb>(kFindFsb)(reinterpret_cast<void *>(actors),
                                                                    at<int32_t>(client + slot::kPlayerGuid));
}
// The guards' plain reads, in one frame. 0x141cf7630 is called by the steps only, once the guards before it pass.
spbc::Reads spbc_reads(uintptr_t client) {
  spbc::Reads r;
  const uintptr_t tables = spbc_global(travel::kTablesAt);
  r.ready = game::plausible(client) && game::plausible(tables) && game::plausible(spbc_global(travel::kWorldAt));
  r.names = at<uint8_t>(base + (spbc::kNamesReady - game::kImageBase)) != 0;
  if (!r.ready)
    return r;
  const uintptr_t sub = at<uintptr_t>(tables + 0x20); // [tables+0x20]: the zone table the start tests (0x141ce4212).
  r.sub = game::plausible(sub);
  r.rows_ready = r.sub ? at<uint8_t>(sub + 0x58) : 0;   // 1 once the BC row reader 0x141ae8950 answers.
  r.flow = at<int32_t>(client + travel::kFlow);         // +0xa00: 2 in game; the reload refuses 1.
  r.phase = at<int32_t>(client + travel::kPhase);       // +0xb9c: 0xe playing.
  r.warp = at<uint8_t>(client + travel::kWarp);         // +0xa20: a warp is written.
  r.camp = at<uint8_t>(client + travel::kAsked);        // +0xb60: the death screen's camp request.
  r.slot = at<int32_t>(client + slot::kEntered);        // +0x54: the entered slot.
  r.run = at<uint8_t>(client + sbo::kBc);               // +0x3688: a run is on.
  r.retry = at<uint8_t>(client + spbc::kRetry);         // +0x36f0: StartLobby's retry.
  r.reload = at<uint8_t>(client + slot::kReloading);    // +0x2f9c: SB's reload under way.
  r.source = at<uint8_t>(client + sbo::kNoReturnA);     // +0x3fc8: the reload's other source.
  r.logic = spbc_logic(client);
  r.theater = theater_was.plays || theater_faulted;     // theater_game.inc's last read, or its fault.
  const uintptr_t photo = spbc_global(fight::kPhotoMode); // Read from its global, never made (its getter allocates).
  r.photo = game::plausible(photo) && at<uint8_t>(photo + fight::kPhotoActive);
  return r;
}
void spbc_publish() {
  std::lock_guard<std::mutex> lock(spbc_view_m);
  spbc_steps = spbc_mine;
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
  s.reload_step = at<int32_t>(client + sbo::kReloadStep); // The int +0x2f98: SB's reload step (1 queued, 2, 3).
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
  spbc::Stage found[spbc::kMaxStages];
  uint32_t seen = 0;
  const size_t n = spbc::walk_map(spbc_read, client + spbc::kStageMap, spbc_none_index(), found, spbc::kMaxStages, seen);
  const uint32_t none = spbc_none_index();
  for (size_t i = 0; i < n; ++i) {
    SpbcStage &d = spbc_stages[i];
    d.s = found[i];
    spbc_text(d.s.key, d.key_text, sizeof d.key_text);
    if (spbc::is_none(d.s.alias, none))
      std::snprintf(d.alias_text, sizeof d.alias_text, "None");
    else
      spbc_text(d.s.alias, d.alias_text, sizeof d.alias_text);
    if (d.s.first)
      spbc_text(d.s.first, d.first_text, sizeof d.first_text);
    else
      std::snprintf(d.first_text, sizeof d.first_text, "-");
  }
  spbc_stage_total = seen;
  spbc_stage_count = uint32_t(n);
  return spbc::Why::none;
}
// coop sp bc start: the guards, then SB's entry with the listed key, in this frame.
__declspec(noinline) spbc::Why spbc_start(const spbc::Ask &ask) {
  const uintptr_t client = spbc_global(travel::kClientAt);
  spbc::Reads r = spbc_reads(client);
  spbc::Steps t;
  t.preset = ask.preset;
  const uint32_t listed = spbc_stage_count;
  t.key = ask.stage < listed ? spbc_stages[ask.stage].key_text : "-";
  spbc::Why why = spbc::start_plain_guard(r, spbc_back_pending);
  bool key_ok = false;
  uint64_t key = 0;
  if (why == spbc::Why::none) {
    // The type-5 test only once every guard before it passes (it reads the client's zone row).
    r.type5 = game_function<SpbcIsType5>(sbo::kIsType5)(reinterpret_cast<void *>(client)) != 0;
    t.type5 = r.type5 ? 1 : 0;
    // The key must be in the map now and usable: read the map again (no texts) and look for it.
    if (ask.stage < listed) {
      key = spbc_stages[ask.stage].s.key;
      uint32_t seen = 0;
      const size_t now =
          spbc::walk_map(spbc_read, client + spbc::kStageMap, spbc_none_index(), spbc_recheck, spbc::kMaxStages, seen);
      for (size_t i = 0; i < now && !key_ok; ++i)
        key_ok = spbc_recheck[i].key == key && spbc_recheck[i].ok;
    }
    why = spbc::start_guard(r, spbc_back_pending, key_ok);
  }
  if (why != spbc::Why::none) {
    if (!spbc_started) { // A refusal never hides a run still on.
      spbc_mine = t;
      spbc_publish();
    }
    return why;
  }
  // D and the raw alias: the story difficulty, read once, before the start (the full save reads it the same way,
  // 0x141ce85d3).
  t.alias_before = at<uint64_t>(client + sbo::kDifficultyAlias);
  const uint8_t d = game_function<SpbcDifficultyOf>(sbo::kDifficultyOf)(t.alias_before);
  const uintptr_t instance = spbc_global(game::kGlobalsBlock);
  t.d = d;
  t.slot_before = r.slot;
  t.ng_before = at<int32_t>(client + spbc::kNg);
  t.ngi_before = game::plausible(instance) ? at<int32_t>(instance + spbc::kInstanceNg) : -1;
  // The key and the preset live in this frame: the start reads both again after its warp (0x141ce4293, 0x141ce42a4).
  const uint64_t stage_key = key;
  const uint8_t preset = ask.preset;
  spbc_writing = true;
  const uint8_t al = game_function<SpbcStartCall>(spbc::kStart)(reinterpret_cast<void *>(client), &stage_key, &preset, d);
  spbc_writing = false;
  t.start = al;
  if (al == 1) {
    // Skip the first type-5 tick's diary and settings save (0x141cd5aca), as SBO Xion does after its warp. A respawn
    // in the arena clears it again (0x141cdf262); the status line shows diary=.
    *reinterpret_cast<uint8_t *>(client + sbo::kSkipDiary) = 1;
    spbc_started = true;
    spbc_arrive_pending = true;
    spbc_saw_travel = false;
    spbc_slot_before = r.slot;
    spbc_d = d;
  }
  spbc_mine = t;
  spbc_publish();
  return al == 1 ? spbc::Why::none : spbc::Why::game;
}
// coop sp bc back: in the arena only, the guards, the six writes (bc.h), then SB's reload, in this frame.
__declspec(noinline) spbc::Why spbc_back() {
  const uintptr_t client = spbc_global(travel::kClientAt);
  spbc::Reads r = spbc_reads(client);
  spbc::Why why = spbc::back_plain_guard(r, spbc_started, spbc_back_pending, spbc_slot_before);
  if (why == spbc::Why::none) {
    r.type5 = game_function<SpbcIsType5>(sbo::kIsType5)(reinterpret_cast<void *>(client)) != 0;
    why = spbc::back_guard(r, spbc_started, spbc_back_pending, spbc_slot_before);
  }
  if (why != spbc::Why::none)
    return why;
  spbc_writing = true;
  *reinterpret_cast<uint8_t *>(client + sbo::kBc) = 0;        // +0x3688 = 0 (0x141ce46cf, 0x141cdaad7).
  *reinterpret_cast<uint8_t *>(client + spbc::kRetry) = 0;    // +0x36f0 = 0 (StartLobby's gate 0x141cca6dd).
  *reinterpret_cast<uint16_t *>(client + spbc::kStep) = 0x0003; // Word +0x3696 = 3: +0x3696 3, +0x3697 0 (0x141cdaadd).
  *reinterpret_cast<int32_t *>(client + spbc::kNgCopy) = 0;   // Dword +0x3b90 = 0 (0x141cdaafc).
  *reinterpret_cast<uint8_t *>(client + spbc::kLoadout) = 0;  // +0x3ec1 = 0 (0x141cdab02).
  if (const uintptr_t cache = spbc_global(spbc::kResourceCache); game::plausible(cache))
    *reinterpret_cast<uint8_t *>(cache + spbc::kCacheByte) = 0; // [rc]+0x8c1 = 0 (0x141ab4675).
  const uint8_t back = game_function<SpbcReload>(sbo::kReloadSave)(reinterpret_cast<void *>(client), 0, 0, spbc_d, 0, 0);
  spbc_writing = false;
  spbc_mine.back = back;
  spbc_mine.returned = spbc_mine.late = false;
  spbc_mine.slot_after = spbc_mine.ng_after = spbc_mine.ngi_after = spbc_mine.d_after = spbc_mine.type5_after = -1;
  spbc_mine.alias_after = 0;
  spbc_publish();
  if (back != 1) {
    spbc_started = spbc_arrive_pending = false; // Nothing is waited for; the run flag is our own write, not a leave.
    return spbc::Why::stuck;                    // The six writes stay: the log tells the tester to quit without saving.
  }
  spbc_back_pending = true;
  spbc_back_seen = false;
  spbc_back_t0 = GetTickCount64();
  return spbc::Why::none;
}
// Each frame after an accepted start: the arrival, the game leaving the run on its own, the way back.
__declspec(noinline) void spbc_watch(uintptr_t client) {
  const int32_t flow = at<int32_t>(client + travel::kFlow);
  const int32_t phase = at<int32_t>(client + travel::kPhase);
  const uint8_t run = at<uint8_t>(client + sbo::kBc);
  if (spbc_back_pending) {
    const uint8_t reloading = at<uint8_t>(client + slot::kReloading);
    if (reloading)
      spbc_back_seen = true;
    const bool logic = flow == travel::kInGame && phase == travel::kPlaying && spbc_logic(client);
    const spbc::Back b =
        spbc::back_state(spbc_back_seen, reloading != 0, flow, phase, logic, GetTickCount64() - spbc_back_t0);
    if (b == spbc::Back::wait)
      return;
    if (b == spbc::Back::late) {
      if (flow == 0 || flow == 1) { // The title or the lobby flow: the reload will not come back to the story.
        spbc_back_pending = spbc_started = spbc_arrive_pending = false;
        spbc_mine.late = spbc_mine.left = true;
        spbc_publish();
        return;
      }
      if (!spbc_mine.late) {
        spbc_mine.late = true;
        spbc_publish();
      }
      return; // Still watched: a slow load ends as late1.
    }
    // Done: the after values, SB's two calls into locals, then the copy.
    const uintptr_t instance = spbc_global(game::kGlobalsBlock);
    spbc::Steps t = spbc_mine;
    t.returned = true;
    t.slot_after = at<int32_t>(client + slot::kEntered);
    t.ng_after = at<int32_t>(client + spbc::kNg);
    t.ngi_after = game::plausible(instance) ? at<int32_t>(instance + spbc::kInstanceNg) : -1;
    t.alias_after = at<uint64_t>(client + sbo::kDifficultyAlias);
    // 0x141cf7630 reads the tables through a getter that allocates while their global is null: only once it is made.
    t.type5_after = game::plausible(spbc_global(travel::kTablesAt))
                        ? game_function<SpbcIsType5>(sbo::kIsType5)(reinterpret_cast<void *>(client)) != 0
                        : -1;
    t.d_after = game_function<SpbcDifficultyOf>(sbo::kDifficultyOf)(t.alias_after);
    spbc_back_pending = spbc_started = spbc_arrive_pending = false;
    spbc_mine = t;
    spbc_publish();
    return;
  }
  if (!spbc_started)
    return;
  if (spbc_arrive_pending) {
    // The warp's travel: SB's URL warp keeps +0xa00 at 2 and moves the phase off 0xe (0x141cdfb7d, the zone entry's
    // phase 7 at 0x141cde020), so either one leaving its in-game value counts.
    if (flow != travel::kInGame || phase != travel::kPlaying)
      spbc_saw_travel = true;
    if (!run) {               // The run went off before the arena: the game dropped it.
      spbc_started = spbc_arrive_pending = false;
      spbc_mine.left = true;
      spbc_publish();
      return;
    }
    if (!spbc::arrived(spbc_saw_travel, flow, phase, phase == travel::kPlaying && spbc_logic(client)))
      return;
    // In the arena: SB's two calls once, into locals.
    spbc::Steps t = spbc_mine;
    t.arrived = true;
    t.type5_arena = game::plausible(spbc_global(travel::kTablesAt))
                        ? game_function<SpbcIsType5>(sbo::kIsType5)(reinterpret_cast<void *>(client)) != 0
                        : -1;
    t.d_now = game_function<SpbcDifficultyOf>(sbo::kDifficultyOf)(at<uint64_t>(client + sbo::kDifficultyAlias));
    spbc_arrive_pending = false;
    spbc_mine = t;
    spbc_publish();
    return;
  }
  // Arrived, no back asked: the game left the run on its own when the run flag drops (SB's exits 0x141cdaa70 and
  // ExitToLobby 0x141ce4640 clear it). Flow 1 alone is LeaveKeepActive's re-entry with the run still on.
  if (!run) {
    spbc_started = false;
    spbc_mine.left = true;
    spbc_publish();
  }
}
__declspec(noinline) void spbc_frame(const spbc::Ask &ask, bool fresh, spbc::Answer &a) {
  if (fresh)
    a.why = ask.verb == spbc::Verb::list ? spbc_list() : ask.verb == spbc::Verb::start ? spbc_start(ask) : spbc_back();
  const uintptr_t client = spbc_global(travel::kClientAt);
  if (!game::plausible(client))
    return;
  spbc_watch(client);
  if (const uint64_t now = GetTickCount64(); now >= spbc_snap_next) {
    spbc_snap_next = now + spbc::kSnapMs;
    spbc_read_snap(client);
  }
}
// Each frame on the pinned build before coop off until the latch, once any request came: a new request runs once,
// then the watch and the status reads.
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
