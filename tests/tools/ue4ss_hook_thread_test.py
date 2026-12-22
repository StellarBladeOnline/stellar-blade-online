#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The hook-thread fix of ue4ss/patches/0003 (issue 237). is_off_game_thread, luaL_ref, luaL_unref, lua_ref_ue4ss and
lua_unref_ue4ss as the patch writes them, compiled with the host's C++ compiler over stand-ins for UE4SS and Lua's
internals. The refs are compared with Lua 5.4.7's own luaL_ref and luaL_unref. The order of the checks in the hooks, the
registrations that no longer push onto the hook thread, the registry anchor and uninstall's lock are read in the
patch's text. The rest needs the Windows build and a game test. UE4SS has no C++ unit tests of its own.
Run: python3 tests/tools/ue4ss_hook_thread_test.py"""
import re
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

# uninstall walks and erases g_hooked_script_function_data under the lock that RegisterHook and the hook's removal hold.
marks = hunk_with(lua_mod, 'std::unique_lock<std::recursive_mutex> hook_data_guard{m_thread_actions_mutex};')
assert 'hook_data_guard{m_thread_actions_mutex};\n\n        // Mark all hooks for this mod as scheduled_for_removal FIRST' \
    in marks, marks
unhooks = hunk_with(lua_mod, 'hook_data_guard.unlock();\n\n        // Remove any pending game thread actions')
assert 'UnregisterHook(item->post_callback_id);\n            }\n        }\n        hook_data_guard.unlock();' in unhooks
erase = hunk_with(lua_mod, 'hook_data_guard.lock();')
assert erase.index('hook_data_guard.lock();') < erase.index('std::erase_if(g_hooked_script_function_data') \
    < erase.index('hook_data_guard.unlock();'), erase

# luaL_ref and luaL_unref leave the free-list work to one API call each in lapi.c. Each takes the lock once and calls no
# other API function inside it, as every API call does: a memory error in luaH_setint leaves the lock to the code that
# catches it. A second lock level around nested API calls would stay held for good and block every other Lua thread.
aux = hunk_with(lauxlib, 'LUALIB_API int luaL_ref (lua_State *L, int t) {')
assert 'lua_lock' not in aux and 'lua_unlock' not in aux, aux
aux = '\n'.join([function(aux, 'LUALIB_API int luaL_ref (lua_State *L, int t) {', '}'),
                 function(aux, 'LUALIB_API void luaL_unref (lua_State *L, int t, int ref) {', '}')])
lapi = hunk_with(new_side('deps/first/LuaRaw/src/lapi.c'), 'LUA_API int lua_ref_ue4ss (')
kernel = [function(lapi, 'static void rawgetint (lua_State *L, Table *t, lua_Integer n, TValue *v) {', '}'),
          function(lapi, 'LUA_API int lua_ref_ue4ss (lua_State *L, int idx, lua_Integer freelist) {', '}'),
          function(lapi, 'LUA_API void lua_unref_ue4ss (lua_State *L, int idx, lua_Integer freelist,', '}')]
for body in kernel:
    calls = re.findall(r'\b(lua_\w+)\s*\(', body.split('\n', 1)[1])
    assert set(calls) <= {'lua_lock', 'lua_unlock', 'lua_assert'}, calls
    assert calls.count('lua_lock') == calls.count('lua_unlock') == (body is not kernel[0]), body
kernel = '\n'.join(kernel)

CHECK = """#include <cstdio>
#include <cstdlib>
#include <map>
#include <new>
#include <thread>
namespace Unreal
{
    static std::thread::id game_thread{};
    static bool IsGameThreadInitialized() { return game_thread != std::thread::id{}; }
    static bool IsInGameThreadRaw() { return IsGameThreadInitialized() && std::this_thread::get_id() == game_thread; }
}
%s

// Stand-ins for Lua's internals. A table is a map. luaH_setint throws std::bad_alloc, as Lua throws LUA_ERRMEM, when a
// full table needs a new key. The lock counts its depth and how often it was taken.
typedef long long lua_Integer;
struct TValue { int tt; lua_Integer i; };  // tt: 0 nil, 1 integer.
struct Table { std::map<lua_Integer, TValue> slots; bool full{}; };
struct lua_State { int depth{}; int locks{}; Table registry{}; TValue stack[4]{}; struct { TValue* p; } top{stack}; };
#define LUA_API
#define LUALIB_API
#define LUA_REGISTRYINDEX (-1001000)
#define LUA_REFNIL (-1)
#define lua_lock(L) (++(L)->locks, ++(L)->depth)
#define lua_unlock(L) (--(L)->depth)
#define lua_assert(x) ((void)0)
#define api_checknelems(L, n) ((void)0)
#define s2v(o) (o)
#define obj2gco(t) (t)
#define luaC_barrierback(L, p, v) ((void)0)
#define isempty(v) ((v)->tt == 0)
#define ttisnil(v) ((v)->tt == 0)
#define ttisinteger(v) ((v)->tt == 1)
#define setnilvalue(v) ((v)->tt = 0)
#define setobj(L, a, b) (*(a) = *(b))
#define setivalue(v, x) ((v)->tt = 1, (v)->i = (x))
#define tointeger(v, p) ((v)->tt == 1 ? (*(p) = (v)->i, 1) : 0)
static Table* gettable(lua_State* L, int) { return &L->registry; }
static const TValue* luaH_getint(Table* t, lua_Integer k)
{
    static const TValue absent{};
    const auto it = t->slots.find(k);
    return it == t->slots.end() ? &absent : &it->second;
}
static void luaH_setint(lua_State*, Table* t, lua_Integer k, TValue* v)
{
    if (t->full && !t->slots.count(k)) throw std::bad_alloc{};
    t->slots[k] = *v;
}
static unsigned long long luaH_getn(Table* t)
{
    unsigned long long n = 0;
    while (t->slots.count(n + 1) && t->slots[n + 1].tt) ++n;
    return n;
}
static int lua_isnil(lua_State* L, int) { return L->top.p[-1].tt == 0; }
static void lua_pop(lua_State* L, int n) { L->top.p -= n; }
%s
#define freelist 3  // lauxlib.c defines it after lua.h.
%s

// Lua 5.4.7's luaL_ref and luaL_unref, on a map: the free list in t[freelist], a new ref at the border + 1.
static TValue get(std::map<lua_Integer, TValue>& t, lua_Integer k)
{
    const auto it = t.find(k);
    return it == t.end() ? TValue{} : it->second;
}
static int reference_ref(std::map<lua_Integer, TValue>& t, TValue v)
{
    if (!v.tt) return LUA_REFNIL;
    lua_Integer ref = 0;
    if (!get(t, freelist).tt) t[freelist] = TValue{1, 0};
    else ref = get(t, freelist).i;
    if (ref) t[freelist] = get(t, ref);
    else while (get(t, ++ref).tt) {}
    t[ref] = v;
    return int(ref);
}
static void reference_unref(std::map<lua_Integer, TValue>& t, int ref)
{
    if (ref < 0) return;
    t[ref] = get(t, freelist);
    t[freelist] = TValue{1, ref};
}
static int ref(lua_State* L, TValue v)
{
    *L->top.p++ = v;
    return luaL_ref(L, LUA_REGISTRYINDEX);
}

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

    // The same refs and the same table as Lua's own code, over a run that takes, frees and takes slots again.
    lua_State L{};
    std::map<lua_Integer, TValue> expected{{1, {1, 1}}, {2, {1, 2}}};      // LUA_RIDX_MAINTHREAD, LUA_RIDX_GLOBALS.
    L.registry.slots = expected;
    int live[64]{}, count = 0;
    std::srand(237);
    for (int i = 1; i <= 5000; ++i)
    {
        if (count < 64 && (count == 0 || std::rand() %% 3))
        {
            const TValue v = std::rand() %% 10 ? TValue{1, 1000 + i} : TValue{};  // A nil now and then: LUA_REFNIL.
            const int locks = L.locks, got = ref(&L, v), want = reference_ref(expected, v);
            EXPECT(got == want && L.locks == locks + (v.tt ? 1 : 0) && L.depth == 0 && L.top.p == L.stack);
            if (got >= 0) live[count++] = got;
        }
        else
        {
            const int k = std::rand() %% count, locks = L.locks;
            luaL_unref(&L, LUA_REGISTRYINDEX, live[k]);
            reference_unref(expected, live[k]);
            EXPECT(L.locks == locks + 1 && L.depth == 0);
            live[k] = live[--count];
        }
    }
    const int locks = L.locks;
    luaL_unref(&L, LUA_REGISTRYINDEX, LUA_REFNIL);
    EXPECT(L.locks == locks);                                              // LUA_REFNIL: no call, no lock.
    EXPECT(L.registry.slots.size() == expected.size() && L.registry.slots.size() > 40);
    for (const auto& [k, v] : expected)
    {
        EXPECT(L.registry.slots[k].tt == v.tt && L.registry.slots[k].i == v.i);
    }

    // A memory error in luaL_ref. lua_pcall takes the lock, lets it go while the C function runs and lets it go once after
    // the error: the level held when the error was thrown. So the lock must be free again.
    L.registry.full = true;
    while (L.registry.slots.count(luaH_getn(&L.registry) + 1)) L.registry.slots.erase(luaH_getn(&L.registry) + 1);
    L.registry.slots[freelist] = TValue{1, 0};                             // No free slot: luaL_ref needs a new key.
    int status = 0;
    lua_lock(&L);                                                          // lua_pcall.
    try
    {
        lua_unlock(&L);                                                    // The C function runs unlocked.
        ref(&L, TValue{1, 7});
        lua_lock(&L);
    }
    catch (const std::bad_alloc&)
    {
        status = 4;                                                        // LUA_ERRMEM.
    }
    lua_unlock(&L);
    EXPECT(status == 4 && L.depth == 0);
    std::printf("ok\\n");
    return 0;
}
""" % ('namespace RC\n{\n' + gate + '\n}\nusing RC::is_off_game_thread;', kernel, aux)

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
