// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
// Part of glue/tick.cpp, one translation unit with it (see there).
// The mouse wheel for sbo_wheel (closet/keys.h's wheel_answer) and the Up and Down arrow presses for sbo_navpress, on
// the game thread: GetAsyncKeyState cannot see the wheel, UE4SS's binds miss a press shorter than their poll. Its first
// read in front subclasses SB's game window, the foreground window of class UnrealWindow, through closet/keys.h's
// WheelHook. Ghidra, build 26123051: the window creation function FUN_142bfb0c0 calls CreateWindowExW at 0x142bfb34b
// with the class name L"UnrealWindow" at 0x145fcb070, loaded at 0x142bfb32a. Its failure path loads "Window Creation
// Failed!" at 0x145fca960. The new window procedure adds each WM_MOUSEWHEEL's delta to wheel_delta, counts each
// WM_KEYDOWN of VK_UP and VK_DOWN, each WM_LBUTTONDOWN and each WM_LBUTTONDBLCLK in nav_presses (closet/keys.h's
// NavPresses: sbo_navpress and sbo_clicks read them, sbo_navdrop drops them) and gives each WM_KEYDOWN to
// equip_page_key (closet/equip_hold_game.inc, included before: the keys 1 and 3 for sbo_equip_page_read), then hands
// every message on to the one it replaced. The DLL is pinned (DllMain), so the procedure stays loaded while the window
// lives. A window gone (IsWindow false) is replaced by the next one in front. sbo off subclasses nothing more and gives
// the old procedure back (wheel_give_back, from sbo_tick). Pure Win32: no game memory is read or written.

namespace sbo::pose {
namespace {
std::atomic<int> wheel_delta{0};
sbo::closet::NavPresses nav_presses; // The window procedure adds, the game thread reads and drops.
sbo::closet::WheelHook<HWND, WNDPROC> wheel_hook; // The game thread's (wheel_read, wheel_give_back).
LRESULT CALLBACK wheel_proc(HWND window, UINT message, WPARAM w, LPARAM l) {
  if (message == WM_MOUSEWHEEL)
    wheel_delta.fetch_add(GET_WHEEL_DELTA_WPARAM(w), std::memory_order_relaxed);
  else if (message == WM_KEYDOWN) {
    nav_presses.add(static_cast<int>(w));
    equip_page_key(static_cast<int>(w), static_cast<int64_t>(l)); // SB's page keys 1 and 3 over SB's grid.
  } else if (message == WM_LBUTTONDOWN) // The logical left button: swapped buttons already applied by Windows.
    nav_presses.add_click();
  else if (message == WM_LBUTTONDBLCLK) // A double click's second press (closet/keys.h's NavPresses: CS_DBLCLKS).
    nav_presses.add_double();
  return CallWindowProcW(wheel_hook.next.load(std::memory_order_acquire), window, message, w, l);
}
// WheelHook's Win on Win32. game: the class name read into 16 characters, so a longer name never matches.
struct WheelWin {
  HWND front() { return GetForegroundWindow(); }
  bool game(HWND h) {
    wchar_t name[16] = {};
    return GetClassNameW(h, name, 16) != 0 && lstrcmpW(name, L"UnrealWindow") == 0;
  }
  bool alive(HWND h) { return IsWindow(h) != 0; }
  WNDPROC proc(HWND h) { return reinterpret_cast<WNDPROC>(GetWindowLongPtrW(h, GWLP_WNDPROC)); }
  bool set(HWND h, WNDPROC p) { return SetWindowLongPtrW(h, GWLP_WNDPROC, reinterpret_cast<LONG_PTR>(p)) != 0; }
};
} // namespace

// sbo_wheel's answer: closet/keys.h's wheel_answer of the notches since the last read; no notch while no window of
// SB's is in front (in_front false), after sbo off or while its game window could not be subclassed. A window newly
// subclassed starts with no notch. Called on the game thread only.
int wheel_read(bool in_front) {
  static int carry = 0;
  WheelWin win;
  const HWND was = wheel_hook.window();
  const bool front = in_front && wheel_hook.hook(win, &wheel_proc, blocked);
  if (front && wheel_hook.window() != was)
    wheel_delta.store(0, std::memory_order_relaxed);
  return sbo::closet::wheel_answer(front, carry, wheel_delta.exchange(0, std::memory_order_relaxed));
}
// sbo_navpress's answer: closet/keys.h's press_answer of the Up and Down arrow presses since the last read, the rest
// kept; 1 while no window of SB's is in front, after sbo off or while its game window could not be subclassed. A
// window newly subclassed starts with no press. Called on the game thread only.
int nav_press_read(bool in_front) {
  WheelWin win;
  const HWND was = wheel_hook.window();
  const bool front = in_front && wheel_hook.hook(win, &wheel_proc, blocked);
  if (front && wheel_hook.window() != was)
    nav_presses.drop();
  return nav_presses.read(front);
}
// sbo_clicks' answer: closet/keys.h's read_clicks of the left mouse button's presses and double clicks since the last
// read, the rest kept; 1 while no window of SB's is in front, after sbo off or while its game window could not be
// subclassed. A window newly subclassed starts with no press. Called on the game thread only.
int click_read(bool in_front) {
  WheelWin win;
  const HWND was = wheel_hook.window();
  const bool front = in_front && wheel_hook.hook(win, &wheel_proc, blocked);
  if (front && wheel_hook.window() != was)
    nav_presses.drop();
  return nav_presses.read_clicks(front);
}
// sbo_navdrop: every press counted so far (arrows and clicks) forgotten (a closet page opens). Called on the game
// thread only.
void nav_press_drop() { nav_presses.drop(); }
// After sbo off, each frame from sbo_tick: the game window's procedure back, once (WheelHook's give_back).
void wheel_give_back() {
  WheelWin win;
  wheel_hook.give_back(win, &wheel_proc);
}
} // namespace sbo::pose
