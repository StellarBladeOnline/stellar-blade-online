// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// A pack ponytail in a photo mode pose. At each pose pick SB's FUN_1420f5920 copies cloth points it stored for EVE's
// own ponytail (17,309 for the long one, 7,465 for the short one) into the component of mesh slot 3. It never looks at
// the mesh worn there. SB then draws that mesh's cloth with those points. FUN_14423c3c0 makes the graphics card's
// buffer from the stored count, so a mesh with more points reads past what was written. The hair is deformed.
//
// The cure is SB's own switch, bDisableClothSimulation. FUN_144558460 fills the drawing data. It tests that bit first
// (0x14455855a): set, it hands no cloth points over. FUN_144552e50 then draws the hair as an ordinary skinned mesh,
// which follows the head and the back. FUN_14453fc80, the processor's own skinning, tests the bit first too
// (0x14453fcd1). So the bit is set while the player's ponytail holds stored points that are not its mesh's. It is
// taken back once they go, once the mesh fits again and at sbo off.
//
// SB's own ponytail is told by the point counts: every cloth piece of the mesh worn has stored points, as many as its
// first LOD has. Its component is then never written. SB's asset EvePonytailSnapshot (30 poses, each with a long and a
// short set) and SB's two meshes hold one piece each, with the same two counts. A mesh path would not tell: a pack can
// replace SB's file under SB's name.
//
// SB's own code sets the bit in one function only, FUN_14491ec10 (BindClothToMasterPoseComponent), for a part that
// wears the same mesh as its leader. A Blueprint could set the property. So a bit found set is left alone.
//
// Pure: tests/native/online/photo/pose_hair_test.cpp drives it on fake memory. pose_hair_game.inc runs it on the game
// thread. Read in Ghidra on build 26123051, twice, on 2026-12-24. The Game it takes:
//   T get<T>(uint64_t address), void put(uint64_t address, uint8_t value): the game's memory;
//   uint64_t player(): the player's own character, 0 when none (FUN_142321bd0);
//   bool live(uint64_t object, int32_t *index, int32_t *serial): a live UObject, with its object item's two numbers;
//   void redraw(uint64_t component): FUN_14408e490.
#pragma once

#include <cstddef>
#include <cstdint>

#include "game/memory.h" // plausible

namespace sbo::photo {

// FUN_1420f5920(character RCX, pose FName RDX by value), void: photo mode's pose pick. Its three call sites are in
// FUN_1420f5300 (two) and FUN_1420f57f0. Its first 18 bytes are whole instructions with no RIP-relative operand: mov
// r11,rsp; push rbp; push rbx; push r13; lea rbp,[r11-0x5f]; sub rsp,0xf0. No jump of the function lands inside them.
// RAX is first written at 0x1420f5932, where the trampoline goes back.
constexpr uint64_t kPosePick = 0x1420f5920, kPosePickResume = 0x1420f5932;
constexpr uint8_t kPosePickPrologue[18] = {0x4c, 0x8b, 0xdc, 0x55, 0x53, 0x41, 0x55, 0x49, 0x8d,
                                           0x6b, 0xa1, 0x48, 0x81, 0xec, 0xf0, 0x00, 0x00, 0x00};
// SetSkeletalMesh(component RCX, mesh RDX, bool reinit pose R8B), void: FUN_14411a4f0, held by slot +0x910 of the
// vtable 0x145c7cfa0. FUN_1421bf180 gives that vtable to SB's own component class (USBSkeletalMeshComponent), the class
// of the mesh slots (FUN_14213a400). SB's dress FUN_1420c0ba0 and Lua's SetSkeletalMesh both call through the slot. It
// makes the drawing data again before it returns, so the bit must be right before it runs.
constexpr uint64_t kSetMesh = 0x14411a4f0, kSetMeshSlot = 0x145c7d8b0;
constexpr uint64_t kPlayer = 0x142321bd0; // FUN_142321bd0(): the player controller's ASBCharacter (+0x308), or 0.
constexpr uint64_t kRedraw = 0x14408e490; // FUN_14408e490(component): its drawing data made again at the frame's end.

// The mesh slots, as FUN_1420c3170 reads them: the character's records and their count, 0x2f0 bytes each, with the
// component at +0x28. Slot 3 is the ponytail.
constexpr size_t kSlots = 0x1fa8, kSlotCount = 0x1fb0, kSlotBytes = 0x2f0, kSlotComponent = 0x28;
constexpr int32_t kPonytail = 3;
// The component: its SkeletalMesh; the byte that says SB's stored cloth points are used, then their map (written by
// FUN_1420f5920 at 0x1420f6656 and 0x1420f665e); bDisableClothSimulation, bit 0; ClothTeleportMode, where 2 is what
// ForceClothNextUpdateTeleportAndReset writes (0x14491ed45). FUN_144545340 reads it at the next cloth step.
constexpr size_t kMesh = 0x568, kStored = 0xe70, kStoredMap = 0xe78, kClothOff = 0xc0e, kTeleport = 0xb9e;
constexpr uint8_t kClothOffBit = 1, kTeleportReset = 2;
// The map from a cloth piece's number to its points, as FUN_14455a1a0 looks one up: the elements, their count with the
// free ones, the free count, the inline hash or the hash pointer when not null, the hash size (a power of two). An
// element is 0xf0 bytes: its key at +0, its count of positions at +0x18, the next index at +0xe0.
constexpr size_t kMapCount = 8, kMapFree = 0x34, kMapHashInline = 0x38, kMapHash = 0x40, kMapHashSize = 0x48;
constexpr size_t kElement = 0xf0, kElementPoints = 0x18, kElementNext = 0xe0;
// The mesh's cloth pieces (MeshClothingAssets, pointers and their count). A piece's LODs (LodData) and their count; the
// first LOD's count of points at +8, the ArrayNum of PhysicalMeshData.Vertices, as FUN_144999ac0 reads it.
constexpr size_t kPieces = 0x340, kPieceCount = 0x348, kLods = 0xd8, kLodCount = 0xe0, kLodPoints = 8;

// The points of one cloth piece: SB's stored ones (-1: none stored) and the mesh's (-1: none could be counted).
struct Points {
  int32_t stored = 0, mesh = 0;
};

// The count of positions stored for cloth piece key on component, or -1 when SB stored none.
template <class Game> int32_t stored_points(Game &g, uint64_t component, int32_t key) {
  const uint64_t map = component + kStoredMap;
  const int32_t count = g.template get<int32_t>(map + kMapCount), size = g.template get<int32_t>(map + kMapHashSize);
  if (count == g.template get<int32_t>(map + kMapFree) || size <= 0)
    return -1;
  uint64_t hash = g.template get<uint64_t>(map + kMapHash);
  if (!hash)
    hash = map + kMapHashInline;
  const uint64_t elements = g.template get<uint64_t>(map);
  int32_t i = g.template get<int32_t>(hash + 4 * uint64_t(key & (size - 1)));
  for (int32_t seen = 0; i >= 0 && i < count && seen < count; ++seen) {
    const uint64_t e = elements + uint64_t(i) * kElement;
    if (g.template get<int32_t>(e) == key)
      return g.template get<int32_t>(e + kElementPoints);
    i = g.template get<int32_t>(e + kElementNext);
  }
  return -1;
}

// Whether every cloth piece of mesh has stored points on component, as many as its own. points: the first piece's that
// has not. A piece SB stored nothing for does not fit either: once the drawing data holds any piece, FUN_144556260
// (0x1445562c8) and FUN_144552e50 (0x144553391) draw every cloth section as cloth, whether its own piece is there or
// not. For a missing one no buffer is filled (0x14455356c). FUN_1420f5920 writes kStored = 1 only with a map that holds
// a piece (0x1420f664e).
template <class Game> bool fits(Game &g, uint64_t component, uint64_t mesh, Points &points) {
  const int32_t pieces = g.template get<int32_t>(mesh + kPieceCount);
  const uint64_t data = g.template get<uint64_t>(mesh + kPieces);
  for (int32_t k = 0; k < pieces; ++k) {
    const int32_t stored = stored_points(g, component, k);
    const uint64_t piece = g.template get<uint64_t>(data + 8 * uint64_t(k));
    const bool counted = game::plausible(piece) && g.template get<int32_t>(piece + kLodCount) > 0;
    const uint64_t lods = counted ? g.template get<uint64_t>(piece + kLods) : 0;
    const int32_t own = game::plausible(lods) ? g.template get<int32_t>(lods + kLodPoints) : -1;
    if (stored < 0 || own != stored) {
      points = {stored, own};
      return false;
    }
  }
  return true;
}

class PoseHair {
public:
  uint32_t taken = 0, given = 0; // For the log: how often the bit was set and taken back.
  Points points;                 // The counts that differed at the last set.

  bool held() const { return held_ != 0; }
  // Whether a mesh change on component needs a step first: stored points are on it, or our bit.
  template <class Game> bool due(Game &g, uint64_t component) const {
    return component == held_ || g.template get<uint8_t>(component + kStored) != 0;
  }

  // Each frame, right after SB's pose pick and right before a mesh change (component dressed gets mesh; 0 dressed: no
  // change). on: false at sbo off and after the fault, so a held bit goes.
  template <class Game> void step(Game &g, bool on, uint64_t dressed = 0, uint64_t mesh = 0) {
    const uint64_t c = ponytail(g);
    if (held_ && held_ != c) { // Another character or a new component: the bit goes while the old one still lives.
      int32_t index = 0, serial = 0;
      if (g.live(held_, &index, &serial) && index == index_ && serial == serial_)
        give_back(g);
      held_ = 0;
    }
    if (!c || (!held_ && !g.template get<uint8_t>(c + kStored)))
      return;
    if (c != dressed)
      mesh = g.template get<uint64_t>(c + kMesh);
    Points found;
    if (!on || !g.template get<uint8_t>(c + kStored) || !game::plausible(mesh) || fits(g, c, mesh, found)) {
      if (held_)
        give_back(g);
      return;
    }
    const uint8_t bits = g.template get<uint8_t>(c + kClothOff);
    if ((bits & kClothOffBit) || !g.live(c, &index_, &serial_))
      return;
    held_ = c; // Before the write: a fault after it still gives the bit back.
    g.put(c + kClothOff, bits | kClothOffBit);
    g.redraw(c);
    points = found;
    ++taken;
  }

private:
  template <class Game> static uint64_t ponytail(Game &g) {
    const uint64_t character = g.player();
    if (!character || g.template get<int32_t>(character + kSlotCount) <= kPonytail)
      return 0;
    const uint64_t slots = g.template get<uint64_t>(character + kSlots);
    if (!game::plausible(slots))
      return 0;
    const uint64_t c = g.template get<uint64_t>(slots + kPonytail * kSlotBytes + kSlotComponent);
    return game::plausible(c) ? c : 0;
  }
  // The bit back to 0, the live cloth started again from the hair's place now (it would jump from its last one).
  template <class Game> void give_back(Game &g) {
    const uint64_t c = held_;
    held_ = 0;
    g.put(c + kClothOff, uint8_t(g.template get<uint8_t>(c + kClothOff) & ~kClothOffBit));
    g.put(c + kTeleport, kTeleportReset);
    g.redraw(c);
    ++given;
  }

  uint64_t held_ = 0; // The component whose bit is ours.
  int32_t index_ = 0, serial_ = 0;
};

} // namespace sbo::photo
