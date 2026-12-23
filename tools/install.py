#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Checks and builds SBO, then copies it into Stellar Blade's UE4SS Mods folder (never while the game runs).
What an install replaces or removes is backed up first; --uninstall backs up the whole folder, then removes it. Both
leave the folder SurvivalProtocol in it alone: Survival Protocol's progress, icons and backgrounds.
An install also moves an SBO older than the rename (Mods/StellarCoop) out of the way: its player files are copied
into Mods/StellarBladeOnline where missing, then the folder is backed up and removed and its mods.txt line renamed.
--zip writes a release zip that the same commit always gives byte for byte, with a CHANGELOG.md from the commits made
after the last GPL-3.0 commit. The zip also carries SBO's paks of assets/sbo at the game's own paths. The paks under
assets/ are in Git LFS and listed in assets/manifest.json, with SP's menu icons and backgrounds and Stellar Closet's
icons (MOD_ASSETS: those ship in the mod folder with the install and the zip, not with --assets). Each one is checked
against its sha256 there. A Git LFS pointer in place of a file stops it. --assets copies the files of assets/ (SBO's
and Survival Protocol's) into the game folder; --uninstall backs up and removes SBO's ones, never SP's. --pak copies the hall lobby pak of a local
folder into SB/Content/Paks/~mods; --uninstall backs up and removes its three files there. Other mods' files in
~mods stay. --realm-pak copies the realm bodies' pak zSBO_Realm_P of a local folder (tools/realm/) into ~mods/SBORealm
the same way; --uninstall removes it too. Both are for tries on this PC: they run after --assets, so their files win.
--sp-assets copies the Survival Protocol assets (tools/sp/assets/pack.py's archive, or a folder with the game's paths)
into the game folder, each file checked against the stamp sbo-assets.lua. It leaves out SP's game tables pak
RoguelikeMode_P unless --sp-tables is given: SBO now adds SP's rows itself at the title (online/modes/sp/sp_rows.h).
--sp-pak copies SP's condition pak zSBO_SPConditions_P (its 39 condition assets only, no table) from a local folder
(tools/sp/conditions/build.py's build/sp-conditions) into SB/Content/Paks/~mods/SurvivalProtocolConditions, each file
checked against SP_PAK_SHA256. The same bytes are in assets/sp, so --assets installs them too. It backs up and removes the condition-only
RoguelikeMode_P an older --sp-pak installed (SP_OLD_PAK_SHA256). It only reports any other RoguelikeMode_P in ~mods.
--uninstall leaves the SP assets and that pak. The paks share their paths with Survival Protocol's own install. The
icons, the backgrounds and the stamp are in Mods/StellarBladeOnline/SurvivalProtocol beside the player's progress.
--ue4ss
also installs SBO's UE4SS package (tools/ue4ss.py) into SB/Binaries/Win64: the official UE4SS v4.0.0 with SBO's build
of UE4SS.dll (tools/ue4ss_build.py), SBO's settings and the files of the game's build. A UE4SS.dll that is not the
pinned build stops it before the tests. It backs up what it replaces or removes. --auth-local builds the owner's test
DLL, whose SBO sign-in goes to http://127.0.0.1:8787 (CMake option SBO_AUTH_LOCAL); --zip refuses it. --build-copy DIR
also writes the build's files into DIR in the zip's layout (the mod folder's files and the SBO paks this install
copies) for SBO-Server's sbo-admin builds add, so the sign-in's file check knows this build. Every package lists its
own files in FILE_LIST, which the sign-in's Lua hash follows."""
import argparse
import concurrent.futures
import hashlib
import json
import os
import posixpath
import re
import shutil
import subprocess
import sys
import threading
import time
import zipfile
from fnmatch import fnmatch
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # python3 -I leaves the script's folder out.
import ue4ss  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
GAME = Path('/mnt/Jeux/SteamLibrary/steamapps/common/StellarBlade')
TOOLCHAIN = os.environ.get('STELLAR_WINDOWS_TOOLCHAIN', str(Path.home() / '.local/share/xwin/clang-cl-msvc.cmake'))
MANIFEST = 'install-manifest.txt'
# The package's own files, one path a line, sorted: the SBO sign-in hashes the Scripts/*.lua paths it names
# (online/auth/integrity.h), so a .lua file an older build left or one written at run time stays out.
FILE_LIST = 'sbo-files.txt'
NAME = 'StellarBladeOnline'  # The mod's folder under UE4SS's Mods, its DLL's name and its line in mods.txt.
OLD_NAME = 'StellarCoop'  # The mod's folder and mods.txt name before the rename to SBO: moved away at install.
ASSETS = ROOT / 'assets'  # The shipped paks, in Git LFS: assets/<sbo or sp>/SB/... holds the game's own paths.
ASSETS_MANIFEST = ASSETS / 'manifest.json'  # {path under assets/: {sha256, size, version}} of every one of them.
# The mod folder's own files kept in Git LFS (Stellar Closet's icons): assets/sbo/<MOD_ASSETS>... ship in it, with the
# mod's install and its zip (package), never with --assets or the zip's game-folder paks.
MOD_ASSETS = f'SB/Binaries/Win64/ue4ss/Mods/{NAME}/'
LFS_POINTER = b'version https://git-lfs.github.com/spec/v1\n'  # How a pak not pulled from Git LFS starts.
RUNTIME = ('sbo-*.log', 'sbo-*.txt', '*.old.log')  # Written by the mod in game: never removed.
THUMBS = 'closet-thumbs'  # closet/thumbs.lua's pictures of creators' outfits, made in game: never shipped.
OBSOLETE = {'steam-probe.txt'}  # Left by an old probe, before the manifest existed.
BACKUPS = Path.home() / 'SBO-install-backups'  # Outside the game folder: UE4SS would load a copy under Mods.
CLOSE_GAME = 'Close Stellar Blade first: its mods must not change under it.'
# The last commit released under GPL-3.0 (NOTICE): the zip's changelog lists only the commits after it.
LAST_GPL = '051ab5090a2ea6832279345524e9cdaa816ee736'
ART = 'Assets/MotherSphere.png'  # timediffer24's art, not under the SBO License (NOTICE): installed, never zipped.
PAK = ('zSBO_Lobby.pak', 'zSBO_Lobby.ucas', 'zSBO_Lobby.utoc')  # The only files --pak and --uninstall touch in ~mods.
REALM_PAK = ('zSBO_Realm_P.pak', 'zSBO_Realm_P.ucas', 'zSBO_Realm_P.utoc')  # --realm-pak's, in ~mods/REALM_DIR.
REALM_DIR = 'SBORealm'
SP_FOLDER = 'SurvivalProtocol'  # SP's folder in the mod folder: the player's progress and SP's media. Never removed.
SP_STAMP = f'SB/Binaries/Win64/ue4ss/Mods/{NAME}/{SP_FOLDER}/sbo-assets.lua'  # tools/sp/assets/pack.py's asset list.
# SP's old game tables pak: 14 full SB tables, replaced by SBO's rows batches sp1 to sp7. Copied only with --sp-tables.
SP_TABLES = 'SB/Content/Paks/~mods/RoguelikeMode_P.'
SP_UNPACKED = ROOT / 'build/sp-assets'  # Where --sp-assets unpacks an archive: on disk, never in /tmp.
# SP's condition pak: the 39 condition assets of /Game/Art/Show/Condition/ that SP's effect rows load, in the folder
# and under the name SP's checks look for (online/modes/sp/wiring.lua). --sp-pak copies it into ~mods/SP_PAK_DIR from
# a folder outside git, only these bytes: tools/sp/conditions/build.py's pak from SP v0.1.8's assets that passed the
# game test of 2026-12-06. A rebuild gives other bytes (retoc orders the chunks differently). The same pak is in
# assets/sp through Git LFS.
SP_PAK = ('zSBO_SPConditions_P.pak', 'zSBO_SPConditions_P.ucas', 'zSBO_SPConditions_P.utoc')
SP_PAK_DIR = 'SurvivalProtocolConditions'
SP_PAK_SHA256 = {'zSBO_SPConditions_P.pak': '75e7144577253917f6da7312ef5e585b12fb728226a22b0938323751a6b555cd',
                 'zSBO_SPConditions_P.ucas': '7f4299628b31f7283afb98b6d9f1c59476c0da1b2d05bc1f55cc39bafa018323',
                 'zSBO_SPConditions_P.utoc': '4183f4f629013c81f4c2c633c4f8edc1b5a22229ac95860ee1001ca4cd64fd4b'}
# The condition-only RoguelikeMode_P an older --sp-pak put in ~mods. --sp-pak backs it up and removes it only when all
# three files have these bytes: its 347-byte .pak alone is not SBO's (every such stub .pak hashes the same).
SP_OLD_PAK_SHA256 = {'RoguelikeMode_P.pak': '75e7144577253917f6da7312ef5e585b12fb728226a22b0938323751a6b555cd',
                     'RoguelikeMode_P.ucas': 'de21c033dc303134de518de7dd21fb4e62c3d095d96f5c60ecc45f4db7e0b470',
                     'RoguelikeMode_P.utoc': '7cb5e00a4b227c0f2de9c26052babddeba1b1ffd43cf72a771721bb4f8768aa5'}
SP_OLD_KEPT = ("SP's old tables pak RoguelikeMode_P is in ~mods: set it aside ({}). SBO adds SP's rows itself. With "
               "it in ~mods Survival Protocol runs and raids refuse to start. SBO never moves or deletes it.")
SEVENZIP = shutil.which('7z') or shutil.which('7zz') or r'C:\Program Files\7-Zip\7z.exe'
SP_LEFT_OUT = ("Left out SP's game tables pak RoguelikeMode_P: SBO adds SP's rows itself at the title. Survival "
               "Protocol runs and raids need SP's condition pak zSBO_SPConditions_P in its place. "
               "tools/sp/assets/pack.py's archive holds it. --sp-pak installs it alone.")
UE4SS_OLD = ('ue4ss/Changelog.md',)  # The 1.3 package's UE4SS 3.0.1 changelog: --ue4ss moves it into the backup.
# How many tests run side by side: STELLAR_JOBS, else half the CPUs this process may use (a native test built with the
# sanitizers takes a GB of RAM). STELLAR_JOBS=1 runs them one at a time, in the old order.
JOBS = int(os.environ.get('STELLAR_JOBS') or 0) or max(1, len(getattr(os, 'sched_getaffinity', lambda _: range(
    os.cpu_count() or 1))(0)) // 2)
# Each Lua test's address space, in bytes. A test that asks for more stops with "not enough memory" and fails the run
# alone instead of filling the PC's RAM (issue #192: one grew to 25 GB). The heaviest Lua test peaked at 90 MB of RSS
# on 2026-12-18 (tests/lua/online/modes/nightop/run_test.lua); no weather or realm test above 27 MB
# (tests/lua/online/mmo/off_test.lua).
LUA_MEMORY = 1 << 30
# Native tests built and run a second time with these defines: each checks a compile-time option of the DLL both ways.
TWICE = {'online/auth/endpoint_test.cpp': ('-DSBO_AUTH_LOCAL',)}
CXX = 'clang++' if sys.platform == 'win32' else 'c++'  # The host compiler of the native tests.
# Tests that cannot pass on Windows as they are written (Linux headers, paths or commands, a deeper stack), or
# only sometimes: bodies/table needs its reader thread to get a turn between two writes. run_tests names them there and
# runs the others.
LINUX_ONLY = ('tests/lua/core/link_test.lua',
              *(f'tests/tools/{name}_test.py' for name in (
                  'cns_coop_saves', 'online_items', 'port_signatures', 'realm_tables', 'row_copies',
                  'sbo_lobby_rows', 'teamshop_rows', 'ue4ss_build', 'ue4ss')),
              *(f'tests/native/{name}_test.cpp' for name in (
                  'fight/enemies/engine', 'game/fight/sync', 'game/objects/sync', 'game/partner/engine', 'game/pilot',
                  'game/shortcut_load', 'game/twins', 'link/core', 'online/mmo/bodies/table',
                  'online/modes/nightop/guard_text', 'online/saves/shell')))
# Bytes only the DLL of the local sign-in test build holds: its load line and its host (online/auth/login.h).
LOCAL_MARKS = (b'LOCAL TEST BUILD', b'127.0.0.1')


def running_game():
    if sys.platform == 'win32':
        # Bytes: its "no tasks" line is in the language and code page of this Windows.
        return b'SB-Win64' in subprocess.run(['tasklist', '/NH', '/FI', 'IMAGENAME eq SB-Win64*'],
                                             capture_output=True, check=True).stdout
    for path in Path('/proc').glob('[0-9]*/comm'):
        try:
            if path.read_text().strip().startswith('SB-Win64'): return True
        except OSError: pass
    return False


def git(*args):
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout


def version():
    try:
        return git('describe', '--tags', '--always', '--dirty').strip() or 'dev'
    except (OSError, subprocess.CalledProcessError):
        return 'dev'


class Failed(Exception):
    """A test step that ended with another exit code than 0: its command, the code and what it wrote."""


def step(argv):
    """One test step run from the repository's root. Returns what it wrote, raises Failed with it."""
    done = subprocess.run([str(a) for a in argv], cwd=ROOT, capture_output=True)
    if done is None: return b''  # tests/tools/install_test.py's stand-in.
    if done.returncode: raise Failed(' '.join(str(a) for a in argv), done.returncode, done.stdout + done.stderr)
    return done.stdout + done.stderr


def side_by_side(tasks, jobs=None):
    """Runs the tasks JOBS at a time and writes each one's output in the tasks' own order, so the log reads as a
    run one at a time. The first failure writes its output and stops the run; tasks not started yet never start."""
    stopped = threading.Event()

    def unless_stopped(task):
        if stopped.is_set(): return b''
        try:
            return task()
        except BaseException:
            stopped.set()
            raise

    with concurrent.futures.ThreadPoolExecutor(max_workers=jobs or JOBS) as pool:
        futures = [pool.submit(unless_stopped, task) for task in tasks]
        for future in futures:
            try:
                out = future.result()
            except Failed as failed:
                command, code, out = failed.args
                print(out.decode(errors='replace'), end='', flush=True)
                sys.exit(f'Failed (exit code {code}): {command}')
            print(out.decode(errors='replace'), end='', flush=True)


def built_key(test, flags, compiler):
    """What a built native test depends on, as one hash: the compiler, its flags and the bytes of the test and of
    every file it includes (CXX -MM). None when that list cannot be had: the test is then built again."""
    listed = subprocess.run([CXX, *flags, '-MM', str(test)], cwd=ROOT, capture_output=True)
    if listed is None or listed.returncode: return None
    text = listed.stdout.decode().replace('\r', '').replace('\\\n', ' ').split(':', 1)[-1]
    files = [name.replace('\\ ', ' ') for name in re.split(r'(?<!\\)\s+', text.strip())]  # "\ ": a space in a path.
    key = hashlib.sha256(repr((compiler, flags)).encode())
    for name in sorted(files):
        key.update(name.encode() + b'\0' + (ROOT / name).read_bytes())
    return key.hexdigest()


def native_test(test, checks, compiler, defines=()):
    """One native test: built again only when built_key changed, then run. Its output. defines (TWICE) are added to
    its flags and their names to its file name."""
    exe = ROOT / 'build/host' / '_'.join([*test.relative_to(ROOT / 'tests/native').with_suffix('').parts,
                                          *(define.removeprefix('-D') for define in defines)])
    flags = ['-std=c++17', '-Wall', '-Wextra', '-Werror', *checks, *defines, '-I', str(ROOT / 'native/src')]
    # Windows links a program with a 1 MB stack; Linux gives 8 MB. Tests keep big objects (mmo::Session) on it.
    if sys.platform == 'win32': flags.append('-Wl,/STACK:8388608')
    key, kept, out = built_key(test, flags, compiler), exe.with_name(exe.name + '.key'), b''
    if not (key and exe.is_file() and kept.is_file() and kept.read_text() == key):
        out = step([CXX, *flags, test, '-o', exe])
        if key: kept.write_text(key)
    return out + step([exe])


def sanitizers():
    """ASan and UBSan flags when this compiler can build and run them here, else none."""
    flags = ['-g', '-fsanitize=address,undefined', '-fno-sanitize-recover=all']
    exe = ROOT / 'build/host/sanitizer-probe'
    exe.parent.mkdir(parents=True, exist_ok=True)
    built = subprocess.run([CXX, *flags, '-x', 'c++', '-', '-o', exe], input=b'int main() {}\n', capture_output=True)
    if built.returncode == 0 and subprocess.run([exe], capture_output=True).returncode == 0: return flags
    print('Sanitizers: off (this c++ cannot build or run them)', flush=True)
    return []


def package(ver, dll, local=False):
    """Every file the mod folder gets, as {relative path: content}: mod/StellarBladeOnline and the mod folder's files of
    assets/sbo (MOD_ASSETS, Git LFS). Nothing under THUMBS or SP_FOLDER (the test runs' SP files). Without local (--auth-local), the DLL of the local sign-in test build stops it: a CL, _CL_ or CXXFLAGS
    variable can define SBO_AUTH_LOCAL behind the CMake option."""
    mod = ROOT / 'mod/StellarBladeOnline'
    files = {p.relative_to(mod).as_posix(): p.read_bytes() for p in sorted(mod.rglob('*'))
             if p.is_file() and p.relative_to(mod).parts[0] not in (THUMBS, SP_FOLDER)}
    for rel in asset_files('sbo', True):  # Checked: a Git LFS pointer never ships as an icon.
        files[rel.removeprefix(MOD_ASSETS)] = (ASSETS / 'sbo' / rel).read_bytes()
    files['Scripts/version.lua'] = f"return '{ver}'\n".encode()
    files['StellarBladeOnline.dll'] = dll.read_bytes()
    files[FILE_LIST] = ''.join(f'{rel}\n' for rel in sorted(files)).encode()
    if not local and any(mark in files['StellarBladeOnline.dll'] for mark in LOCAL_MARKS):
        sys.exit(f'{dll} is the local sign-in test build. A CL, _CL_ or CXXFLAGS variable may have defined '
                 f'SBO_AUTH_LOCAL: unset it, remove {dll.parent}, then run this again.')
    return files


def stale(target, files):
    """Files of the previous install that this one no longer ships, plus known obsolete ones. Logs and SP_FOLDER
    always stay."""
    manifest = target / MANIFEST
    old = set(manifest.read_text(encoding='utf-8').splitlines()) if manifest.is_file() else set()
    for rel in sorted((old | OBSOLETE) - set(files)):
        if rel.split('/', 1)[0] == SP_FOLDER: continue
        path = target / rel
        if (path.is_file() and not any(fnmatch(path.name, keep) for keep in RUNTIME)
                and path.resolve().is_relative_to(target.resolve())):
            yield path


def replaced(target, files):
    """The existing files, relative to target, that an install of these files overwrites or removes."""
    gone = {path.relative_to(target).as_posix() for path in stale(target, files)}
    return sorted(gone | {rel for rel in [*files, MANIFEST] if (target / rel).is_file()})


def backup(target, rels, name=NAME):
    """Copies these files of target into a new BACKUPS/<UTC time>[-n]/<name> and returns that folder."""
    stamp, n = time.strftime('%Y%m%dT%H%M%SZ', time.gmtime()), 0
    # Outside the loop: a BACKUPS that is a file or a link to an unmounted disk fails here, never retried forever.
    BACKUPS.mkdir(parents=True, exist_ok=True)
    while True:
        dest = BACKUPS / (f'{stamp}-{n}' if n else stamp)
        try:
            dest.mkdir()
            break
        except FileExistsError:  # A second backup within one second: never mixed into the first.
            n += 1
    dest /= name
    for rel in rels:
        (dest / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(target / rel, dest / rel)
    print(f'Backed up {len(rels)} files into {dest}')
    return dest


def install_files(target, files):
    """Backs up what this install replaces or removes, removes stale files, then writes the files and the manifest."""
    if running_game(): sys.exit(CLOSE_GAME)
    if rels := replaced(target, files): backup(target, rels)
    for path in stale(target, files):
        print(f'Removing {path}')
        path.unlink()
    for rel, data in files.items():
        (target / rel).parent.mkdir(parents=True, exist_ok=True)
        (target / rel).write_bytes(data)
    # UTF-8 with LF ends on every system: Windows would write its code page and CRLF.
    (target / MANIFEST).write_text(''.join(f'{rel}\n' for rel in sorted(files)), encoding='utf-8', newline='\n')
    print(f'Installed {len(files)} files into {target}')


def old_files(old):
    """The player's files of the old folder, relative to it: every file its install manifest does not list (settings,
    lists, records, closet pictures and the like), logs and the manifest left out."""
    manifest = old / MANIFEST
    shipped = set(manifest.read_text(encoding='utf-8').splitlines()) if manifest.is_file() else set()
    return sorted(rel for rel in (p.relative_to(old).as_posix() for p in old.rglob('*') if p.is_file())
                  if rel not in shipped and rel != MANIFEST and not rel.endswith('.log'))


def renamed_line(text):
    """mods.txt's text with the old name's line renamed to NAME (its 0 or 1 kept), or dropped when NAME has a line;
    None when it has no such line. A UTF-8 BOM and CRLF ends stay."""
    lines = text.splitlines(keepends=True)
    has_new = any(re.match(rf'\s*{NAME}\s*:', line) for line in lines)
    out, found = [], False
    for line in lines:
        if match := re.match(rf'(\ufeff?\s*){OLD_NAME}(\s*:.*)$', line, re.S):
            found = True
            if not has_new: out.append(match[1] + NAME + match[2])
        else: out.append(line)
    return ''.join(out) if found else None


def move_old(target, dry_run):
    """The folder of an SBO older than the rename (OLD_NAME) beside target: its player files copied into target where
    missing, the whole folder backed up and removed, mods.txt's line for it renamed to NAME (mods.txt backed up first).
    Both folders must never load together. A link is left alone and reported: it may be a checkout."""
    old, listed = target.parent / OLD_NAME, target.parent / 'mods.txt'
    text = listed.read_bytes().decode('utf-8') if listed.is_file() else ''
    fixed = renamed_line(text)
    if old.is_symlink():
        print(f'{old} is a link, left alone: remove it by hand, UE4SS would load both')
    elif old.is_dir():
        rels = sorted(p.relative_to(old).as_posix() for p in old.rglob('*') if p.is_file())
        kept = [rel for rel in old_files(old) if not (target / rel).exists()]
        if dry_run:
            print(f'Dry run: would copy {len(kept)} player files of {old} into {target}, back up {len(rels)} files '
                  f'into {BACKUPS} and remove {old}')
        else:
            if running_game(): sys.exit(CLOSE_GAME)
            for rel in kept:
                (target / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(old / rel, target / rel)
            print(f'Copied {len(kept)} player files of {old} into {target}')
            backup(old, rels, OLD_NAME)
            shutil.rmtree(old)
            print(f'Removed {old}')
    if fixed is None: return
    if dry_run: return print(f'Dry run: would rename the {OLD_NAME} line of {listed} to {NAME}')
    if running_game(): sys.exit(CLOSE_GAME)
    backup(listed.parent, ['mods.txt'], 'Mods')
    listed.write_text(fixed, encoding='utf-8', newline='')
    print(f'Renamed the {OLD_NAME} line of {listed} to {NAME}')


def uninstall(target, dry_run):
    """Backs up the whole folder (logs and sbo-settings.txt included), then removes it. It keeps SP_FOLDER and says so:
    Survival Protocol's progress, icons and backgrounds. Saves, the slot marker and mods.txt are never touched: only a
    mods.txt line naming the mod is reported."""
    if not target.is_dir(): return print(f'Nothing to uninstall: no {NAME} folder at {target}')
    if target.is_symlink() or not (target / MANIFEST).is_file():  # A link may be a checkout: never rmtree it.
        sys.exit(f'{target} was not installed by this tool (no {MANIFEST}, or a link): left alone')
    sp = target / SP_FOLDER
    kept = f"Kept {sp}: Survival Protocol's progress, icons and backgrounds" if sp.exists() else None
    rels = sorted(rel for rel in (p.relative_to(target).as_posix() for p in target.rglob('*') if p.is_file())
                  if rel.split('/', 1)[0] != SP_FOLDER)
    if dry_run:
        print(f'Dry run: would back up {len(rels)} files into {BACKUPS} and remove {target}')
        if kept: print(f'Dry run: would keep {sp}')
        return
    if running_game(): sys.exit(CLOSE_GAME)
    backup(target, rels)
    if kept:
        for path in target.iterdir():
            if path.name == SP_FOLDER: continue
            if path.is_dir() and not path.is_symlink(): shutil.rmtree(path)
            else: path.unlink()
        print(f'Removed everything in {target} except {SP_FOLDER}')
        print(kept)
    else:
        shutil.rmtree(target)
        print(f'Removed {target}')
    listed = target.parent / 'mods.txt'
    if listed.is_file() and any(line.strip().startswith(NAME)
                                for line in listed.read_text(encoding='utf-8-sig', errors='replace').splitlines()):
        print(f'mods.txt still names {NAME}: remove that line by hand ({listed})')
    print('Saves, the coop copies and StellarCoopSlot.txt are never touched (INSTALL.md: Coop saves).')


def subjects():
    """The subjects of the commits after LAST_GPL, newest first: what the zip's changelog lists."""
    return git('log', '--no-merges', '--format=%s', f'{LAST_GPL}..HEAD').splitlines()


def pak_sources(folder, names=PAK):
    """The three pak files of folder (the hall lobby's, or names); a folder without one of them is refused."""
    if missing := [name for name in names if not (folder / name).is_file()]:
        sys.exit(f'No {", ".join(missing)} in {folder}')
    return [folder / name for name in names]


def sha256(path):
    with path.open('rb') as data: return hashlib.file_digest(data, 'sha256').hexdigest()


def sp_pak_sources(folder):
    """--sp-pak's three files of folder, each with the bytes of SP_PAK_SHA256; any other file is refused."""
    sources = pak_sources(folder, SP_PAK)
    for path in sources:
        if sha256(path) != SP_PAK_SHA256[path.name]:
            sys.exit(f'{path} is not the SP condition pak this SBO knows (its sha256 differs from SP_PAK_SHA256)')
    return sources


def drop_old_sp_pak(paks, dry_run):
    """Backs up and removes the condition-only RoguelikeMode_P of an older --sp-pak in paks (~mods), only when its three
    files have the bytes of SP_OLD_PAK_SHA256. Any other RoguelikeMode_P stays: it is reported."""
    found = [name for name in SP_OLD_PAK_SHA256 if (paks / name).is_file()]
    if not found: return
    if found == list(SP_OLD_PAK_SHA256) and all(sha256(paks / name) == pin for name, pin in SP_OLD_PAK_SHA256.items()):
        return uninstall_pak(paks, dry_run, found)
    print(SP_OLD_KEPT.format(paks))


def install_pak(sources, paks, dry_run):
    """Backs up the pak files these sources replace in paks (~mods), then copies each one and checks that the copy
    hashes like its source."""
    old = [path.name for path in sources if (paks / path.name).is_file()]
    if dry_run:
        if old: print(f'Dry run: would back up {len(old)} pak files first')
        return print(f'Dry run: would install {len(sources)} pak files into {paks}')
    if running_game(): sys.exit(CLOSE_GAME)
    if old: backup(paks, old, 'Paks')
    paks.mkdir(parents=True, exist_ok=True)
    for path in sources:
        shutil.copyfile(path, paks / path.name)
        if sha256(paks / path.name) != sha256(path):
            sys.exit(f'{paks / path.name} does not hash like {path}: install it again')
    print(f'Installed {len(sources)} pak files into {paks}')


def uninstall_pak(paks, dry_run, names=PAK):
    """Backs up, then removes the hall lobby pak files (or names) in paks (~mods). Silent when none is there."""
    if not (old := [name for name in names if (paks / name).is_file()]): return
    if dry_run: return print(f'Dry run: would back up {len(old)} pak files into {BACKUPS} and remove them from {paks}')
    if running_game(): sys.exit(CLOSE_GAME)
    backup(paks, old, 'Paks')
    for name in old:
        (paks / name).unlink()
        print(f'Removed {paks / name}')


def sp_source(path):
    """--sp-assets' folder: path itself, or path (tools/sp/assets/pack.py's archive) unpacked into SP_UNPACKED."""
    if path.is_dir(): return path
    if not path.is_file(): sys.exit(f'No SP assets folder or archive at {path}')
    if SP_UNPACKED.exists(): shutil.rmtree(SP_UNPACKED)
    done = subprocess.run([SEVENZIP, 'x', '-y', f'-o{SP_UNPACKED}', str(path)], capture_output=True, text=True)
    if done.returncode: sys.exit(f'7-Zip could not unpack {path}: {(done.stderr or done.stdout).strip()[-500:]}')
    return SP_UNPACKED


def sp_files(folder, tables=False):
    """{path under the game folder: sha256} of the SP assets in folder to install: every file its SP_STAMP lists, each
    checked against the stamp's size and sha256, then the stamp. RoguelikeMode_P only with tables. A file under SB/
    that the stamp does not list, a listed file missing or one that differs stops it."""
    if not (folder / SP_STAMP).is_file(): sys.exit(f'No {SP_STAMP} in {folder}: not an SP assets folder')
    line = re.compile(r"\['([^']+)'\] = \{size = (\d+), sha256 = '([0-9a-f]{64})'\}")
    listed = {m[1]: (int(m[2]), m[3]) for m in line.finditer((folder / SP_STAMP).read_text(encoding='utf-8'))}
    found = {p.relative_to(folder).as_posix() for p in (folder / 'SB').rglob('*') if p.is_file()} - {SP_STAMP}
    if extra := sorted(found - set(listed)):
        sys.exit(f'{folder / extra[0]} is not in {SP_STAMP}: pack the assets again')
    keep = [rel for rel in sorted(listed) if tables or not rel.startswith(SP_TABLES)]
    if tables and not any(rel.startswith(SP_TABLES) for rel in keep): sys.exit(f'No RoguelikeMode_P in {folder}')
    if missing := [rel for rel in keep if rel not in found]:  # Also keeps every path inside folder/SB.
        sys.exit(f'No {missing[0]} in {folder} ({len(missing)} listed files missing)')
    files = {}
    for rel in keep:
        files[rel] = sha256(folder / rel)
        if (folder / rel).stat().st_size != listed[rel][0] or files[rel] != listed[rel][1]:
            sys.exit(f'{folder / rel} differs from {SP_STAMP}: pack the assets again')
    files[SP_STAMP] = sha256(folder / SP_STAMP)
    return files


def asset_names(kind, mod=False):
    """The paths under the game folder of assets/manifest.json's files of one set (sbo or sp), in its order: those in
    SBO's in the mod folder (MOD_ASSETS) with mod, the others without."""
    manifest = json.loads(ASSETS_MANIFEST.read_text(encoding='utf-8'))
    return [rel for rel in (path.split('/', 1)[1] for path in manifest if path.split('/', 1)[0] == kind)
            if (kind == 'sbo' and rel.startswith(MOD_ASSETS)) == mod]  # SP's own files there ship with --assets.


# Kept in assets/sbo (--assets installs them), not in the release zip: the Matrix XIII test area, then Aria's, Adam's
# and Lily's voices, the title music and the title movie until the owner decides for the release.
ZIP_LEFT_OUT = ('zMXIII_P.', 'zSBO_AriaVoice_P.', 'zSBO_AdamVoice_P.', 'zSBO_LilyVoice_P.', 'zSBO_Arrival_P.',
                'zSBO_Title_P.',
                'SBO_Title.bk2')


def zip_assets():
    """asset_files('sbo') without the paks ZIP_LEFT_OUT names: what the release zip carries."""
    return {rel: sha for rel, sha in asset_files('sbo').items() if not Path(rel).name.startswith(ZIP_LEFT_OUT)}


def asset_files(kind, mod=False):
    """{path under the game folder: sha256} of the paks of assets/<kind> (the mod folder's files with mod), each checked
    against assets/manifest.json. A Git LFS pointer in place of a pak, a missing pak or one that differs from its line
    stops it."""
    manifest, files = json.loads(ASSETS_MANIFEST.read_text(encoding='utf-8')), {}
    for rel in asset_names(kind, mod):
        path, line = ASSETS / kind / rel, manifest[f'{kind}/{rel}']
        if not path.is_file(): sys.exit(f'No {path}: run git lfs pull')
        with path.open('rb') as data:
            if data.read(len(LFS_POINTER)) == LFS_POINTER:
                sys.exit(f'{path} is a Git LFS pointer, not the pak: run git lfs install then git lfs pull')
        files[rel] = sha256(path)
        if path.stat().st_size != line['size'] or files[rel] != line['sha256']:
            sys.exit(f'{path} differs from {ASSETS_MANIFEST.name}: run git lfs pull, or check out the file again')
    return files


def install_sp(folder, files, game, dry_run, what='SP asset', name='SP'):
    """Copies the SP assets (sp_files), or the paks of assets/ (asset_files, what='pak'), from folder into game. A file
    already there with the same sha256 is left as it is; the others it replaces are backed up first, into name. Each
    copy must hash like its source."""
    todo = [rel for rel, digest in files.items() if not ((game / rel).is_file() and sha256(game / rel) == digest)]
    old = [rel for rel in todo if (game / rel).is_file()]
    if dry_run:
        if old: print(f'Dry run: would back up {len(old)} {what} files first')
        return print(f'Dry run: would install {len(todo)} {what} files into {game} ({len(files) - len(todo)} '
                     'already there)')
    if running_game(): sys.exit(CLOSE_GAME)
    if old: backup(game, old, name)
    for rel in todo:
        (game / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(folder / rel, game / rel)
        if sha256(game / rel) != files[rel]:
            sys.exit(f'{game / rel} does not hash like {folder / rel}: install it again')
    print(f'Installed {len(todo)} {what} files into {game} ({len(files) - len(todo)} already there)')


def install_ue4ss(win64, files, dry_run):
    """Writes SBO's UE4SS package (tools/ue4ss.py) into win64, SB/Binaries/Win64. It backs up first every file it
    replaces or removes. It removes the signature scripts the package lacks (FText_Constructor.lua, another build's)
    and UE4SS_OLD. A mods.txt already there stays: it lists the player's mods."""
    if (win64 / 'ue4ss/Mods/mods.txt').is_file():
        files = {rel: data for rel, data in files.items() if rel != 'ue4ss/Mods/mods.txt'}
    scripts = {path.relative_to(win64).as_posix() for path in (win64 / 'ue4ss/UE4SS_Signatures').glob('*.lua')}
    gone = sorted((scripts - set(files)) | {rel for rel in UE4SS_OLD if (win64 / rel).is_file()})
    old = sorted({*gone, *(rel for rel in files if (win64 / rel).is_file())})
    if dry_run:
        if old: print(f'Dry run: would back up {len(old)} UE4SS files first')
        for rel in gone: print(f'Dry run: would remove {win64 / rel}')
        return print(f'Dry run: would install {len(files)} UE4SS files into {win64}')
    if running_game(): sys.exit(CLOSE_GAME)
    if old: backup(win64, old, 'Win64')
    for rel in gone:
        print(f'Removing {win64 / rel}')
        (win64 / rel).unlink()
    for rel, data in files.items():
        (win64 / rel).parent.mkdir(parents=True, exist_ok=True)
        (win64 / rel).write_bytes(data)
    print(f'Installed {len(files)} UE4SS files into {win64}')


def changelog(ver, when, subjects):
    """CHANGELOG.md from the commit subjects, newest first: features and fixes only. It goes into the zip, never
    into the repository."""
    sections = {'feat': [], 'fix': []}
    for subject in subjects:
        if match := re.match(r'^(feat|fix)(\(([a-z-]+)\))?(!)?: (.+)$', subject):
            kind, _, scope, breaking, text = match.groups()
            sections[kind].append(f"- {f'{scope}: ' if scope else ''}{text}{' (breaking)' if breaking else ''}")
    day = time.strftime('%Y-%m-%d', time.gmtime(when))
    lines = [f'# Stellar Blade Online {ver}', '',
             f'Built from the commit of {day}; generated from the commits after 0.9.0.']
    for title, kind in (('Features', 'feat'), ('Fixes', 'fix')):
        if sections[kind]: lines += ['', f'## {title}', *sections[kind]]
    return '\n'.join(lines) + '\n'


DOCS = ('INSTALL.md', 'LICENSE', 'NOTICE', 'EXCLUDED-PARTIES.md')  # Repository files every release zip ships.
ZIP_DIR = f'SB/Binaries/Win64/ue4ss/Mods/{NAME}'  # The zip holds the game's own path: it unzips into the game folder.


def write_build_copy(folder, files, paks):
    """The build's files in the zip's layout under folder, which must be new or empty: the mod folder's files under
    ZIP_DIR, each pak ({path under the game folder: file}) at its game path. sbo-admin builds add reads it."""
    if folder.exists() and (not folder.is_dir() or any(folder.iterdir())):
        sys.exit(f'{folder} is not an empty folder: --build-copy writes a new one')
    for rel, data in {**{f'{ZIP_DIR}/{rel}': data for rel, data in files.items()},
                      **{rel: path.read_bytes() for rel, path in paks.items()}}.items():
        (folder / rel).parent.mkdir(parents=True, exist_ok=True)
        (folder / rel).write_bytes(data)
    print(f'Wrote the build copy of {len(files)} files and {len(paks)} paks into {folder}')


def write_zip(path, files, changelog_text, when, paks=None):
    """The same files, text and commit time give the same bytes: every entry gets the commit's time and one mode, in
    sorted names (writestr with a bare name would stamp the current time). paks ({path under the game folder: file},
    assets/sbo's) go after the mod's entries at those paths. SHA256SUMS.txt lists the mod's files, then each pak by its
    path from the mod folder, so `sha256sum -c SHA256SUMS.txt` run there checks the paks too."""
    files = {**{rel: data for rel, data in files.items() if rel != ART},
             **{name: (ROOT / name).read_bytes() for name in DOCS}, 'CHANGELOG.md': changelog_text.encode()}
    files['SHA256SUMS.txt'] = (''.join(f'{hashlib.sha256(data).hexdigest()}  {rel}\n'
                                       for rel, data in sorted(files.items())) +
                               ''.join(f'{sha256(pak)}  {posixpath.relpath(rel, ZIP_DIR)}\n'
                                       for rel, pak in sorted((paks or {}).items()))).encode()
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, 'w') as archive:
        for rel, data in sorted(files.items()):
            entry = zipfile.ZipInfo(f'{ZIP_DIR}/{rel}', time.gmtime(when)[:6])
            entry.compress_type, entry.external_attr = zipfile.ZIP_DEFLATED, 0o100644 << 16
            archive.writestr(entry, data)
        for rel, pak in sorted((paks or {}).items()):
            entry = zipfile.ZipInfo(rel, time.gmtime(when)[:6])
            entry.compress_type, entry.external_attr = zipfile.ZIP_DEFLATED, 0o100644 << 16
            archive.writestr(entry, pak.read_bytes())


def run_tests():
    """Every test of the repository. On Windows, all but LINUX_ONLY."""
    def tests(pattern):
        found = sorted((ROOT / 'tests').glob(pattern))
        if sys.platform != 'win32': return found
        left = [path for path in found if path.relative_to(ROOT).as_posix() in LINUX_ONLY]
        for path in left: print(f'Not run on Windows: {path.relative_to(ROOT).as_posix()}', flush=True)
        return [path for path in found if path not in left]

    # The game embeds Lua 5.4. which: Windows takes the .4 for an extension and would not look for lua5.4.exe. prlimit
    # (util-linux) sets LUA_MEMORY before lua5.4 starts: subprocess's preexec_fn is not safe beside side_by_side's
    # threads. Windows has no prlimit: the tests run there with no cap.
    lua = shutil.which('lua5.4') or 'lua5.4'
    cap = ['prlimit', f'--as={LUA_MEMORY}'] if shutil.which('prlimit') else []
    side_by_side([lambda t=t: step([*cap, lua, t.relative_to(ROOT)]) for t in tests('lua/**/*_test.lua')])
    checks = sanitizers()
    side_by_side([lambda t=t: step([sys.executable, t]) for t in tests('tools/*_test.py')])
    told = subprocess.run([CXX, '--version'], capture_output=True)
    compiler = told.stdout.decode() if told is not None else ''
    # Platform-free native code, run on this machine.
    builds = [(t, ()) for t in tests('native/**/*_test.cpp')]
    builds += [(ROOT / 'tests/native' / t, defines) for t, defines in TWICE.items()]
    side_by_side([lambda t=t, d=d: native_test(t, checks, compiler, d) for t, d in builds])


def build_dll(ver, local=False):
    """The path of the DLL, configured and built with this version in it."""
    # Its own folder with the option always given: a release build never reuses a CMake cache that holds ON.
    build = ROOT / ('build/windows-auth-local' if local else 'build/windows')
    subprocess.run(['cmake', '-S', ROOT / 'native', '-B', build, '-G', 'Ninja', '-DCMAKE_BUILD_TYPE=Release',
                    f'-DCMAKE_TOOLCHAIN_FILE={TOOLCHAIN}', f'-DSBO_VERSION={ver}',
                    f'-DSBO_AUTH_LOCAL={"ON" if local else "OFF"}'],
                   check=True, stdout=subprocess.DEVNULL)
    subprocess.run(['cmake', '--build', build], check=True)
    return build / 'StellarBladeOnline.dll'


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--game', type=Path, default=GAME, help='Stellar Blade folder (default: %(default)s)')
    parser.add_argument('--dry-run', action='store_true',
                        help='Check and build only (with --uninstall: change nothing)')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--zip', nargs='?', const=True, metavar='PATH',
                      help='Check, build and write StellarBladeOnline-<version>.zip with INSTALL.md, CHANGELOG.md '
                           'and the paks of assets/sbo (default: into build/) instead of installing. Needs a clean '
                           'tree and the paks pulled from Git LFS, no game folder.')
    mode.add_argument('--uninstall', action='store_true',
                      help=f'Back up the {NAME} folder into ~/SBO-install-backups, then remove it, and '
                           "the same for SBO's pak files in ~mods (assets/sbo's, the hall lobby's and the realm's). "
                           'No checks or build; saves and the SP paks are never touched.')
    mode.add_argument('--pak', type=Path, metavar='DIR',
                      help=f'After the install, also copy {", ".join(PAK)} from DIR into SB/Content/Paks/~mods, '
                           'backing up the ones they replace')
    parser.add_argument('--assets', action='store_true',
                        help="After the install, also copy the paks of assets/ (SBO's and Survival Protocol's, with SP's menu icons and backgrounds, "
                             'pulled from Git LFS) into the game folder, each checked against assets/manifest.json. '
                             "The files they replace are backed up. SP's RoguelikeMode_P is not among them. Not with "
                             '--zip or --uninstall')
    parser.add_argument('--realm-pak', type=Path, metavar='DIR',
                        help=f'After the install, also copy {", ".join(REALM_PAK)} from DIR into '
                             f'SB/Content/Paks/~mods/{REALM_DIR}, backing up the ones they replace. Not with --zip '
                             '(the zip takes assets/sbo\'s) or --uninstall')
    parser.add_argument('--sp-assets', type=Path, metavar='PATH',
                        help='After the install, also copy the Survival Protocol assets from PATH: the archive '
                             'tools/sp/assets/pack.py writes, or a folder with the game\'s paths (SB/...). Each file '
                             'is checked against its sbo-assets.lua; the files they replace are backed up. Not with '
                             '--zip or --uninstall')
    parser.add_argument('--sp-tables', action='store_true',
                        help="With --sp-assets, also copy SP's old game tables pak RoguelikeMode_P from PATH (14 full SB "
                             "tables). Left out by default: SBO adds SP's rows itself. It refuses rows already there")
    parser.add_argument('--sp-pak', type=Path, metavar='DIR',
                        help=f'After the install, also copy SP\'s condition pak ({", ".join(SP_PAK)}: its 39 '
                             f'condition assets, no table) from DIR into SB/Content/Paks/~mods/{SP_PAK_DIR}, each '
                             'file checked against SP_PAK_SHA256, backing up the ones they replace. It backs up and '
                             'removes the condition-only RoguelikeMode_P an older --sp-pak installed. Not with --zip, '
                             '--uninstall or --sp-tables')
    parser.add_argument('--auth-local', action='store_true',
                        help="The owner's test build: the DLL's SBO sign-in goes to http://127.0.0.1:8787, her own "
                             'sbo-api, never to the SBO server. Built in build/windows-auth-local. Never with --zip')
    parser.add_argument('--build-copy', type=Path, metavar='DIR',
                        help='Also write this build into DIR (new or empty, outside the game folder) in the zip\'s '
                             'layout: the mod folder\'s files and the SBO paks this install copies (--assets, --pak, '
                             '--realm-pak). Give DIR to SBO-Server\'s sbo-admin builds add, so the Online sign-in '
                             'knows this build. Written with --dry-run too. Not with --zip or --uninstall')
    parser.add_argument('--ue4ss', action='store_true',
                        help="Also install UE4SS v4.0.0 with SBO's build of UE4SS.dll, SBO's settings and the files "
                             "of the game's build (tools/ue4ss.py) into SB/Binaries/Win64, backing up the files it "
                             'replaces. The UE4SS Mods folder may be missing then. Not with --zip or --uninstall')
    args = parser.parse_args(argv)
    if args.ue4ss and (args.zip or args.uninstall):
        parser.error('argument --ue4ss: not allowed with --zip or --uninstall')
    if args.realm_pak and (args.zip or args.uninstall):
        parser.error("argument --realm-pak: not allowed with --zip or --uninstall: the zip takes assets/sbo's paks")
    if args.assets and (args.zip or args.uninstall):
        parser.error('argument --assets: not allowed with --zip or --uninstall')
    if args.sp_assets and (args.zip or args.uninstall):
        parser.error('argument --sp-assets: not allowed with --zip or --uninstall')
    if args.sp_tables and not args.sp_assets:
        parser.error('argument --sp-tables: needs --sp-assets')
    if args.sp_pak and (args.zip or args.uninstall or args.sp_tables):
        parser.error('argument --sp-pak: not allowed with --zip, --uninstall or --sp-tables')
    if args.build_copy and (args.zip or args.uninstall):
        parser.error('argument --build-copy: not allowed with --zip or --uninstall')
    if args.build_copy and args.build_copy.resolve().is_relative_to(args.game.resolve()):
        parser.error('argument --build-copy: DIR is inside the game folder')
    if args.auth_local and args.zip:
        parser.error('argument --auth-local: not allowed with --zip: a release never carries the local sign-in')
    # Only a committed tree: the zip, its version and its changelog all name one commit.
    if args.zip and git('status', '--porcelain'):
        sys.exit('A release zip needs a clean tree: commit first (git status is not empty).')
    win64 = args.game / 'SB/Binaries/Win64'
    mods = win64 / 'ue4ss/Mods'
    if not args.zip and not args.ue4ss and not mods.is_dir(): sys.exit(f'No UE4SS Mods folder at {mods}')
    paks = args.game / 'SB/Content/Paks/~mods'
    if args.uninstall:
        shipped = {paks: dict.fromkeys(PAK), paks / REALM_DIR: dict.fromkeys(REALM_PAK)}
        for rel in asset_names('sbo'): shipped.setdefault(args.game / Path(rel).parent, {})[Path(rel).name] = None
        for folder, names in shipped.items(): uninstall_pak(folder, args.dry_run, list(names))
        return uninstall(mods / NAME, args.dry_run)
    if args.pak:  # Before the tests and the build: a wrong folder fails in a second, not after six minutes.
        if not paks.parent.is_dir(): sys.exit(f'No Paks folder at {paks.parent}')
        sources = pak_sources(args.pak)
    if args.realm_pak:
        if not paks.parent.is_dir(): sys.exit(f'No Paks folder at {paks.parent}')
        realm_sources = pak_sources(args.realm_pak, REALM_PAK)
    if args.zip:  # Also before: a pak left as a Git LFS pointer stops it in a second.
        zip_paks = {rel: ASSETS / 'sbo' / rel for rel in zip_assets()}
    if args.assets:
        if not paks.parent.is_dir(): sys.exit(f'No Paks folder at {paks.parent}')
        shipped = {kind: asset_files(kind) for kind in ('sbo', 'sp')}
    if args.sp_assets:  # Also before: a wrong folder or a damaged archive fails before the six minutes.
        if not paks.parent.is_dir(): sys.exit(f'No Paks folder at {paks.parent}')
        sp_folder = sp_source(args.sp_assets)
        sp = sp_files(sp_folder, args.sp_tables)
        if not args.sp_tables: print(SP_LEFT_OUT, flush=True)
    if args.sp_pak:  # Also before: a wrong folder or other bytes stop it before the six minutes.
        if not paks.parent.is_dir(): sys.exit(f'No Paks folder at {paks.parent}')
        sp_pak = sp_pak_sources(args.sp_pak)
    if args.ue4ss:  # Also before: an unknown build or a refused zip stops it in a second.
        ue4ss_files = ue4ss.package(win64 / 'SB-Win64-Shipping.exe')
    run_tests()
    ver = version()
    print(f'Version: {ver}', flush=True)
    if args.auth_local: print('Local test build: the SBO sign-in goes to http://127.0.0.1:8787', flush=True)
    files = package(ver, build_dll(ver, args.auth_local), args.auth_local)
    if args.zip:
        path = ROOT / f'build/StellarBladeOnline-{ver}.zip' if args.zip is True else Path(args.zip)
        when = int(git('log', '-1', '--format=%ct'))
        write_zip(path, files, changelog(ver, when, subjects()), when, zip_paks)
        return print(f'Wrote {path}')
    if args.build_copy:
        copied = {rel: ASSETS / 'sbo' / rel for rel in shipped['sbo']} if args.assets else {}
        copied.update({f'SB/Content/Paks/~mods/{path.name}': path for path in (sources if args.pak else [])})
        copied.update({f'SB/Content/Paks/~mods/{REALM_DIR}/{path.name}': path
                       for path in (realm_sources if args.realm_pak else [])})
        write_build_copy(args.build_copy, files, copied)
    target = mods / NAME
    if args.dry_run:
        if rels := replaced(target, files): print(f'Dry run: would back up {len(rels)} files first')
        for path in stale(target, files): print(f'Dry run: would remove {path}')
        print(f'Dry run: would install {len(files)} files into {target}')
    else:
        install_files(target, files)
    move_old(target, args.dry_run)
    if args.ue4ss: install_ue4ss(win64, ue4ss_files, args.dry_run)
    if args.assets:
        for kind, found in shipped.items(): install_sp(ASSETS / kind, found, args.game, args.dry_run, 'pak', 'Paks')
    if args.pak: install_pak(sources, paks, args.dry_run)
    if args.realm_pak: install_pak(realm_sources, paks / REALM_DIR, args.dry_run)
    if args.sp_assets: install_sp(sp_folder, sp, args.game, args.dry_run)
    if args.sp_pak:  # After --sp-assets: the condition pak wins.
        install_pak(sp_pak, paks / SP_PAK_DIR, args.dry_run)
        drop_old_sp_pak(paks, args.dry_run)


if __name__ == '__main__':
    main()
