// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The coop save slot: the slot read, the save names, the switch and the probe, for the worker.

namespace sbo::pose {

namespace {
// The name's compare-and-swap. clang-cl catches a fault only in a function the __try calls, so the write stays out of
// line; a fault (the entry freed since its read) is a failed swap, which latches the switch off.
__declspec(noinline) bool cas_body(uint64_t at, uint64_t expected, uint64_t desired) {
  return InterlockedCompareExchange64(reinterpret_cast<volatile LONG64 *>(at), static_cast<LONG64>(desired),
                                      static_cast<LONG64>(expected)) == static_cast<LONG64>(expected);
}
bool guarded_cas(uint64_t at, uint64_t expected, uint64_t desired) {
  __try {
    return cas_body(at, expected, desired);
  } __except (EXCEPTION_EXECUTE_HANDLER) {
    return false;
  }
}
} // namespace
slot::Saves saves() {
  if (pinned && !blocked)
    names.update(slot::find(base, rpm));
  return saves_now();
}
std::string saves_why() { return !pinned ? engine_reason : blocked ? std::string("sbo off") : names.why(); }
int load_mode(bool after_off) {
  return pinned && (after_off || !blocked) ? slot::field(base, rpm, slot::kLoadMode) : slot::kUnread;
}
std::string saves_switch(bool coop) {
  if (!pinned || blocked)
    return saves_why();
  return names.swap(base, rpm, guarded_cas, coop);
}
std::string saves_online() {
  if (!pinned || blocked)
    return saves_why();
  return names.swap_online(base, rpm, guarded_cas);
}
// The name back from StellarBladeOnln to the player's own saves or the coop copies (online/saves/request.h's pass), the
// same compare-and-swap and read-back. After sbo off too: a name left on Onln would send her title's Continue, Load
// Game and New Game to the Online shell. Empty once the name reads the asked one; else why not.
std::string saves_back(bool coop) {
  if (!pinned)
    return engine_reason;
  const slot::Saves to = coop ? slot::Saves::coop : slot::Saves::main;
  if (const slot::Saves now = names.update(slot::find(base, rpm)); now != slot::Saves::online)
    return std::string("the save name reads ") + slot::saves_name(now);
  if (!guarded_cas(names.tail(), slot::kOnln, coop ? slot::kCoop : slot::kSave))
    return "the save name could not be written";
  if (names.update(slot::find(base, rpm)) != to)
    return "the save name was written but did not read back: restart the game before you play";
  return {};
}
std::string saves_probe() {
  if (!pinned || blocked)
    return "saves probe: off: " + (blocked ? std::string("sbo off") : engine_reason);
  return slot::probe(base, rpm);
}
bool loopback() { return engine_on && loopback_on; }
bool local_vitals(sbo::Vitals &out, uint64_t &took_us) {
  took_us = 0;
  if (!pinned || blocked)
    return false;
  const uint64_t start = clock_us();
  const bool ok = fight::vitals(base, rpm, out);
  took_us = clock_us() - start;
  ++vitals_reads;
  vitals_max_us = std::max(vitals_max_us, took_us);
  return ok;
}

} // namespace sbo::pose
