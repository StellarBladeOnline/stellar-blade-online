// Gun mode's copy of the bike worker's life read (vehicles/bike/bike_worker.inc).
// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// EVE's life state for fight/gunmode/wiring.lua's fallen(), which gives the death screen its keys back while she is
// down, also solo where link.life() gives nothing: fight::vitals' read of our FSBActor (ReadProcessMemory, which fails
// instead of faulting) at most each kGunLifeMs. Nothing is written to the game.

namespace sbo::pose {

namespace {
constexpr uint64_t kGunLifeMs = 250; // As the bike's read (game/bike.h's kLifeMs).
std::atomic<int32_t> gun_life{-1};   // -1 when it did not read.
std::atomic<uint64_t> gun_life_next{0};
} // namespace

// The status line's gun_life=<n> word, nothing when the read failed. Called on the pinned build before sbo off only
// (glue/tick/status.inc).
std::string gun_status() {
  if (const uint64_t now = GetTickCount64(); now >= gun_life_next) {
    sbo::Vitals v{};
    gun_life = fight::vitals(base, rpm, v) ? int32_t(v[sbo::vital::life]) : -1;
    gun_life_next = now + kGunLifeMs;
  }
  const int32_t life = gun_life;
  return life >= 0 ? " gun_life=" + std::to_string(life) : std::string();
}

} // namespace sbo::pose
