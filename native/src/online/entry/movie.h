// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// SBO's title movie (online/entry/movie_game.inc): SB's title movie is played by the Bink movie streamer of UE's
// MoviePlayer, a native object no Lua look finds (the 2026-12-16 game test: no MediaPlayer, FileMediaSource or
// BinkMediaPlayer held it). Facts read on Stellar Blade's Steam build 26123051.
//
// The streamer's vtable is kVtable (its destructor 0x1415152f0 writes it); slot 0 holds Init 0x141515450,
// bool(streamer, const TArray<FString> &names, uint8 loop). Init frees the streamer's own list at +0x20 (count +0x28,
// max +0x2c), copies the caller's names into it (0x140e49760: each FString's Num chars into a new buffer), sets the
// index +0x64 to -1 and opens the first name with 0x141515ad0. 0x141515ad0 builds <content dir>Movies/<name>.bk2 (then
// .mp4) and opens it with BinkOpen. The streamer's tick 0x141515610 opens the list's names in turn and loops them
// (+0x60). So a name changed in the caller's list for Init's call is the streamer's name for its whole play, loops
// included. The caller's list is given back unchanged right after the call. SB's movie files are never touched: SBO's
// movie is its own file, SB/Content/Movies/SBO_Title.bk2.
//
// SB inits the title streamer at boot, before the DLL's first pass swaps the Init slot (game test 2026-12-16: the swap
// came 12 s after launch and no Init followed). So the streamer's tick is hooked too: slot 2, kTickSlot, holds the
// tick 0x141515610, bool(streamer, float dt). The tick checks the Bink handle +0x68: when it is 0 it calls SB's close
// kClose 0x141516c40 (the texture back to its pool, BinkClose of +0x68, +0x68 set to 0), wraps the index +0x64 at the
// list's end and opens the next name with 0x141515ad0. The hook renames the stock names of the streamer's own list in
// place (its buffers are copies of Num chars, 0x140e4b610). When the name playing was renamed it calls kClose and
// steps the index back by one, so SB's tick, in the same call, opens that entry again as SBO_Title.
//
// This part has no Windows call: online/entry/movie_game.inc swaps the slot and runs the hook;
// tests/native/online/entry/movie_test.cpp checks it.
#pragma once

#include <cstddef>
#include <cstdint>
#include <cstring>
#include <string>

namespace sbo::movie {

constexpr uint64_t kVtable = 0x145ab9e48; // The Bink movie streamer's vtable (destructor 0x1415152f0 writes it).
constexpr uint64_t kInitSlot = kVtable;   // Slot 0: IMovieStreamer::Init.
constexpr uint64_t kInit = 0x141515450;   // What SB keeps in the slot: the streamer's Init.
constexpr size_t kOwnList = 0x20;         // The streamer's own TArray<FString> of names (count +0x28).
constexpr size_t kOwnCount = 0x28, kIndex = 0x64, kHandle = 0x68; // Its count, the playing index, the Bink handle.
constexpr uint64_t kTickSlot = kVtable + 0x10; // Slot 2: the tick.
constexpr uint64_t kTick = 0x141515610;        // What SB keeps in it.
constexpr uint64_t kClose = 0x141516c40;       // The streamer's close, void(streamer).

// UE's FString as 0x140e49760 copies it: the chars at +0, Num (with the terminator) at +8, Max at +0xc.
struct Name {
  char16_t *data;
  int32_t num, max;
};
static_assert(sizeof(Name) == 16, "an FString is 16 bytes");

constexpr char16_t kOurs[] = u"SBO_Title"; // SBO's movie: Movies/SBO_Title.bk2.
constexpr int32_t kOursNum = 10;           // Its Num, the terminator counted.
static_assert(sizeof(kOurs) / sizeof(char16_t) == size_t(kOursNum), "kOursNum counts SBO_Title's chars");
// SB's title movies by name prefix: EVE_Title, EVE_Title_Fusion and TITLE_mov_L in SB/Content/Movies.
constexpr const char16_t *kStock[] = {u"EVE_Title", u"TITLE_mov"};
constexpr int32_t kMaxNames = 16, kMaxChars = 64;

inline bool starts(const char16_t *text, int32_t num, const char16_t *prefix) {
  int32_t i = 0;
  for (; prefix[i]; ++i)
    if (i >= num || text[i] != prefix[i])
      return false;
  return true;
}
// A name of SB's title movie whose buffer holds SBO_Title in place.
inline bool stock(const Name &n) {
  if (!n.data || n.num < 2 || n.num > kMaxChars || n.max < kOursNum || n.max < n.num || n.data[n.num - 1] != 0)
    return false;
  for (const char16_t *prefix : kStock)
    if (starts(n.data, n.num - 1, prefix))
      return true;
  return false;
}

// What a rename took from one name, to give it back.
struct Kept {
  int32_t index = -1, num = 0;
  char16_t text[kMaxChars] = {};
};
// Each stock name of the list made SBO_Title in place; returns how many, each kept in kept. A list out of bounds is
// left alone.
inline int rename(Name *list, int32_t n, Kept *kept, int max_kept) {
  if (!list || n < 1 || n > kMaxNames)
    return 0;
  int count = 0;
  for (int32_t i = 0; i < n && count < max_kept; ++i) {
    Name &each = list[i];
    if (!stock(each))
      continue;
    Kept &k = kept[count++];
    k.index = i;
    k.num = each.num;
    std::memcpy(k.text, each.data, size_t(each.num) * sizeof(char16_t));
    std::memcpy(each.data, kOurs, sizeof(kOurs));
    each.num = kOursNum;
  }
  return count;
}
inline void restore(Name *list, const Kept *kept, int count) {
  for (int i = 0; i < count; ++i) {
    Name &each = list[kept[i].index];
    std::memcpy(each.data, kept[i].text, size_t(kept[i].num) * sizeof(char16_t));
    each.num = kept[i].num;
  }
}

// Whether the entry playing (index) was renamed: then the movie playing is SB's and is opened again as ours.
inline bool replay(const Kept *kept, int count, int32_t index) {
  for (int i = 0; i < count; ++i)
    if (kept[i].index == index)
      return true;
  return false;
}

// The list's names for the log, ", " between them, ASCII only (others '?'); at most size-1 chars.
inline void describe(const Name *list, int32_t n, char *out, size_t size) {
  size_t at = 0;
  auto put = [&](char c) {
    if (at + 1 < size)
      out[at++] = c;
  };
  for (int32_t i = 0; list && i < n && i < kMaxNames; ++i) {
    if (i) {
      put(',');
      put(' ');
    }
    const Name &each = list[i];
    for (int32_t c = 0; each.data && c + 1 < each.num && c < kMaxChars; ++c)
      put(each.data[c] < 0x80 ? char(each.data[c]) : '?');
  }
  if (size)
    out[at] = 0;
}

// SBO's movie file from the exe's path: <game>\SB\Binaries\Win64\SB-Win64-Shipping.exe gives
// <game>\SB\Content\Movies\SBO_Title.bk2 (where the installer puts it). Empty when the path has fewer parts.
inline std::wstring movie_path(const std::wstring &exe) {
  size_t end = exe.size();
  for (int up = 0; up < 3; ++up) {
    const size_t slash = end ? exe.find_last_of(L"\\/", end - 1) : std::wstring::npos;
    if (slash == std::wstring::npos)
      return {};
    end = slash;
  }
  return exe.substr(0, end + 1) + L"Content\\Movies\\SBO_Title.bk2";
}

} // namespace sbo::movie
