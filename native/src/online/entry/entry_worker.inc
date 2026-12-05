// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The online entry's probe, for the worker: the newestsave= status line (online/entry/newest.h), read only.

namespace coop::pose {

std::string entry_status() {
  if (!pinned || blocked)
    return "newestsave=off";
  return entry::line(base, rpm);
}

} // namespace coop::pose
