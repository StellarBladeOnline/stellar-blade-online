// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// The Online flow's title stage (online/entry/title_stage.lua): SB's loading screen and SB's menu stage on the title
// map, where SB never shows either. Facts read on Stellar Blade's Steam build 26123051.
//
// The title map /Game/Lobby/Lobby runs SBLobbyGameMode (WorldSettings.DefaultGameMode). Its constructor 0x14e4aafe0
// runs SB's game mode base 0x142201af0, which sets PlayerControllerClass (+0x2e8) to SBNetworkPlayerController
// (0x1422014e0, its super SBPlayerController 0x14276fe90), then clears HUDClass (+0x2f8) and DefaultPawnClass (+0x300).
// So the title has an ASBPlayerController and no pawn. The studio's view switch takes the local controller through
// 0x142321dc0, which answers it once GEngine (0x1470e7eb8) and the world (0x146ffef08) are set and it is an
// SBPlayerController: the stage's own view switch runs on the title.
//
// Loading screen. Lua puts it up with USBBlueprintLibrary::LoadingScreenFadeAuto (exec 0x1426641e0), as the SBO lobby
// arrival does (online/lobby/arrival.lua): a WB_Loading_Basic made by SB's loading controller (UI manager +0x298),
// listed in the manager's auto list, which the controller ends at the entry's lifetime. lift() gives each tag-kLoad
// entry lifetime 0 so SB runs its own end fade at its next tick. The widget's native tick 0x142531ec0 puts the next
// game tip from its list (+0x738, count +0x740) on TextBlock_Tip (+0x6a8) every LoadingScreenGameTipChangeTime s while
// the count is not 0: quiet() sets the count of the widget of each tag-kLoad entry to 0 and keeps it, so the line Lua
// writes stays; lift() writes the kept count back first.
//
// Stage. SB's enter wrapper 0x1422aa200 and leave wrapper 0x1422aa2a0 find the studio through the registry owner
// (singleton 0x141a98bc0, +0x58), which the title may not have. The title stage calls the studio's own enter
// 0x1424bae50 (only at state 2) and exit 0x1424bbb70 (only at state 0) on the studio that SB's own world scan
// 0x14231d150 (every SBStudioActor of the world, 0x141ff51b0) finds with the tag UIStudioGameMenuTag (0x141fcfc70)
// in its StudioTag (FName, +0x3b0), as the registry's scan 0x1425cea60 does. The exit puts up SB's loading screen with
// tag StudioActor; the finalizer 0x1424c6880 ends it at the studio's next Tick. A map change while entered: the studio
// goes with its level, its EndPlay sets SB.HLOD back; the repair counts the scan effect mode 2 out as the finalizer
// does (characters/stage.h). No HUD key: the title has no HUD.
//
// This part has no Windows call: online/entry/title_game.inc makes the game calls on the game thread;
// tests/native/online/entry/title_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>

namespace sbo::title {

// online.entry's copy of online/lobby/loading.h's auto list facts: the UI manager's global (never its getter
// 0x1421343b0, which makes one when it is null), its auto list and count, kEntry bytes each with the FGuid at +0,
// the lifetime at +kLife and the tag at +kTag (impl 0x14c91ad10 writes them).
constexpr uint64_t kUiManager = 0x1470375a8;
constexpr size_t kAutoList = 0x3b0, kAutoCount = 0x3b8, kEntry = 0x40, kLife = 0x14, kTag = 0x2c;
constexpr uint8_t kLoad = 5; // ESBUILoadingScreenTag Load (enum table 0x145f2cb70: None 0 ... PhotoMode 4, Load 5).
constexpr int kMaxEntries = 64;
// The loading controller FSBLoadingScreenController at UI manager +0x298 (the studio exit 0x1424bbb70 passes it to
// CreateLoadingScreen 0x1424ebd00). Its widgets by FGuid, a TSet whose elements are 0x24 bytes at +0x18, count +0x20:
// the FGuid at +0, the widget's FWeakObjectPtr at +0x10 (StartFade 0x1424eb950 reads them so).
constexpr size_t kController = 0x298, kWidgets = 0x18, kWidgetCount = 0x20, kWidgetEntry = 0x24, kWidgetWeak = 0x10;
constexpr int kMaxWidgets = 256;
constexpr size_t kTipCount = 0x740; // int32: SBLoadingScreenWidget's game tip count (tick 0x142531ec0).
constexpr uint64_t kWeakGet = 0x142ba9510; // FWeakObjectPtr::Get(const FWeakObjectPtr *): the object or null.
// The UI manager: the getter 0x1421343b0 allocates kUiManagerSize bytes and constructs it with 0x14c917ec0, which
// writes kUiManagerVtable at +0 (its destructor 0x1424ee7f0 too). Only the getter and 0x142538190 write the global,
// with the same lazy make; nothing clears it, so a set global is the live manager for the run.
constexpr uint64_t kUiManagerVtable = 0x145d08480;
constexpr size_t kUiManagerSize = 0x588;
// The addresses read on the UI manager m, computed here with sbo::title's names. The glue includes them into a
// namespace with names of its own: sbo::pose's kController (the photo pause's controller getter 0x142321ee0) stood in
// for this kController there, so the widget count was read at m + 0x142321f00 and the first call faulted.
constexpr uintptr_t auto_list_at(uintptr_t m) { return m + kAutoList; }
constexpr uintptr_t auto_count_at(uintptr_t m) { return m + kAutoCount; }
constexpr uintptr_t widgets_at(uintptr_t m) { return m + kController + kWidgets; }
constexpr uintptr_t widget_count_at(uintptr_t m) { return m + kController + kWidgetCount; }
static_assert(kAutoCount + sizeof(int32_t) <= kUiManagerSize, "the auto list count lies inside the UI manager");
static_assert(kController + kWidgetCount + sizeof(int32_t) <= kUiManagerSize, "so does the widget count");

// Stage facts (characters/stage.h has the same: its kTag, kState, kRemain, kHlod, kScan, kWorld).
constexpr uint64_t kStudioTagName = 0x141fcfc70; // FUN_141fcfc70(FName *out): tuning UIStudioGameMenuTag's FName.
constexpr uint64_t kScanWorld = 0x14231d150; // FUN_14231d150(UWorld *, TArray<AActor *> *): SBStudioActors, count.
constexpr uint64_t kFree = 0x1426207f0;   // FMemory::Free: the scan's array, as 0x1425cea60 frees it.
constexpr size_t kStudioTag = 0x3b0;      // FName StudioTag on SBStudioActor.
constexpr uint64_t kEnter = 0x1424bae50;  // The studio's enter (state 2 to 0).
constexpr uint64_t kExit = 0x1424bbb70;   // The studio's exit (state 0 to 1).
constexpr uint64_t kHlod = 0x142330020;   // Jumps to FUN_14c72f430(uint8 value, int32 priority): cvar SB.HLOD.
constexpr uint64_t kScan = 0x1425b4a40;   // SwitchScanEffect(object, int32 mode, bool on, bool flag, float time).
constexpr uint64_t kRegistry = 0x141a98bc0; // The studio registry singleton; its owner at +0x58, scan object +0x30.
constexpr size_t kOwner = 0x58, kScanOwner = 0x30;
constexpr int32_t kScanMode = 2;
constexpr uint64_t kWorld = 0x146ffef08;
constexpr size_t kState = 0x40c, kRemain = 0x430;
constexpr int32_t kIdle = 2, kEntered = 0, kLeaving = 1;
constexpr uint64_t kTickMs = 100;

// The camera fades, read for the probe of the creator's black on the title (sbo_title_fade). The studio enter
// 0x1424bae50 takes the controller from kPlayer and its APlayerCameraManager at +kCamera, then pushes SB's 1 s fade
// from black (StartCameraFadePriority 0x152c427b0, exec 0x1448d0f40). The camera update 0x144470c50 runs the
// engine's own fade while kFadeFlags has kFadeOn: FadeAmount (+kFadeAmount) goes from FadeAlpha.X to .Y (+kFadeAlpha,
// +4) over FadeTime (+kFadeTime), FadeTimeRemaining at +kFadeLeft; kFadeHold keeps it at the end, kFadeAuto animates
// it. SB's fades by priority are kFadeEntry-byte FCameraFadeEntry elements at +kFades (count +kFadeCount): the amount
// at +kEntryAmount, from and to at +kEntryFrom and +kEntryTo, the delay at +kEntryDelay, the time left at
// +kEntryLeft, flags at +kEntryFlags (bit 0 hold, bit 1 auto). The update removes an entry with no hold once its time
// left is 0.
constexpr uint64_t kPlayer = 0x142321dc0; // FUN_142321dc0(): the local SBPlayerController, or null.
constexpr size_t kCamera = 0x360;         // APlayerController::PlayerCameraManager.
constexpr size_t kFadeFlags = 0x2a88, kFadeAmount = 0x304, kFadeAlpha = 0x29c0, kFadeTime = 0x29c8, kFadeLeft = 0x29cc;
constexpr uint32_t kFadeOn = 0x4, kFadeHold = 0x800, kFadeAuto = 0x1000;
constexpr size_t kFades = 0x2ab0, kFadeCount = 0x2ab8, kFadeEntry = 0x40;
constexpr size_t kEntryAmount = 0x24, kEntryFrom = 0x28, kEntryTo = 0x2c, kEntryDelay = 0x34, kEntryLeft = 0x38,
                 kEntryFlags = 0x3c;
constexpr int kMaxFades = 16, kFadesSaid = 4;

template <class T> T read_at(const uint8_t *p, size_t off) {
  T v;
  std::memcpy(&v, p + off, sizeof v);
  return v;
}
// The fade line of the camera manager at pcm and its n fade entries at list (null when the list does not read).
inline std::string fade_line(const uint8_t *pcm, const uint8_t *list, int32_t n) {
  char b[384]; // Each piece cut at its size: a garbage float prints long.
  const uint32_t flags = read_at<uint32_t>(pcm, kFadeFlags);
  std::snprintf(b, sizeof b, "engine fade %s%s%s amount %.2f from %.2f to %.2f time %.2f left %.2f; ",
                flags & kFadeOn ? "on" : "off", flags & kFadeHold ? " hold" : "", flags & kFadeAuto ? " auto" : "",
                read_at<float>(pcm, kFadeAmount), read_at<float>(pcm, kFadeAlpha), read_at<float>(pcm, kFadeAlpha + 4),
                read_at<float>(pcm, kFadeTime), read_at<float>(pcm, kFadeLeft));
  std::string out = b;
  if (n < 0 || n > kMaxFades || (n > 0 && !list)) {
    std::snprintf(b, sizeof b, "SB fades not read (count %d)", int(n));
    return out + b;
  }
  std::snprintf(b, sizeof b, "SB fades %d", int(n));
  out += b;
  for (int i = 0; i < n && i < kFadesSaid; ++i) {
    const uint8_t *e = list + size_t(i) * kFadeEntry;
    const uint32_t f = read_at<uint32_t>(e, kEntryFlags);
    std::snprintf(b, sizeof b, "%s amount %.2f from %.2f to %.2f delay %.2f left %.2f%s%s", i ? "," : ":",
                  read_at<float>(e, kEntryAmount), read_at<float>(e, kEntryFrom), read_at<float>(e, kEntryTo),
                  read_at<float>(e, kEntryDelay), read_at<float>(e, kEntryLeft), f & 1 ? " hold" : "",
                  f & 2 ? " auto" : "");
    out += b;
  }
  return out;
}

// The world settings' env state, read with the fade line for the probe of the creator's black (2026-12-07). The
// world's WorldSettings is *(*(World+kLevel)+kSettings) (GetWorldSettings 0x14469c820). SB's forced env setting:
// the flag at +kEnvForced and the setting at +kEnvSetting (ApplySBEnvSettingDataToScene's exec 0x142660980 writes
// them, the blend 0x1446b00a0 takes them at weight 1). The env volumes: TArray at +0x2e0, count +kEnvVolumes (the
// blend walks it). The env active flag +kEnvActive: the per-view add 0x1446a36c0 writes the blend's answer there.
constexpr size_t kLevel = 0x30, kSettings = 0x268, kEnvVolumes = 0x2e8, kEnvForced = 0x2f0, kEnvSetting = 0x2f8,
                 kEnvActive = 0x1420;
// The env line of the WorldSettings at ws (null: none).
inline std::string env_line(const uint8_t *ws) {
  if (!ws)
    return "; env: no world settings";
  char b[128];
  std::snprintf(b, sizeof b, "; env: forced %u, setting %s, volumes %d, active %u", unsigned(ws[kEnvForced]),
                read_at<uint64_t>(ws, kEnvSetting) ? "set" : "none", int(read_at<int32_t>(ws, kEnvVolumes)),
                unsigned(ws[kEnvActive]));
  return b;
}

// What the sbo_title_* exports hand Lua, as the result count. on: done (shown, entered with the view switched);
// entering: entered, the view switch not done; busy: the studio is not at state 2; missing: no studio (or no UI
// manager); off: not the pinned build, sbo off or after the fault; leaving: the exit was sent; wait: the view switch
// is not done, ask again; idle: nothing held.
enum class Answer : uint8_t { on = 1, entering, busy, missing, off, leaving, wait, idle };

struct Guid {
  uint32_t a = 0, b = 0, c = 0, d = 0;
  bool operator==(const Guid &o) const { return a == o.a && b == o.b && c == o.c && d == o.d; }
  bool zero() const { return (a | b | c | d) == 0; }
};

// The FGuids of the tag-kLoad entries of the n at list, at most max: how many, -1 for an n out of range.
inline int loads(const uint8_t *list, int n, Guid *out, int max) {
  if (n < 0 || n > kMaxEntries)
    return -1;
  int found = 0;
  for (int i = 0; i < n && found < max; ++i) {
    const uint8_t *entry = list + static_cast<size_t>(i) * kEntry;
    if (entry[kTag] == kLoad)
      std::memcpy(&out[found++], entry, sizeof(Guid));
  }
  return found;
}

// online.entry's copy of online/lobby/loading.h's lift: every tag-kLoad entry gets lifetime 0. How many, or -1.
inline int lift(uint8_t *list, int n) {
  if (n < 0 || n > kMaxEntries)
    return -1;
  int ended = 0;
  for (int i = 0; i < n; ++i) {
    uint8_t *entry = list + static_cast<size_t>(i) * kEntry;
    if (entry[kTag] != kLoad)
      continue;
    const float zero = 0.0f;
    std::memcpy(entry + kLife, &zero, sizeof zero);
    ++ended;
  }
  return ended;
}

// The index of guid among the controller's count elements, or -1. A free slot holds list links, never a GUID SB made.
inline int widget_of(const uint8_t *elements, int count, const Guid &guid) {
  if (count < 0 || count > kMaxWidgets)
    return -1;
  for (int i = 0; i < count; ++i) {
    Guid g;
    std::memcpy(&g, elements + static_cast<size_t>(i) * kWidgetEntry, sizeof g);
    if (g == guid)
      return i;
  }
  return -1;
}

// The tips SB's widgets had before quiet(), to write back at lift(): one per black, kept by its FGuid.
struct Quiet {
  static constexpr int kMax = 8;
  Guid guid[kMax];
  int32_t count[kMax] = {};
  int n = 0;
  int find(const Guid &g) const {
    for (int i = 0; i < n; ++i)
      if (guid[i] == g)
        return i;
    return -1;
  }
  bool keep(const Guid &g, int32_t tips) {
    if (find(g) >= 0 || n == kMax)
      return false;
    guid[n] = g, count[n] = tips, ++n;
    return true;
  }
  void clear() { n = 0; }
};

// One lookup of the studio, never kept across calls.
struct Studio {
  bool found = false;
  int32_t state = kIdle, remain = 0;
};

// The title stage, on the game thread only. G: world() reads kWorld, look() finds the studio, enter() and exit() call
// the studio's own, hlod() calls kHlod(1, 0), scan() counts mode 2 out as the finalizer does.
class Stage {
public:
  template <class G> Answer enter(G &g, bool blocked) {
    if (blocked || faulted_)
      return Answer::off;
    const Studio s = check(g);
    if (phase_ == Phase::entered)
      return s.remain > 0 ? Answer::entering : Answer::on;
    if (phase_ == Phase::leaving)
      return Answer::busy;
    if (!s.found)
      return Answer::missing;
    if (s.state != kIdle)
      return Answer::busy;
    world_ = g.world();
    g.enter();
    phase_ = Phase::entered;
    return Answer::entering;
  }
  // Never refused while entered, after sbo off too.
  template <class G> Answer leave(G &g) {
    if (faulted_)
      return Answer::off;
    const Studio s = check(g);
    if (phase_ == Phase::idle)
      return Answer::idle;
    if (phase_ == Phase::leaving)
      return Answer::leaving;
    if (waiting_ || s.remain > 0)
      return Answer::wait;
    g.exit();
    phase_ = Phase::leaving;
    return Answer::leaving;
  }
  template <class G> Answer state(G &g) {
    if (faulted_)
      return Answer::off;
    const Studio s = check(g);
    if (phase_ == Phase::idle)
      return s.found ? Answer::idle : Answer::missing;
    if (phase_ == Phase::leaving || waiting_)
      return Answer::leaving;
    return s.remain > 0 ? Answer::entering : Answer::on;
  }
  // sbo_tick's pass while it holds the stage: the repair; after sbo off the exit once kRemain is 0.
  template <class G> void tick(G &g, bool blocked) {
    if (phase_ == Phase::idle || faulted_)
      return;
    if (blocked)
      leave(g);
    else
      check(g);
  }
  void fault() { faulted_ = true; }
  bool holding() const { return phase_ != Phase::idle && !faulted_; }
  uint32_t repairs() const { return repairs_; }

private:
  enum class Phase : uint8_t { idle, entered, leaving };
  template <class G> Studio check(G &g) {
    const Studio s = g.look();
    waiting_ = false;
    if (phase_ == Phase::idle)
      return s;
    const uintptr_t world = g.world();
    if (world == 0) {
      waiting_ = true; // The map loads: the repair waits for the new world.
      return s;
    }
    const bool moved = world != world_ || !s.found || (phase_ == Phase::entered && s.state == kIdle);
    if (moved) {
      g.hlod();
      g.scan();
      phase_ = Phase::idle;
      ++repairs_;
    } else if (phase_ == Phase::entered && s.state == kLeaving) {
      phase_ = Phase::leaving; // SB's own exit ran on the stage.
    } else if (phase_ == Phase::leaving && s.state != kLeaving) {
      phase_ = Phase::idle; // The finalizer ran.
    }
    return s;
  }
  Phase phase_ = Phase::idle;
  uintptr_t world_ = 0;
  bool waiting_ = false, faulted_ = false;
  uint32_t repairs_ = 0;
};

} // namespace sbo::title
