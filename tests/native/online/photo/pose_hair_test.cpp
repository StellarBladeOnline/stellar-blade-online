// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// A pack ponytail in a photo mode pose (online/photo/pose_hair.h) on fake memory laid out as SB's. The fake SB picks a
// pose as FUN_1420f5920 does (stored points on slot 3, whatever mesh is there), changes a mesh as FUN_14411a4f0 does
// and draws as FUN_144558460 and FUN_144552e50 do. Checked: SB's own ponytails, long and short, never written; a pack
// hair with more or fewer points, with two pieces, with a piece that has no LOD; no draw with points that are not the
// mesh's, after a pick or a mesh change in the same frame; the bit, the redraws and the cloth reset at the pose's end,
// at sbo off, at a character change and with a component gone; a bit SB set itself; a character with no ponytail mesh;
// another character's hair in the same pose. Then the glue's tick (pose_hair_game.inc) over stand-ins for the Windows
// side: a refused hook leaves the bit alone, sbo off gives bit and hooks back.
#include "online/photo/pose_hair.h"

#include <atomic>
#include <cassert>
#include <cstdio>
#include <cstring>
#include <map>
#include <vector>

#include "game/setting_guard.h" // pinned and patch, which the glue calls

using namespace sbo::photo;

namespace {
constexpr int kLong = 17309, kShort = 7465, kHime = 30072, kHimeWarm = 2917;

struct Game {
  std::vector<uint8_t> memory = std::vector<uint8_t>(0x80000);
  const uint64_t base = reinterpret_cast<uint64_t>(memory.data()); // Real addresses: the glue reads them as they are.
  uint64_t next = base, me = 0;
  struct Item {
    int32_t index, serial;
  };
  std::map<uint64_t, Item> items; // The live objects.
  int32_t objects = 0;
  int puts = 0;
  std::map<uint64_t, int> redraws;

  template <class T> T get(uint64_t address) {
    assert(address >= base && address + sizeof(T) <= base + memory.size());
    T value;
    std::memcpy(&value, &memory[address - base], sizeof value);
    return value;
  }
  template <class T> void set(uint64_t address, T value) {
    assert(address >= base && address + sizeof(T) <= base + memory.size());
    std::memcpy(&memory[address - base], &value, sizeof value);
  }
  void put(uint64_t address, uint8_t value) {
    ++puts;
    set(address, value);
  }
  uint64_t player() { return me; }
  bool live(uint64_t object, int32_t *index, int32_t *serial) {
    const auto it = items.find(object);
    if (it == items.end())
      return false;
    *index = it->second.index, *serial = it->second.serial;
    return true;
  }
  void redraw(uint64_t component) { ++redraws[component]; }

  uint64_t make(size_t bytes) {
    const uint64_t at = next;
    next += (bytes + 15) & ~size_t(15);
    return at;
  }
  // A mesh with one cloth piece for each count (-1: a piece with no LOD).
  uint64_t mesh(const std::vector<int32_t> &pieces) {
    const uint64_t m = make(0x350), list = make(8 * pieces.size() + 8);
    set<uint64_t>(m + kPieces, list);
    set<int32_t>(m + kPieceCount, int32_t(pieces.size()));
    for (size_t k = 0; k < pieces.size(); ++k) {
      const uint64_t piece = make(0xf0), lods = make(0x170);
      set<uint64_t>(list + 8 * k, piece);
      set<uint64_t>(piece + kLods, lods);
      set<int32_t>(piece + kLodCount, pieces[k] < 0 ? 0 : 1);
      set<int32_t>(lods + kLodPoints, pieces[k]);
    }
    return m;
  }
  uint64_t component(uint64_t mesh) {
    const uint64_t c = make(0xf00);
    set<uint64_t>(c + kMesh, mesh);
    items[c] = {++objects, 0}; // Serial 0: no weak pointer was made to it.
    return c;
  }
  uint64_t character(uint64_t ponytail) {
    const uint64_t ch = make(0x2000), slots = make(16 * kSlotBytes);
    set<uint64_t>(ch + kSlots, slots);
    set<int32_t>(ch + kSlotCount, 16);
    set<uint64_t>(slots + 3 * kSlotBytes + kSlotComponent, ponytail);
    return ch;
  }
  // SB's stored points on a component: the map of FUN_1421cbec0, its buckets inline or behind the pointer.
  void store(uint64_t c, const std::vector<int32_t> &points, bool inline_hash = true) {
    const uint64_t map = c + kStoredMap, elements = make(points.size() * kElement + 8);
    const int32_t size = inline_hash ? 1 : 4;
    const uint64_t hash = inline_hash ? map + kMapHashInline : make(16);
    for (int32_t b = 0; b < size; ++b)
      set<int32_t>(hash + 4 * b, -1);
    for (int32_t k = 0; k < int32_t(points.size()); ++k) {
      const uint64_t e = elements + k * kElement, bucket = hash + 4 * (k & (size - 1));
      set<int32_t>(e, k);
      set<int32_t>(e + kElementPoints, points[k]);
      set<int32_t>(e + kElementNext, get<int32_t>(bucket));
      set<int32_t>(bucket, k);
    }
    set<uint64_t>(map, elements);
    set<int32_t>(map + kMapCount, int32_t(points.size()));
    set<int32_t>(map + kMapFree, 0);
    set<uint64_t>(map + kMapHash, inline_hash ? 0 : hash);
    set<int32_t>(map + kMapHashSize, size);
    set<uint8_t>(c + kStored, 1);
  }
  void unstore(uint64_t c) { // The pose None: FUN_1420f5920 at 0x1420f5a30.
    set<int32_t>(c + kStoredMap + kMapCount, 0);
    set<uint8_t>(c + kStored, 0);
  }
  bool off(uint64_t c) { return get<uint8_t>(c + kClothOff) & kClothOffBit; }
  // How the hair is drawn: skinned, with its own points, or with points that are not its mesh's.
  enum class Draw { live, skinned, stored, wrong };
  Draw draw(uint64_t c) {
    if (off(c))
      return Draw::skinned;
    if (!get<uint8_t>(c + kStored))
      return Draw::live;
    const uint64_t m = get<uint64_t>(c + kMesh), list = get<uint64_t>(m + kPieces);
    const uint64_t elements = get<uint64_t>(c + kStoredMap);
    for (int32_t k = 0; k < get<int32_t>(m + kPieceCount); ++k) // A piece without stored points is drawn as cloth too.
      if (k >= get<int32_t>(c + kStoredMap + kMapCount) ||
          get<int32_t>(elements + k * kElement + kElementPoints) !=
              get<int32_t>(get<uint64_t>(get<uint64_t>(list + 8 * k) + kLods) + kLodPoints))
        return Draw::wrong;
    return Draw::stored;
  }
};
using Draw = Game::Draw;

// SB's functions with the glue's detour and hook around them.
struct Sb {
  Game g;
  PoseHair cure;
  bool on = true;
  void pick(uint64_t c, const std::vector<int32_t> &points, bool inline_hash = true) {
    if (points.empty())
      g.unstore(c);
    else
      g.store(c, points, inline_hash);
    cure.step(g, on);
  }
  void dress(uint64_t c, uint64_t mesh) {
    if (cure.due(g, c))
      cure.step(g, on, c, mesh);
    g.set<uint64_t>(c + kMesh, mesh); // Then SB makes the drawing data again, at once.
  }
  void frame() { cure.step(g, on); }
};

// SB's own ponytails: every pose drawn with the stored points, not one byte written.
void own_ponytail() {
  for (const bool inline_hash : {true, false}) {
    Sb s;
    const uint64_t longer = s.g.mesh({kLong}), shorter = s.g.mesh({kShort}), c = s.g.component(longer);
    s.g.me = s.g.character(c);
    s.frame();
    assert(s.g.draw(c) == Draw::live);
    s.pick(c, {kLong}, inline_hash);
    s.frame();
    assert(s.g.draw(c) == Draw::stored);
    s.pick(c, {});
    s.dress(c, shorter);
    s.pick(c, {kShort}, inline_hash);
    assert(s.g.draw(c) == Draw::stored);
    s.pick(c, {});
    s.on = false;
    s.frame();
    assert(s.g.puts == 0 && s.g.redraws.empty() && !s.cure.held() && s.cure.taken == 0);
  }
}

// The hime: two pieces, the first with more points than the stored ones. Skinned from the pick on, live at its end.
void pack_ponytail() {
  Sb s;
  const uint64_t c = s.g.component(s.g.mesh({kHime, kHimeWarm}));
  s.g.me = s.g.character(c);
  s.g.set<uint8_t>(c + kClothOff, 0x46); // The byte's other bits stay.
  s.frame();
  assert(s.g.draw(c) == Draw::live && s.g.puts == 0); // Photo mode with no pose keeps the live hair.
  s.pick(c, {kLong});
  assert(s.g.draw(c) == Draw::skinned && s.g.redraws[c] == 1 && s.cure.held());
  assert(s.g.get<uint8_t>(c + kClothOff) == 0x47 && s.g.get<uint8_t>(c + kStored) == 1);
  assert(s.cure.points.stored == kLong && s.cure.points.mesh == kHime);
  for (int k = 0; k < 10; ++k) { // Ten more poses, some frames each: no more work.
    s.pick(c, {kLong});
    s.frame();
    assert(s.g.draw(c) == Draw::skinned && s.g.redraws[c] == 1 && s.cure.taken == 1);
  }
  assert(s.g.get<uint8_t>(c + kTeleport) == 0);
  s.pick(c, {});
  assert(s.g.draw(c) == Draw::live && s.g.get<uint8_t>(c + kClothOff) == 0x46 && s.g.redraws[c] == 2);
  assert(s.g.get<uint8_t>(c + kTeleport) == kTeleportReset && !s.cure.held() && s.cure.given == 1);
  const int puts = s.g.puts;
  s.frame();
  assert(s.g.puts == puts);
}

// Which meshes count as SB's own: points stored for each piece, no more and no less than it has.
void counts() {
  const struct {
    std::vector<int32_t> mesh, stored;
    bool cured;
  } cases[] = {
      {{kLong - 1}, {kLong}, true},          // One point less: still not its own.
      {{100}, {kLong}, true},                //
      {{-1}, {kLong}, true},                 // A piece whose points cannot be counted.
      {{kLong, kHimeWarm}, {kLong}, true},   // A second piece without stored points: SB draws it as cloth.
      {{kLong, -1}, {kLong}, true},          // The same with points that cannot be counted.
      {{kLong, 5}, {kLong, 6}, true},        // The second piece differs.
      {{100, 6}, {kLong, 6}, true},          // The first one, behind the second in one bucket.
      {{}, {kLong}, false},                  // No cloth at all: SB never looks at the points.
      {{kLong}, {kLong, 6}, false},          // Stored points for a piece the mesh lacks.
  };
  for (const auto &t : cases)
    for (const bool inline_hash : {true, false}) {
      Sb s;
      const uint64_t c = s.g.component(s.g.mesh(t.mesh));
      s.g.me = s.g.character(c);
      s.pick(c, t.stored, inline_hash);
      assert(s.cure.held() == t.cured && s.g.off(c) == t.cured && (s.g.puts != 0) == t.cured);
      assert(s.g.draw(c) != Draw::wrong);
    }
}

// The hair changed while a pose is worn: right in the drawing data SB makes inside the change.
void mesh_change() {
  Sb s;
  const uint64_t own = s.g.mesh({kLong}), hime = s.g.mesh({kHime}), other = s.g.mesh({50});
  const uint64_t c = s.g.component(own);
  s.g.me = s.g.character(c);
  s.pick(c, {kLong});
  assert(s.g.draw(c) == Draw::stored);
  s.dress(c, hime);
  assert(s.g.draw(c) == Draw::skinned);
  s.dress(c, other);
  assert(s.g.draw(c) == Draw::skinned && s.cure.taken == 1);
  s.dress(c, own); // SB's own again: its stored points back at once.
  assert(s.g.draw(c) == Draw::stored && !s.cure.held());
  s.dress(c, hime);
  assert(s.g.draw(c) == Draw::skinned);
  s.dress(c, 0); // A character with no ponytail mesh.
  assert(!s.g.off(c) && !s.cure.held());
  s.frame();
  assert(!s.g.off(c));
  // Another component's mesh in the same pose changes nothing on ours.
  s.dress(c, hime);
  const uint64_t body = s.g.component(own);
  s.g.store(body, {kLong});
  s.dress(body, hime);
  assert(s.g.off(c) && !s.g.off(body));
}

// sbo off gives SB's state back while the pose is still on.
void sbo_off() {
  Sb s;
  const uint64_t c = s.g.component(s.g.mesh({kHime}));
  s.g.me = s.g.character(c);
  s.pick(c, {kLong});
  s.on = false;
  s.frame();
  assert(!s.g.off(c) && !s.cure.held() && s.g.get<uint8_t>(c + kStored) == 1 && s.g.redraws[c] == 2);
  const int puts = s.g.puts;
  s.pick(c, {kLong});
  s.frame();
  assert(s.g.puts == puts);
  s.on = true;
  s.frame();
  assert(s.g.off(c) && s.cure.held());
}

// Another character, a new component, a map change: the old one is given back while it lives, never touched once gone.
void character_change() {
  Sb s;
  const uint64_t hime = s.g.mesh({kHime}), c = s.g.component(hime), d = s.g.component(hime);
  const uint64_t first = s.g.character(c), second = s.g.character(d);
  s.g.me = first;
  s.pick(c, {kLong});
  s.g.store(d, {kLong}); // SB picks a pose for every character in the photo: theirs are left alone.
  s.frame();
  assert(s.g.off(c) && !s.g.off(d));
  s.g.me = second;
  s.frame();
  assert(!s.g.off(c) && s.g.off(d) && s.cure.held());
  s.g.me = 0; // A load: no character.
  s.frame();
  assert(!s.g.off(d) && !s.cure.held());

  for (const int reused : {0, 1, 2}) {
    Sb t;
    const uint64_t mesh = t.g.mesh({kHime}), e = t.g.component(mesh);
    t.g.me = t.g.character(e);
    t.pick(e, {kLong});
    const int puts = t.g.puts;
    const Game::Item item = t.g.items[e];
    t.g.items.erase(e);
    if (reused == 1) // Another object at its place, with another item.
      t.g.items[e] = {item.index + 1, item.serial};
    if (reused == 2) // The same item given out again.
      t.g.items[e] = {item.index, item.serial + 1};
    t.g.me = 0;
    t.frame();
    assert(t.g.puts == puts && !t.cure.held());
  }
  { // A component SB destroyed but still lists is not written.
    Sb t;
    const uint64_t e = t.g.component(t.g.mesh({kHime}));
    t.g.me = t.g.character(e);
    t.g.items.erase(e);
    t.pick(e, {kLong});
    assert(t.g.puts == 0 && !t.cure.held());
  }
  { // A character with fewer slots.
    Sb t;
    const uint64_t e = t.g.component(t.g.mesh({kHime}));
    t.g.me = t.g.character(e);
    t.g.set<int32_t>(t.g.me + kSlotCount, 3);
    t.pick(e, {kLong});
    assert(t.g.puts == 0);
  }
}

// A bit SB or a Blueprint set is theirs: never taken, never cleared. Ours cleared by another is set again.
void other_owner() {
  Sb s;
  const uint64_t c = s.g.component(s.g.mesh({kHime}));
  s.g.me = s.g.character(c);
  s.g.set<uint8_t>(c + kClothOff, kClothOffBit);
  s.pick(c, {kLong});
  s.pick(c, {});
  s.on = false;
  s.frame();
  assert(s.g.off(c) && s.g.puts == 0 && !s.cure.held());
  s.on = true;
  s.g.set<uint8_t>(c + kClothOff, 0);
  s.pick(c, {kLong});
  s.g.set<uint8_t>(c + kClothOff, 0);
  s.frame();
  assert(s.g.off(c) && s.cure.held() && s.cure.taken == 2);
}
} // namespace

// The glue's tick on the same fake game. The Windows side is stood in for: a write to a page, SB's slot, the thread,
// SB's functions. No fault is raised here, so __except never runs.
namespace sbo::pose {
namespace {
namespace guard = sbo::setting_guard;
Game *world = nullptr;
uint8_t pick_bytes[sizeof photo::kPosePickPrologue];
uintptr_t base = reinterpret_cast<uintptr_t>(pick_bytes) - (photo::kPosePick - game::kImageBase);
uint64_t slot = 0;
bool blocked = false, page_opens = true;

template <class T> T at(uintptr_t address) { return world->get<T>(address); }
bool anim_live(uint64_t object, int32_t *index, int32_t *serial) { return world->live(object, index, serial); }
uint32_t GetCurrentThreadId() { return 7; }
uint64_t sb_player() { return world->player(); }
void sb_redraw(uint64_t component) { world->redraw(component); }
void sb_set_mesh(void *component, void *mesh, uintptr_t) {
  world->set<uint64_t>(reinterpret_cast<uint64_t>(component) + photo::kMesh, reinterpret_cast<uint64_t>(mesh));
}
template <class F> F game_function(uint64_t address) {
  assert(address == photo::kPlayer || address == photo::kRedraw || address == photo::kSetMesh);
  return reinterpret_cast<F>(address == photo::kPlayer   ? reinterpret_cast<void *>(&sb_player)
                             : address == photo::kRedraw ? reinterpret_cast<void *>(&sb_redraw)
                                                         : reinterpret_cast<void *>(&sb_set_mesh));
}
bool guard_write(uintptr_t to, const uint8_t *bytes, size_t n) {
  if (page_opens)
    std::memcpy(reinterpret_cast<void *>(to), bytes, n);
  return page_opens;
}
uint8_t *guard_make_tramp(const uint8_t *, size_t, uint64_t) { return pick_bytes; } // Never called through here.
bool swap_slot(uint64_t address, uint64_t from, uint64_t to, uint64_t &held) {
  assert(address == photo::kSetMeshSlot);
  held = slot;
  if (slot == from)
    slot = to;
  return true;
}
} // namespace
} // namespace sbo::pose
#undef __try // libstdc++ has one, for its headers above.
#define __declspec(x)
#define __try if (true)
#define __except(...) else
#include "online/photo/pose_hair_game.inc"
#undef __declspec
#undef __try
#undef __except

namespace sbo::pose {
namespace {
void glue_tick() {
  const uint64_t sb = base + (photo::kSetMesh - game::kImageBase);
  enum { none, bytes, slot_taken, page };
  for (const int refusal : {bytes, slot_taken, page, none}) {
    Game g;
    world = &g;
    const uint64_t c = g.component(g.mesh({kHime}));
    g.me = g.character(c);
    g.store(c, {kLong}); // The pose is worn before the DLL's first tick.
    std::memcpy(pick_bytes, photo::kPosePickPrologue, sizeof pick_bytes);
    pick_bytes[0] ^= refusal == bytes;
    slot = refusal == slot_taken ? 1 : sb;
    page_opens = refusal != page;
    blocked = pose_hair_refused = false;
    pose_hair_tick();
    if (refusal != none) { // sbo_tick never calls again: nothing may be held.
      assert(pose_hair_refused && !pose_hair_patched && !pose_hair.held() && g.puts == 0);
      assert(slot == (refusal == slot_taken ? 1 : sb));
      continue;
    }
    assert(pose_hair_patched && pose_hair.held() && g.off(c) && slot != sb && pick_bytes[0] == 0x48);
    const uint64_t own = g.mesh({kLong});
    pose_hair_set_mesh(reinterpret_cast<void *>(c), reinterpret_cast<void *>(own), 1);
    assert(!g.off(c) && g.get<uint64_t>(c + photo::kMesh) == own);
    pose_hair_set_mesh(reinterpret_cast<void *>(c), reinterpret_cast<void *>(g.mesh({kHime})), 1);
    assert(g.off(c));
    blocked = true; // sbo off, first with a page that stays shut: the bit goes at once, the hooks a frame later.
    page_opens = false;
    pose_hair_tick();
    assert(pose_hair_patched && !pose_hair.held() && !g.off(c));
    page_opens = true;
    pose_hair_tick();
    assert(!pose_hair_patched && !g.off(c) && slot == sb);
    assert(guard::pinned(pick_bytes, photo::kPosePickPrologue));
  }
}
} // namespace
} // namespace sbo::pose

int main() {
  static_assert(sizeof kPosePickPrologue == kPosePickResume - kPosePick);
  static_assert(kSetMeshSlot == 0x145c7cfa0 + 0x910);
  own_ponytail();
  pack_ponytail();
  counts();
  mesh_change();
  sbo_off();
  character_change();
  other_owner();
  sbo::pose::glue_tick();
  std::puts("pose_hair_test: ok");
}
