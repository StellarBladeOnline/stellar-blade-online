// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there). SB's Hair Salon page opened for sbo_salon_open
// (world/residents/salon.h), on the game thread, under this part's latch. After sbo off the export answers off before
// any read. The UI manager's find and open and ui_reads are sbo devinfo's (glue/tick/debug_game_shared.inc).

namespace sbo::pose {
namespace {
std::atomic<bool> salon_faulted{false}; // The latch: off for the run after a fault.
std::atomic<uint64_t> salon_fault_code{0}, salon_fault_rva{0}, salon_fault_address{0};

// Out of line, since clang-cl catches a fault only in a function the __try calls.
__declspec(noinline) sbo::salon::Open salon_act() {
  using namespace sbo::salon;
  const devinfo::Reads r = ui_reads();
  const bool playing = devinfo::refuse(r, true) == devinfo::Why::none; // Client, manager, in game, playing.
  void *manager = reinterpret_cast<void *>(r.manager);
  const auto shows = [&](int32_t type) {
    return playing && game_function<FindUi>(devinfo::kFindUi)(manager, type) != nullptr;
  };
  const Plan p = plan(playing, shows(kSalonType), shows(kMenuType), playing ? at<int32_t>(r.manager + kPending) : 0);
  if (!p.ask)
    return p.answer;
  EmptyName empty{};
  return game_function<OpenUi>(devinfo::kOpenUi)(manager, kSalonType, nullptr, nullptr, 0, &empty, 0) ? p.answer
                                                                                                      : Open::locked;
}
sbo::salon::Open salon_open() {
  sbo::salon::Open answer = sbo::salon::Open::off;
  if (salon_faulted)
    return answer;
  __try {
    answer = salon_act();
  } __except (fault_filter(GetExceptionInformation(), salon_fault_code, salon_fault_rva, salon_fault_address)) {
    salon_faulted = true;
  }
  return salon_faulted ? sbo::salon::Open::off : answer;
}
} // namespace
} // namespace sbo::pose
