// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/presence/presence.h: sbo-presence.txt's head, its keys and their bounds, an unknown key skipped, a bad value
// failing the whole file, and a state's freshness.
#include "online/presence/presence.h"

#include <cassert>
#include <cstdio>

using namespace sbo::presence;

int main() {
  State s;
  assert(parse("presence 1\r\nsession=12-34\nsteam=1\ndiscord=0\njoin=1\ngroup=109775241234567890\nsize=3\n"
               "follow=abcdefghijklmnop\ndetails=Coop\nstate=Hosting\nstart=1795046400\nparty=3/4\nimage=sbo\n"
               "image_text=Stellar Blade Online\nnewer=whatever\n",
               s));
  assert(s.session == "12-34" && s.steam && !s.discord && s.join && s.group == 109775241234567890ull && s.size == 3);
  assert(s.follow == "abcdefghijklmnop" && s.details == "Coop" && s.state == "Hosting" && s.start == 1795046400);
  assert(s.party == 3 && s.party_max == 4 && s.image == "sbo" && s.image_text == "Stellar Blade Online");
  State t;
  assert(parse("presence 1\n", t) && !t.steam && t.group == 0 && t.details.empty());
  assert(parse("presence 1\n\ndetails=Fishing tournament\n", t) && t.details == "Fishing tournament");
  State keep = s;
  for (const char *bad : {"", "presence 2\n", "steam=1\n", "presence 1\nsteam=2\n", "presence 1\nsize=-1\n",
                          "presence 1\ngroup=018\n", "presence 1\ngroup=18446744073709551616\n",
                          "presence 1\nparty=5/4\n", "presence 1\nparty=4\n", "presence 1\nnoequals\n",
                          "presence 1\nstart=4102444801\n", "presence 1\nimage=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n"})
    assert(!parse(bad, keep));
  assert(keep.session == "12-34"); // A failed parse leaves out unchanged.
  assert(fresh(s, 0, "12-34") && fresh(s, kStaleMs - 1, "12-34"));
  assert(!fresh(s, kStaleMs, "12-34") && !fresh(s, 0, "99-1") && !fresh(t, 0, ""));
  std::puts("presence_presence_test ok");
}
