// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// online/presence/follow.h: follow tokens, the connect value's safety rules against the engine's own join strings, and
// +sbo_follow found in a Steam command line (wide, as GetCommandLineW gives it) and in a callback 337 string.
#include "online/presence/follow.h"

#include <cassert>
#include <cstdio>
#include <string>

using namespace sbo::presence;

int main() {
  assert(token_ok("abcdefghijklmnop") && token_ok("A-b_C0123456789xy") && token_ok(std::string(64, 'z')));
  for (const char *bad : {"", "abcdefghijklmno", "abcdefghijklmno!", "abcdefgh ijklmnop", "abcdefghijklmnop="})
    assert(!token_ok(bad));
  assert(!token_ok(std::string(65, 'z')));

  assert(safe_connect(connect_value("abcdefghijklmnop")));
  for (const char *bad : {"", "+connect 1.2.3.4", "+CONNECT_lobby 5", "x +Connect y", "-SteamConnectIP=1.2.3.4",
                          "steamconnectip=x", "tab\there"})
    assert(!safe_connect(bad));
  assert(!safe_connect(std::string(256, 'a')) && safe_connect(std::string(255, 'a')));

  const std::wstring steam = L"\"C:\\G\\SB\\Binaries\\Win64\\SB-Win64-Shipping.exe\" SB -DistributionPlatform=Steam "
                             L"+sbo_follow Tok3n_-abcdefghij";
  assert(follow_token(std::wstring_view(steam)) == "Tok3n_-abcdefghij");
  assert(follow_token(std::wstring_view(L"SB \"+sbo_follow\" x")) == ""); // A quoted word alone: no token after it.
  assert(follow_token(std::wstring_view(L"SB +sbo_follow    abcdefghijklmnop -x")) == "abcdefghijklmnop");
  assert(follow_token(std::wstring_view(L"SB x+sbo_follow abcdefghijklmnop")) == "");
  assert(follow_token(std::wstring_view(L"SB +sbo_followers abcdefghijklmnop")) == "");
  assert(follow_token(std::wstring_view(L"SB +sbo_follow short")) == "");
  assert(follow_token(std::wstring_view(L"SB +sbo_follow")) == "");
  assert(follow_token(std::wstring_view(L"SB +sbo_follow abcdefghijklmn\u00e9op")) == "");
  assert(follow_token(std::string_view("+sbo_follow abcdefghijklmnop")) == "abcdefghijklmnop"); // Callback 337.
  assert(follow_token(std::string_view("+connect_lobby 109775241234567890")) == "");
  std::puts("presence_follow_test ok");
}
