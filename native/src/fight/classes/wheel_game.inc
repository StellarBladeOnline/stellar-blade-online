// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// fight.classes' copy of online/session/nopause_game.inc's patch tick, swap and block.
// Part of glue/tick.cpp, one translation unit with it (see there). After ui/pad_game.inc: its pad, pad_focus and
// game_in_front.
// The grenade button opens the class wheel (fight/classes/wheel/hold.h): the detour on FUN_141e34d00, its patch tick
// and its fault latch. Also the grenades for the wheel's second page (wheel/grenade.h) and the locked enemy
// (wheel/lock.h). wheel_worker.inc takes Lua's requests and logs. All of it runs on the game thread. The latch covers
// our own reads and SB's functions called for them, never the trampoline's call: after a fault the detour passes every
// call on and the tick takes the patch out.

namespace sbo::pose {
namespace {
using ToolOpen = void (*)(void *hud, int kind); // FUN_141e34d00's own signature.
// Lua's tool on or off, the button's pad bits and virtual keys (0 for none), and the grenade to select (-1 for none).
std::atomic<bool> tool_on{false};
std::atomic<uint16_t> tool_pad{0};
std::atomic<int> tool_keys[2] = {}, tool_pick{-1};
// The game thread's state, read by the worker.
std::atomic<bool> tool_patched{false}, tool_refused{false}, tool_faulted{false};
std::atomic<uint64_t> tool_fault_code{0}, tool_fault_rva{0}, tool_fault_address{0};
std::atomic<uint32_t> tool_taken{0}; // Holds taken this run, for the log.
std::mutex tool_m;                   // The two below: written by the game thread, read by the worker.
std::string tool_items;
int32_t tool_selected = -1;
// The game thread's alone.
sbo::class_wheel::Hold tool_hold;
uint8_t *tool_relay = nullptr, *tool_tramp = nullptr;
DWORD tool_thread = 0;
uint64_t tool_next = 0;
constexpr uint64_t kToolMs = 250; // The grenades are read this often.

// Whether the hold button is down on the pad, as of the pads' last poll, and on the keyboard or mouse now.
bool tool_pad_down() { return (pad.held() & tool_pad) != 0; }
bool tool_key_down() {
  for (const auto &key : tool_keys)
    if (const int vk = key; vk && (GetAsyncKeyState(vk) & 0x8000))
      return true;
  return false;
}
uintptr_t tool_ptr(uintptr_t from, size_t offset) {
  const uintptr_t p = game::plausible(from) ? at<uintptr_t>(from + offset) : 0;
  return game::plausible(p) ? p : 0;
}
uintptr_t tool_world() {
  namespace cw = sbo::class_wheel;
  return tool_ptr(base + (cw::kWorld - game::kImageBase), 0);
}
// EVE's actor as FUN_141e34d00 finds it, or 0.
uintptr_t tool_eve(uintptr_t world) {
  namespace cw = sbo::class_wheel;
  const uintptr_t list = tool_ptr(world, cw::kActors), data = tool_ptr(list, cw::kActorsData);
  if (!data)
    return 0;
  const int32_t index = at<int32_t>(list + cw::kActorsIndex);
  return index >= 0 && index < at<int32_t>(list + cw::kActorsCount) ? tool_ptr(data, 8 * size_t(index)) : 0;
}
// FUN_141e34d00's reads for kind 2.
sbo::class_wheel::Open tool_open(uintptr_t hud) {
  namespace cw = sbo::class_wheel;
  cw::Open o;
  const uintptr_t world = tool_world(), eve = tool_eve(world), table = tool_ptr(eve, cw::kActorPart);
  if (!game::plausible(hud) || !table || !tool_ptr(world, cw::kModel))
    return o;
  using StateOf = uintptr_t (*)(uintptr_t part);
  const auto state_of = at<StateOf>(table + cw::kStateSlot);
  if (!state_of)
    return o;
  if (const uintptr_t state = state_of(eve + cw::kActorPart)) {
    if (!game::plausible(state))
      return o;
    o.state = true;
    o.state_value = at<int32_t>(state + cw::kStateValue);
  }
  o.world_busy = at<int32_t>(world + cw::kWorldBusy);
  o.mode = at<int32_t>(hud + cw::kHudMode);
  o.busy = game_function<bool (*)(uintptr_t)>(cw::kActorBusy)(eve);
  if (at<int32_t>(eve + cw::kActorGun) == 1)
    if (const uintptr_t gun = game_function<uintptr_t (*)()>(cw::kGunMode)())
      o.gun = at<uint8_t>(gun + cw::kGunOn) != 0;
  o.no_grenade = game_function<int (*)(uintptr_t, int)>(cw::kActorState)(eve, cw::kNoGrenade);
  o.seen = true;
  return o;
}
// The detour's own step: true when the call is ours. The HUD's hold fields are then cleared as SB's opening leaves
// them.
__declspec(noinline) bool tool_step(void *hud, int kind) {
  namespace cw = sbo::class_wheel;
  const uintptr_t h = reinterpret_cast<uintptr_t>(hud);
  const bool again = tool_hold.busy();
  const cw::Device by = game_in_front() ? cw::opener(tool_pad_down(), tool_key_down()) : cw::Device::none;
  if (!cw::take(tool_hold, kind, tool_on && !blocked, GetTickCount64(), by, [h] { return tool_open(h); }))
    return false;
  *reinterpret_cast<volatile int32_t *>(h + cw::kPressed) = 0;
  *reinterpret_cast<volatile uint8_t *>(h + cw::kHoldOn) = 0;
  *reinterpret_cast<volatile int32_t *>(h + cw::kHoldTime) = 0;
  tool_taken += !again;
  return true;
}
void tool_detour(void *hud, int kind) {
  bool ours = false;
  if (!tool_faulted && GetCurrentThreadId() == tool_thread) {
    __try {
      ours = tool_step(hud, kind);
    } __except (fault_filter(GetExceptionInformation(), tool_fault_code, tool_fault_rva, tool_fault_address)) {
      tool_faulted = true;
      ours = false;
    }
  }
  if (!ours)
    reinterpret_cast<ToolOpen>(tool_tramp)(hud, kind); // Outside the latch: SB's function runs once.
}
// Bytes into the pad, which no thread runs.
bool tool_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(to), n, PAGE_EXECUTE_READWRITE, &old))
    return false;
  std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  VirtualProtect(reinterpret_cast<void *>(to), n, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(to), n);
  return true;
}
// The entry's two bytes from from to to in one locked compare-and-swap (the function is 16-byte aligned). False when
// the page would not become writable; held: what the entry held.
bool tool_swap_entry(uintptr_t at, uint16_t from, uint16_t to, uint16_t &held) {
  DWORD old = 0;
  if (!VirtualProtect(reinterpret_cast<void *>(at), 2, PAGE_EXECUTE_READWRITE, &old))
    return false;
  held = static_cast<uint16_t>(InterlockedCompareExchange16(reinterpret_cast<volatile SHORT *>(at),
                                                            static_cast<SHORT>(to), static_cast<SHORT>(from)));
  VirtualProtect(reinterpret_cast<void *>(at), 2, old, &old);
  FlushInstructionCache(GetCurrentProcess(), reinterpret_cast<void *>(at), 2);
  return true;
}
// A block of size bytes within rel32 reach of at (wheel/hold.h's near_block), or null.
uint8_t *tool_near(uintptr_t at, size_t size) {
  SYSTEM_INFO info{};
  GetSystemInfo(&info);
  return sbo::class_wheel::near_block(
      at, info.dwAllocationGranularity,
      [](uint64_t p, sbo::class_wheel::Region &r) {
        MEMORY_BASIC_INFORMATION m{};
        if (!VirtualQuery(reinterpret_cast<void *>(p), &m, sizeof m))
          return false;
        r.free = m.State == MEM_FREE;
        r.first = reinterpret_cast<uintptr_t>(r.free ? m.BaseAddress : m.AllocationBase);
        r.end = reinterpret_cast<uintptr_t>(m.BaseAddress) + m.RegionSize;
        return true;
      },
      [size](uint64_t p) {
        return static_cast<uint8_t *>(
            VirtualAlloc(reinterpret_cast<void *>(p), size, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE));
      });
}
// Before the first write: the block with the relay and the trampoline. False refuses the patch for the run.
__declspec(noinline) bool tool_ready(uintptr_t pad_at) {
  namespace cw = sbo::class_wheel;
  if (tool_relay)
    return true;
  uint8_t *block = tool_near(pad_at, cw::kOpenBlock);
  uint8_t probe[cw::kPadJump];
  if (!block || !cw::rel32(probe, pad_at, reinterpret_cast<uintptr_t>(block)))
    return false;
  cw::jump(block, reinterpret_cast<uintptr_t>(&tool_detour));
  cw::trampoline(block + cw::kOpenTrampAt, base + (cw::kOpenResume - game::kImageBase));
  DWORD old = 0;
  VirtualProtect(block, cw::kOpenBlock, PAGE_EXECUTE_READ, &old);
  FlushInstructionCache(GetCurrentProcess(), block, cw::kOpenBlock);
  tool_relay = block;
  tool_tramp = block + cw::kOpenTrampAt;
  return true;
}
// The detour in while Lua asks it with a button, out after sbo off, a tool off or a fault. Bytes that are not the
// pinned build's, or another mod's jump over ours, refuse it for the run.
void tool_patch_tick() {
  namespace cw = sbo::class_wheel;
  const bool want = tool_on && (tool_pad || tool_keys[0] || tool_keys[1]);
  // The block is taken on the first frame, with no class chosen too: later the game may have left none in reach.
  static bool tried = false;
  if (!std::exchange(tried, true) && !blocked)
    tool_ready(base + (cw::kOpenPad - game::kImageBase));
  const cw::Patch act = cw::patch(want, blocked, tool_faulted, tool_refused, tool_patched);
  if (act == cw::Patch::keep)
    return;
  const uintptr_t to = base + (cw::kOpen - game::kImageBase), pad_at = base + (cw::kOpenPad - game::kImageBase);
  uint16_t held = 0;
  if (act == cw::Patch::restore) {
    if (!tool_swap_entry(to, cw::kOpenHop, cw::kOpenEntry, held))
      return;
    tool_refused = tool_refused || held != cw::kOpenHop;
    tool_patched = false;
    return;
  }
  uint8_t hop[cw::kPadJump] = {};
  bool ready = false;
  __try {
    ready = std::memcmp(reinterpret_cast<const void *>(to), cw::kHead, cw::kHeadSize) == 0 && tool_ready(pad_at) &&
            cw::rel32(hop, pad_at, reinterpret_cast<uintptr_t>(tool_relay)) &&
            cw::pad_ready(reinterpret_cast<const uint8_t *>(pad_at), hop);
  } __except (fault_filter(GetExceptionInformation(), tool_fault_code, tool_fault_rva, tool_fault_address)) {
    tool_faulted = true;
    return;
  }
  tool_thread = GetCurrentThreadId(); // sbo_tick runs on the game thread.
  if (ready && tool_write(pad_at, hop, cw::kPadJump) && tool_swap_entry(to, cw::kOpenEntry, cw::kOpenHop, held) &&
      held == cw::kOpenEntry)
    tool_patched = true;
  else
    tool_refused = true;
}
// SB's main HUD, its UI entry found by its type and its logic checked by its vtable, or 0.
uintptr_t tool_hud() {
  namespace cw = sbo::class_wheel;
  const uintptr_t manager = tool_ptr(tool_ptr(base + (devinfo::kClientAt - game::kImageBase), 0), devinfo::kManager);
  if (!manager)
    return 0;
  using FindUi = uintptr_t (*)(uintptr_t manager, int type);
  const uintptr_t hud = tool_ptr(game_function<FindUi>(devinfo::kFindUi)(manager, cw::kMainHud), cw::kLogic);
  return hud && at<uintptr_t>(hud) == base + (cw::kHudVtable - game::kImageBase) ? hud : 0;
}
int32_t tool_usable(uintptr_t model, uintptr_t name) {
  namespace cw = sbo::class_wheel;
  const uintptr_t bag = game_function<uintptr_t (*)(uintptr_t)>(cw::kBag)(model);
  return game::plausible(bag) ? game_function<int (*)(uintptr_t, uintptr_t)>(cw::kUsable)(bag, name) : 0;
}
// The grenades carried, read again for the status line, then the one Lua chose selected as SB's wheel does it.
__declspec(noinline) void tool_grenades(int32_t pick) {
  namespace cw = sbo::class_wheel;
  const uintptr_t world = tool_world(), model = tool_eve(world) ? tool_ptr(world, cw::kModel) : 0;
  const uintptr_t names = tool_ptr(model, cw::kNames);
  const int32_t count = names ? at<int32_t>(model + cw::kNamesCount) : 0;
  if (names && pick >= 0 && pick < count) {
    const uintptr_t hud = tool_hud(), slot = tool_ptr(hud, cw::kSlot);
    if (slot && cw::may_pick(pick, count, tool_usable(model, names + 8 * size_t(pick)),
                             at<int32_t>(slot + cw::kSlotCount))) {
      *reinterpret_cast<volatile int32_t *>(model + cw::kSelected) = pick;
      game_function<void (*)(uintptr_t, int, bool)>(cw::kSetSlot)(slot, pick, false);
    }
  }
  const int32_t selected = names ? at<int32_t>(model + cw::kSelected) : -1;
  std::string items;
  for (int32_t i = 0; i < count && count <= cw::kMaxGrenades; ++i)
    if (const int32_t usable = tool_usable(model, names + 8 * size_t(i)); usable > 0)
      cw::add_item(items, i, camps_name(at<uint64_t>(names + 8 * size_t(i))), usable);
  std::lock_guard<std::mutex> lock(tool_m); // No game read under it: a fault would keep it locked.
  tool_items = std::move(items);
  tool_selected = selected;
}
// Each frame on the pinned build, after sbo off too while the detour is in.
void tool_tick() {
  tool_patch_tick();
  pad_focus.hold = tool_patched ? tool_pad.load() : uint16_t(0);
  if (tool_faulted || blocked || !tool_on)
    return;
  const int32_t pick = tool_pick.exchange(-1);
  const uint64_t now = GetTickCount64();
  if (pick < 0 && now < tool_next)
    return;
  tool_next = now + kToolMs;
  __try {
    tool_grenades(pick);
  } __except (fault_filter(GetExceptionInformation(), tool_fault_code, tool_fault_rva, tool_fault_address)) {
    tool_faulted = true;
  }
}
// The metres to the enemy EVE is locked on to (wheel/lock.h). The locked actor must still be in SB's own list of
// actors, so one that left the world is never read.
int tool_lock_read() {
  namespace cw = sbo::class_wheel;
  const uintptr_t world = tool_world(), eve = tool_eve(world), target = tool_ptr(eve, cw::kLocked);
  if (!target)
    return 0;
  const uintptr_t list = tool_ptr(world, cw::kActors), data = tool_ptr(list, cw::kActorsData);
  const int32_t count = at<int32_t>(list + cw::kActorsCount);
  bool listed = false;
  for (int32_t i = 0; i < count && !listed; ++i)
    listed = at<uintptr_t>(data + 8 * size_t(i)) == target;
  if (!listed || !cw::alive(at<int32_t>(target + cw::kActorLife)))
    return 0;
  using Centre = float *(*)(uintptr_t actor, float *out, bool);
  float her[4] = {}, its[4] = {};
  game_function<Centre>(cw::kCentre)(eve, her, false);
  game_function<Centre>(cw::kCentre)(target, its, false);
  return cw::lock_metres(her, its, at<float>(target + cw::kRadius), at<float>(target + cw::kRadiusOther));
}
int tool_lock() {
  if (!game_pinned || blocked || tool_faulted)
    return 0;
  __try {
    return tool_lock_read();
  } __except (fault_filter(GetExceptionInformation(), tool_fault_code, tool_fault_rva, tool_fault_address)) {
    tool_faulted = true;
    return 0;
  }
}
} // namespace
} // namespace sbo::pose
