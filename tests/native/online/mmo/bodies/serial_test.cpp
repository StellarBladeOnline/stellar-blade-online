// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/mmo/bodies/serial.h: a kept serial of 0 takes the object's first serial once (issue #231); a kept serial
// that changes, or goes back to 0, names another object.
#include "online/mmo/bodies/serial.h"

#include <cassert>
#include <cstdio>

using sbo::mmo::bodies::same_serial;

int main() {
  { // first_weak_pointer: the realm AnimBP instance kept with no serial, then its first montage gives it 1042.
    int32_t kept = 0;
    assert(same_serial(kept, 0));
    assert(same_serial(kept, 1042) && kept == 1042);
    assert(same_serial(kept, 1042));
    assert(!same_serial(kept, 1077) && kept == 1042); // Another object in the same item.
    assert(!same_serial(kept, 0) && kept == 1042);    // The item freed and taken again.
  }
  { // serial_at_take: kept with its serial, it must stay.
    int32_t kept = 2001;
    assert(same_serial(kept, 2001));
    assert(!same_serial(kept, 2002) && kept == 2001);
  }
  std::puts("online/mmo/bodies serial_test ok");
}
