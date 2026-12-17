#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The hook-thread fix of ue4ss/patches/0003 (issue 237). is_off_game_thread and luaL_unref as the patch writes them,
compiled with the host's C++ compiler over stand-ins for UE4SS and the Lua API. The order of the checks in the hooks,
the registrations that no longer push onto the hook thread and the registry anchor are read in the patch's text. The
rest needs the Windows build and a game test. UE4SS has no C++ unit tests of its own.
Run: python3 tests/tools/ue4ss_hook_thread_test.py"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATCH = ROOT / 'ue4ss/patches/0003-fix-Lua-keep-other-threads-off-a-mod-s-hook-thread.patch'


def new_side(path):
    """Each hunk of path in the patch as its text after the patch: context and added lines."""
    hunks, current, in_file = [], None, False
    for line in PATCH.read_text(encoding='utf-8').splitlines():
        if line.startswith('diff --git '):
            in_file = line.endswith(f' b/{path}')
        elif in_file and line.startswith('@@'):
            current = []
            hunks.append(current)
        elif in_file and current is not None and line[:1] in (' ', '+') and not line.startswith('+++'):
            current.append(line[1:])
    return ['\n'.join(hunk) for hunk in hunks]


def function(text, signature, end):
    """The lines of text from signature to the first line equal to end after it."""
    lines = text.splitlines()
    start = lines.index(signature)
    return '\n'.join(lines[start:lines.index(end, start) + 1])


def hunk_with(hunks, needle):
    found = [hunk for hunk in hunks if needle in hunk]
    assert len(found) == 1, (needle, len(found))
    return found[0]


lua_mod = new_side('UE4SS/src/Mod/LuaMod.cpp')
lauxlib = new_side('deps/first/LuaRaw/src/lauxlib.c')
diff_lines = PATCH.read_text(encoding='utf-8').splitlines()

# Every hook checks the thread before its first Lua call. Unknown game thread: the hooks run as before.
gate = function(hunk_with(lua_mod, 'static auto is_off_game_thread()'),
                '    static auto is_off_game_thread() -> bool', '    }')
pre = hunk_with(lua_mod, 'if (lua_data.scheduled_for_removal) return;')
assert pre.index('if (is_off_game_thread())') < pre.index('lua_data.lua.registry().get_function_ref('), pre
assert 'lua_data.warned_off_game_thread.exchange(true)' in pre
post = hunk_with(lua_mod, 'static auto lua_unreal_script_function_hook_post(')
assert post.index('if (is_off_game_thread())') < post.index('auto& lua_data = *static_cast'), post
removal = hunk_with(lua_mod, 'if (lua_data.scheduled_for_removal)\n')
assert removal.index('std::lock_guard<std::recursive_mutex> guard{LuaMod::m_thread_actions_mutex};') \
    < removal.index('get_function_name_without_prefix'), removal
process_event = hunk_with(lua_mod, '[[maybe_unused]] void* Parms) -> void')
assert process_event.index('if (is_off_game_thread())') < process_event.index('// Only tried, not waited for'), \
    process_event
# script_hook: off the game thread it only tries the lock, warns once and runs no callback.
script = hunk_with(lua_mod, 'static auto script_hook(')
assert '''        if (!off_game_thread)
        {
            guard.lock();
        }
        else if (!guard.try_lock())
        {
            return;
        }''' in script, script
warn = hunk_with(lua_mod, 'if (data && off_game_thread)')
assert warn.index('return;') < warn.index('const auto& callback_data = data->callback_data;'), warn

# Registrations take the ref on the caller's stack. Only a console command another mod registered first still moves the
# function into that mod's state.
removed = [line for line in diff_lines if line.startswith('-') and 'lua_xmove(' in line]
added = [line for line in diff_lines if line.startswith('+') and 'lua_xmove(' in line]
assert len(removed) == 27 and len(added) == 2, (len(removed), len(added))  # 25 calls gone, 2 moved under an if.
for hunk in [hunk for hunk in lua_mod if 'lua_xmove(' in hunk]:
    assert '            if (!own_hook_thread)\n            {\n                lua_xmove(' in hunk, hunk
assert not [line for line in diff_lines if line.startswith('+') and 'hook_lua->get_lua_state()' in line]

# The hook thread's anchor stays for the mod's life: no caller gets a ref it could release.
anchor = hunk_with(lua_mod, 'static int ensure_hook_thread_exists(')
anchor = anchor[anchor.index('    static int ensure_hook_thread_exists(LuaMod* mod)'):]
assert anchor.index('guard{LuaMod::m_thread_actions_mutex};') < anchor.index('if (mod->m_hook_lua == nullptr)')
assert '            luaL_ref(mod->lua().get_lua_state(), LUA_REGISTRYINDEX);\n            return LUA_REFNIL;\n' \
       '        }\n\n        // Thread already exists and is already anchored' in anchor, anchor
assert 'thread_ref' not in anchor, anchor

# luaL_ref holds the lock from after its nil case to its return. Its middle is not in the patch: only the ends are read.
ref_start = hunk_with(lauxlib, 'LUALIB_API int luaL_ref (lua_State *L, int t) {')
assert '    return LUA_REFNIL;  /* \'nil\' has a unique fixed reference */\n  }\n  lua_lock(L);\n' \
       '  t = lua_absindex(L, t);' in ref_start, ref_start
ref_end = hunk_with(lauxlib, 'LUALIB_API void luaL_unref (')
assert '  lua_rawseti(L, t, ref);\n  lua_unlock(L);\n  return ref;\n}' in ref_end, ref_end
unref = function(ref_end, 'LUALIB_API void luaL_unref (lua_State *L, int t, int ref) {', '}')

CHECK = '''#include <cstdio>
#include <thread>
namespace Unreal
{
    static std::thread::id game_thread{};
    static bool IsGameThreadInitialized() { return game_thread != std::thread::id{}; }
    static bool IsInGameThreadRaw() { return IsGameThreadInitialized() && std::this_thread::get_id() == game_thread; }
}
%s

// The Lua API calls luaL_unref makes, each counted with the depth of the lock around it.
struct lua_State { int depth{}; int calls{}; int unlocked_calls{}; };
#define LUALIB_API
#define LUA_REGISTRYINDEX (-1001000)
#define freelist 3
#define lua_lock(L) (++(L)->depth)
#define lua_unlock(L) (--(L)->depth)
#define lua_assert(x) ((void)0)
static void api(lua_State* L) { ++L->calls; L->unlocked_calls += L->depth == 0; }
static int lua_absindex(lua_State* L, int i) { api(L); return i; }
static int lua_rawgeti(lua_State* L, int, long long) { api(L); return 3; }
static void lua_rawseti(lua_State* L, int, long long) { api(L); }
static void lua_pushinteger(lua_State* L, long long) { api(L); }
%s

#define EXPECT(x) if (!(x)) { std::printf("failed: %%s\\n", #x); return 1; }
int main()
{
    bool worker_off{};
    EXPECT(!is_off_game_thread());                                         // Before the first engine tick.
    std::thread([&] { worker_off = is_off_game_thread(); }).join();
    EXPECT(!worker_off);                                                   // Hooks run as before.
    Unreal::game_thread = std::this_thread::get_id();
    EXPECT(!is_off_game_thread());                                         // The game thread runs Lua.
    std::thread([&] { worker_off = is_off_game_thread(); }).join();
    EXPECT(worker_off);                                                    // A worker does not.

    lua_State L{};
    luaL_unref(&L, LUA_REGISTRYINDEX, 5);
    EXPECT(L.calls == 5 && L.unlocked_calls == 0 && L.depth == 0);         // One lock around all five calls.
    luaL_unref(&L, LUA_REGISTRYINDEX, -1);
    EXPECT(L.calls == 5 && L.depth == 0);                                  // LUA_REFNIL: no call, no lock.
    std::printf("ok\\n");
    return 0;
}
''' % ('namespace RC\n{\n' + gate + '\n}\nusing RC::is_off_game_thread;', unref)

compiler = shutil.which('g++') or shutil.which('clang++')
if not compiler:
    sys.exit('ue4ss_hook_thread_test: no g++ or clang++ on PATH')
with tempfile.TemporaryDirectory() as tmp:
    source, binary = Path(tmp) / 'check.cpp', Path(tmp) / 'check'
    source.write_text(CHECK, encoding='utf-8')
    subprocess.run([compiler, '-std=c++20', '-Wall', '-Werror', '-pthread', '-o', str(binary), str(source)],
                   check=True)
    out = subprocess.run([str(binary)], capture_output=True, text=True, timeout=30)
    assert out.returncode == 0 and out.stdout == 'ok\n', (out.returncode, out.stdout)

print('ue4ss_hook_thread_test: ok')
