#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/install.py backup, install, uninstall and the release zip on a fake game folder in a temporary directory.
Run: python3 tests/tools/install_test.py"""
import contextlib
import faulthandler
import hashlib
import io
import json
import posixpath
import re
import shutil
import subprocess
import sys
import tempfile
import time
import types
import zipfile
from fnmatch import fnmatch
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools'))
import install  # noqa: E402

install.running_game = lambda: False  # The real check would fail this test while Stellar Blade runs.
install.LINUX_ONLY = ()  # No test runs from here: on Windows their names would be in main's output.
SAVES_LINE = 'Saves, the coop copies and StellarCoopSlot.txt are never touched (INSTALL.md: Coop saves).\n'
CLOSE = 'Close Stellar Blade first: its mods must not change under it.'


def run(fn, *args):
    """(exit code or sys.exit message, stdout + stderr) of fn(*args)."""
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        try:
            code = fn(*args)
        except SystemExit as stop:
            code = stop.code
    return code, out.getvalue()


def uninstall(*extra):
    # Never main() without --uninstall: the install path runs every test, this one included.
    return run(install.main, ['--uninstall', *extra, '--game', str(install.GAME)])


def link(path, folder, checks):
    """Makes path a symbolic link to folder: True. Where this user may not make one (Windows without Developer Mode:
    WinError 1314), prints the checks that go untested and returns False. Any other error fails the test."""
    try:
        path.symlink_to(folder, target_is_directory=True)
        return True
    except OSError as error:
        if getattr(error, 'winerror', None) != 1314: raise
        print(f'install_test: {checks} not tested: this user may not make symbolic links ({error})')
        return False


with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    assert not tmp.resolve().is_relative_to('/mnt')  # Never the real game folder.
    install.GAME, install.BACKUPS = tmp / 'game', tmp / 'backups'
    mods = install.GAME / 'SB/Binaries/Win64/ue4ss/Mods'
    target = mods / 'StellarBladeOnline'
    mods.mkdir(parents=True)

    def tree():
        """Every path under the temporary root: a file's bytes, else whether it is a link."""
        return {p.relative_to(tmp).as_posix(): p.read_bytes() if p.is_file() else p.is_symlink()
                for p in sorted(tmp.rglob('*'))}

    def backups():
        return sorted(install.BACKUPS.iterdir()) if install.BACKUPS.exists() else []

    def files_of(root):
        return {p.relative_to(root).as_posix(): p.read_bytes() for p in root.rglob('*') if p.is_file()}

    # 1. A fresh install writes the files and a manifest equal to them, and backs up nothing.
    dropped = 'Scripts/old\u00e9.lua'  # Part 2 drops it. Out of the f-string: Python 3.11 refuses a backslash there.
    v1 = {'enabled.txt': b'', 'Scripts/main.lua': b'main', dropped: b'old', 'StellarBladeOnline.dll': b'dll 1'}
    code, out = run(install.install_files, target, v1)
    assert code is None and out == f'Installed 4 files into {target}\n', out
    manifest = (target / install.MANIFEST).read_bytes()
    assert manifest.decode().splitlines() == sorted(v1)
    assert files_of(target) == {**v1, install.MANIFEST: manifest} and not backups()

    # 2. A reinstall that drops a file removes it, keeps what the mod wrote in game, and backs up first exactly the
    # files it replaces or removes, the manifest included. The dropped file's name is not ASCII: the manifest is UTF-8
    # on every system.
    (target / 'sbo-host.log').write_bytes(b'log')
    (target / 'sbo-settings.txt').write_bytes(b'send_rate=20\n')
    v2 = {'enabled.txt': b'', 'Scripts/main.lua': b'main 2', 'StellarBladeOnline.dll': b'dll 2'}
    code, out = run(install.install_files, target, v2)
    first, = backups()
    dest = first / 'StellarBladeOnline'
    assert code is None and re.fullmatch(r'\d{8}T\d{6}Z', first.name), out
    assert out == (f'Backed up 5 files into {dest}\nRemoving {target / dropped}\n'
                   f'Installed 3 files into {target}\n'), out
    assert files_of(dest) == {**v1, install.MANIFEST: manifest}  # Not the log or the settings.
    assert files_of(target) == {**v2, install.MANIFEST: b''.join(f'{r}\n'.encode() for r in sorted(v2)),
                                'sbo-host.log': b'log', 'sbo-settings.txt': b'send_rate=20\n'}

    # 3. Two backups within one second get two folders: a later one never overwrites an earlier one.
    clock = install.time
    install.time = types.SimpleNamespace(strftime=time.strftime, gmtime=lambda: time.gmtime(0))
    try:
        a, b = (run(install.backup, target, ['StellarBladeOnline.dll'])[0] for _ in range(2))
    finally: install.time = clock
    assert (a.parent.name, b.parent.name) == ('19700101T000000Z', '19700101T000000Z-1'), (a, b)
    assert (a / 'StellarBladeOnline.dll').read_bytes() == (b / 'StellarBladeOnline.dll').read_bytes() == b'dll 2'
    for made in (a, b): shutil.rmtree(made.parent)

    # 3b. A backup folder that is a link to an unmounted disk fails at once, before install or uninstall changes
    # anything. It once looped forever, so a timer (exit 1 after a traceback) turns a hang into a failure. Windows has
    # no signal.alarm.
    backups_root, install.BACKUPS = install.BACKUPS, tmp / 'backups-link'
    if link(install.BACKUPS, tmp / 'unmounted', '3b (a backup folder linked to an unmounted disk)'):
        before = tree()
        faulthandler.dump_traceback_later(10, exit=True)
        for call in (lambda: install.install_files(target, v1), lambda: install.uninstall(target, False)):
            try:
                call()
                raise AssertionError('no error')
            except FileExistsError as error:
                assert error.filename == str(install.BACKUPS), error
        faulthandler.cancel_dump_traceback_later()
        assert tree() == before
        install.BACKUPS.unlink()
    install.BACKUPS = backups_root

    # 4. Refusals while the game runs change nothing, for install and uninstall.
    install.running_game = lambda: True
    before = tree()
    assert run(install.install_files, target, v1) == (CLOSE, '')
    assert uninstall() == (CLOSE, '') and tree() == before
    install.running_game = lambda: False

    # 5. An uninstall dry run changes nothing and says what it would do.
    assert uninstall('--dry-run') == (None, f'Dry run: would back up 6 files into {install.BACKUPS} and remove '
                                            f'{target}\n') and tree() == before

    # 6. An uninstall backs up the whole folder, removes it, leaves mods.txt alone (another mod's line is no reason to
    # name it) and always names the saves.
    (mods / 'mods.txt').write_bytes(b'BPModLoaderMod : 1\n')
    code, out = uninstall()
    dest, = set(p / 'StellarBladeOnline' for p in backups()) - {first / 'StellarBladeOnline'}
    assert code is None and out == f'Backed up 6 files into {dest}\nRemoved {target}\n{SAVES_LINE}', out
    assert not target.exists() and (mods / 'mods.txt').read_bytes() == b'BPModLoaderMod : 1\n'
    assert files_of(dest)['sbo-host.log'] == b'log' and files_of(dest)['sbo-settings.txt'] == b'send_rate=20\n'
    assert len(files_of(dest)) == 6

    # 7. Nothing left to uninstall: said, and nothing changes.
    before = tree()
    assert uninstall() == (None, f'Nothing to uninstall: no StellarBladeOnline folder at {target}\n')
    assert tree() == before

    # 8. An install after an uninstall works, and has nothing to back up.
    count = len(backups())
    assert run(install.install_files, target, v2) == (None, f'Installed 3 files into {target}\n')
    assert files_of(target) == {**v2, install.MANIFEST: b''.join(f'{r}\n'.encode() for r in sorted(v2))}
    assert len(backups()) == count

    # 9. A StellarBladeOnline line in mods.txt is reported, never edited.
    (mods / 'mods.txt').write_bytes(b'BPModLoaderMod : 1\nStellarBladeOnline : 1\n')
    code, out = uninstall()
    assert code is None and out.endswith(f'Removed {target}\nmods.txt still names StellarBladeOnline: remove that line '
                                         f'by hand ({mods / "mods.txt"})\n{SAVES_LINE}'), out
    assert (mods / 'mods.txt').read_bytes() == b'BPModLoaderMod : 1\nStellarBladeOnline : 1\n'

    # 10. A folder this tool did not install (no manifest, or a link to one) is left alone, even by the dry run.
    left_alone = f'{target} was not installed by this tool (no install-manifest.txt, or a link): left alone'
    target.mkdir()
    (target / 'main.lua').write_bytes(b'by hand')
    before = tree()
    assert uninstall() == (left_alone, '') and uninstall('--dry-run') == (left_alone, '') and tree() == before
    target.rename(tmp / 'checkout')
    (tmp / 'checkout' / install.MANIFEST).write_bytes(b'main.lua\n')
    if linked := link(target, tmp / 'checkout', '10 (a mod folder linked to a checkout)'):
        before = tree()
        assert uninstall() == (left_alone, '') and tree() == before

    # 11. The package content check: the shipped files plus the six docs, nothing the mod writes in game, no save
    # and no game file. A stray file in mod/StellarBladeOnline fails here, so it fails the dry run.
    dll = tmp / 'StellarBladeOnline.dll'
    dll.write_bytes(b'dll')
    files = install.package('v', dll)
    # A DLL whose bytes hold the local sign-in test build's load line or host stops a package made without local: a CL,
    # _CL_ or CXXFLAGS variable can define SBO_AUTH_LOCAL behind the CMake option. With local (--auth-local) it goes in.
    local_dll = tmp / 'local/StellarBladeOnline.dll'
    local_dll.parent.mkdir()
    for mark in (b'LOCAL TEST BUILD', b'127.0.0.1'):
        local_dll.write_bytes(b'dll ' + mark + b' dll')
        assert run(install.package, 'v', local_dll) == (
            f'{local_dll} is the local sign-in test build. A CL, _CL_ or CXXFLAGS variable may have defined '
            f'SBO_AUTH_LOCAL: unset it, remove {local_dll.parent}, then run this again.', '')
        assert install.package('v', local_dll, True)['StellarBladeOnline.dll'] == b'dll ' + mark + b' dll'
    docs = {'INSTALL.md', 'LICENSE', 'NOTICE', 'EXCLUDED-PARTIES.md', 'CHANGELOG.md', 'SHA256SUMS.txt'}
    shipped = {'enabled.txt', 'StellarBladeOnline.dll', install.FILE_LIST, *docs,
               'Assets/MotherSphere.png', 'Scripts/online/modes/race/match/tracks/xion_eight.txt',
               # Stellar Closet's compatibility sidecars for packs it did not make (closet/packs.lua's env.compat).
               *(f'Scripts/closet/compat/{p.name}'
                 for p in (install.ROOT / 'mod/StellarBladeOnline/Scripts/closet/compat').glob('*.closet.json')),
               # The drawings of the class screen and the class tree (fight/classes/ui/art.lua's pictures; its test
               # compares them with these files).
               *(f'Scripts/fight/classes/{folder}/{p.name}'
                 for folder in ('emblems', 'heroes', 'icons', 'kinds', 'tiers', 'variants')
                 for p in (install.ROOT / 'assets/sbo' / install.MOD_ASSETS / 'Scripts/fight/classes' / folder)
                 .glob('*.png')),
               # SBO's curated catalogue (tools/closet/catalogue.py's files, closet/packs.lua's env.curated).
               *(f'Scripts/closet/curated/{n}'
                 for n in ('list.txt', 'SBO_Curated.dekcns.json', 'SBO_Curated.closet.json')),
               # The emblems of Adam's missions screen (story/adam/ui/missions/art.lua's EMBLEMS).
               *(f'Scripts/story/adam/ui/missions/emblems/{name}.png'
                 for name in ('dawn', 'dusk', 'eclipse', 'abyss', 'void', 'extinction', 'squad')),
               # The arrival movie's title (tools/arrival_title.ps1's pictures).
               *(f'Scripts/online/arrival/ui/title/{name}.png'
                 for name in ('S', 'T', 'E', 'L', 'A', 'R', 'B', 'L2', 'A2', 'D', 'E2', 'upper', 'lower')),
               # The classes' emblems of Adam's results page (its copy of fight/classes/emblems).
               *(f'Scripts/story/adam/ui/results/emblems/{name}.png'
                 for name in ('descender', 'exoguard', 'lancer', 'mechanist', 'overseer', 'splicer', 'tachyon',
                              'vitalist')),
               # Stellar Closet's glyphs (tools/closet_icons/render.py's PNGs).
               *(f'Scripts/closet/ui/icons/{name}.png'
                 for name in ('band', 'belt', 'body', 'bottoms', 'bra', 'bracelet', 'camera_free', 'camera_region',
                              'cape', 'collar', 'curl', 'custom', 'earring', 'ears', 'eyes', 'face', 'full_outfit',
                              'glasses', 'gloves', 'glow', 'hair', 'hair_accessory', 'harness', 'headwear', 'jacket',
                              'jewel', 'legwear', 'light_cool', 'light_game', 'light_rim', 'light_studio', 'light_warm',
                              'makeup', 'mask', 'mix', 'nails', 'necklace', 'none', 'original', 'piercing', 'ponytail',
                              'ponytail_long', 'ponytail_none', 'ponytail_short', 'ring',
                              'shine', 'shoes', 'skin_suit', 'skin_tone', 'sleeves', 'tan_lines', 'tattoo', 'top',
                              'underwear', 'weapon', 'head', 'torso', 'arms', 'hips', 'legs', 'presets', 'base',
                              'intimate')),
               'Scripts/ui/kit/icons/chat.png',
               *(f'Scripts/{name}.lua' for name in ('ui/kit/commands', 'ui/kit/guide', 'ui/text/guide')),
               *(f'Scripts/{name}.lua'
                 for name in ('vehicles/bike/fetch', 'vehicles/bike/model', 'vehicles/bike/others',
                              'vehicles/bike/paint', 'vehicles/bike/park', 'vehicles/bike/ride',
                              'vehicles/bike/rig', 'vehicles/bike/sound', 'vehicles/bike/stand',
                              'online/session/commands', 'online/lobby/commands', 'online/group/commands',
                              'online/saves/commands',
                              'online/partner/commands', 'online/photo/commands', 'online/modes/nightop/commands',
                              'online/modes/race/commands',
                              'fight/enemies/commands', 'fight/enemies/spectate', 'story/quests/commands',
                              'fight/bosses/commands',
                              'eve/commands',
                              'story/scenes/commands', 'cutmenus/commands', 'world/maps/matrix13/commands',
                              'story/together/commands',
                              'world/objects/commands', 'vehicles/bike/commands', 'world/daynight/commands',
                              'world/weather/commands',
                              'world/teamshop/commands', 'world/teamshop/shop',
                              'fight/gunmode/commands',
                              *(f'fight/gunmode/{name}' for name in ('aim', 'aimrot', 'ammo', 'clip', 'config', 'data',
                                                                     'facts', 'g0', 'g1', 'g1_gates', 'ik', 'input',
                                                                     'laser', 'mode', 'morph', 'nikke',
                                                                     'overlay', 'probe', 'release_check', 'rifle',
                                                                     'rows', 'stance', 'standin', 'ui/dpad')),
                              'core/keybind', 'core/link',
                              'core/mask', 'core/pak_gate', 'core/settings_file',
                              'core/unreal', 'core/ue4ss_settings', 'eve/chainspin', 'cutmenus/devmenu',
                              'cutmenus/ui/devmenu',
                              'fight/gunmode/ui/wheel', 'vehicles/bike/ui/wheel', 'world/maps/sboxion/ui/wheel',
                              'eve/emote', 'eve/ui/wheel', 'eve/ui/tools', 'core/enemy', 'eve/flight',
                              'eve/glide', 'fight/bosses/gardener', 'fight/bosses/leviathan', 'fight/bosses/ui/viewer',
                              'story/scenes/lines', 'fight/bosses/lion', 'fight/bosses/lion_rows', 'cutmenus/mailbox',
                              'eve/chainspin_rows', 'world/maps/matrix13/level/boss_rows',
                              'story/scenes/scene', 'fight/bosses/tendril', 'eve/wear', 'main',
                              'world/maps/matrix13/culture', 'world/maps/matrix13/words',
                              *(f'world/maps/matrix13/text/{c}'
                                for c in ('ko', 'en-GB', 'de', 'it', 'es', 'es-MX', 'pt', 'pt-BR', 'nl', 'da', 'no',
                                          'sv', 'fi', 'pl', 'ru', 'tr', 'ar', 'th', 'ja', 'zh-Hans', 'zh-Hant')),
                              'world/maps/matrix13/quest/on_time',
                              'world/maps/matrix13/quest/text', 'world/maps/matrix13/quest/zone_talks',
                              *(f'world/maps/matrix13/talks/{talk}' for talk in ('prologue', 'arrival', 'finale',
                                                                                 'zone1', 'zone2', 'zone3', 'zone4')),
                              'world/maps/matrix13/level/boss', 'world/maps/matrix13/level/breakables',
                              'world/maps/matrix13/level/drone', 'world/maps/matrix13/level/fans',
                              'world/maps/matrix13/level/mila', 'world/maps/matrix13/level/move',
                              'world/maps/matrix13/level/rows',
                              'world/maps/matrix13/level/travel',
                              'online/modes/nightop/board', 'online/modes/nightop/challenges',
                              'online/modes/nightop/guard_text',
                              'online/modes/nightop/probe',
                              'online/modes/nightop/recruiter', 'online/modes/nightop/recruiter_text',
                              'online/modes/nightop/roxanne', 'online/modes/nightop/roxanne_text',
                              'online/modes/nightop/run', 'online/modes/nightop/shop',
                              'online/modes/nightop/waves',
                              'online/partner/assets', 'online/partner/capture', 'online/partner/ghosts',
                              'online/partner/hud', 'online/partner/puppet', 'online/partner/sentinel',
                              'vehicles/bike/drive', 'vehicles/bike/drive_model', 'fight/bosses/enemy',
                              'online/partner/bike_part',
                              'online/partner/doro_pick',
                              'online/partner/bench',
                              'online/modes/race/doro',
                              'online/modes/race/drive',
                              'online/modes/race/drive_model', 'online/modes/race/model', 'online/modes/race/run',
                              'online/modes/race/match/model', 'online/modes/race/match/round',
                              'online/modes/race/match/tracks', 'online/modes/race/match/game',
                              'online/modes/race/ui/hud',
                              'online/session/booth', 'online/session/chat', 'online/session/chat/quick', 'online/session/chat/keys',
                              'online/session/ui/chat_pad',
                              'online/group/group', 'online/lobby/halls_rows', 'world/teamshop/rows',
                              'online/session/join', 'online/session/shield', 'online/session/nopause',
                              'online/session/phone',
                              'online/saves/saves', 'online/lobby/sbo', 'online/auth/auth',
                              'online/mmo/commands', 'online/mmo/hash', 'online/mmo/mmo', 'online/mmo/rule',
                              'online/mmo/took',
                              'online/mmo/bodies/clips', 'online/mmo/bodies/shows', 'online/mmo/bodies/paths',
                              'online/mmo/bodies/bodies', 'online/mmo/bodies/build', 'online/mmo/bodies/outfit',
                              'online/mmo/bodies/load', 'online/mmo/bodies/ponytail', 'online/mmo/bodies/display',
                              'online/mmo/bodies/looks', 'online/mmo/bodies/frame',
                              'online/mmo/acts/items',
                              'online/lobby/arrival', 'online/lobby/sbo_maps', 'online/group/travel',
                              'world/daynight/daynight', 'world/daynight/floodlight', 'world/daynight/lamps', 'world/daynight/rule',
                              'world/weather/weather', 'world/weather/rule', 'world/weather/rain/rain', 'world/weather/air/engine_fog',
                              'world/weather/storm/storm', 'world/weather/rain/wet', 'world/weather/air/wind',
                              'world/weather/air/clouds', 'world/weather/air/sand', 'world/weather/air/toxic_look', 'world/weather/toxic/toxic', 'world/weather/ui/notice',
                              'world/weather/ui/forecast',
                              'world/weather/aurora/aurora',
                              'story/together/snapshot',
                              'world/maps/matrix13/quest/subtitles', 'online/session/ui/create',
                              'online/session/ui/create_model', 'ui/kit/kit',
                              'online/lobby/ui/lobby',
                              'online/lobby/ui/lobby_model', 'ui/kit/menu', 'ui/kit/model', 'ui/kit/notice',
                              'ui/kit/parts', 'ui/kit/online_model', 'ui/kit/online_page', 'ui/kit/shop_model',
                              'ui/kit/pause_tab', 'ui/kit/wheel', 'ui/kit/hub', 'ui/kit/hub_model',
                              'ui/kit/hub_view', 'ui/kit/rows', 'ui/kit/hub_online', 'ui/kit/hub_settings',
                              'ui/kit/hub_help', 'ui/kit/hub_shop', 'ui/kit/friend_picker',
                              'online/group/region_tabs', 'online/session/ui/sessions',
                              'online/session/ui/sessions_model', 'ui/text',
                              'core/line',
                              'core/player',
                              'core/actors',
                              'core/where',
                              'core/row_edit',
                              'core/picks',
                              'core/items',
                              'core/effect',
                              'core/worlds',
                              'core/regions',
                              'core/keep',
                              'ui/kit/hud_parts', 'ui/kit/menu_hud',
                              'ui/text/culture',
                              *(f'ui/text/{c}' for c in ('en', 'fr', 'ar', 'da', 'de', 'es', 'es-MX', 'fi', 'it',
                                                         'ja', 'ko', 'nl', 'no', 'pl', 'pt', 'pt-BR', 'ru', 'sv',
                                                         'th', 'tr', 'zh-Hans', 'zh-Hant')),
                              *(f'main/{name}' for name in ('boot', 'base', 'loader', 'commands', 'ui', 'input',
                                                             'frame', 'pass', 'keys', 'functions', 'rules', 'lock',
                                                             'renamed', 'interact')),
                              'online/modes/scoreattack/commands', 'online/modes/scoreattack/challenges',
                              'online/modes/scoreattack/model', 'online/modes/scoreattack/waves',
                              'online/modes/scoreattack/round', 'online/modes/scoreattack/run',
                              'online/modes/scoreattack/game', 'online/modes/scoreattack/ui/board',
                              'online/modes/fishing/commands', 'online/modes/fishing/model',
                              'online/modes/fishing/records', 'online/modes/fishing/rows',
                              'online/modes/fishing/round', 'online/modes/fishing/game',
                              'online/modes/fishing/ui/board',
                              'online/modes/photohunt/commands', 'online/modes/photohunt/model',
                              'online/modes/photohunt/records', 'online/modes/photohunt/targets',
                              'online/modes/photohunt/round', 'online/modes/photohunt/game',
                              'online/modes/photohunt/ui/board',
                              'world/maps/sboxion/commands', 'world/maps/sboxion/data',
                              'world/maps/sboxion/engine', 'world/maps/sboxion/recover',
                              'world/maps/sboxion/sboxion', 'world/maps/sboxion/rooms/list',
                              'world/maps/sboxion/rooms/rooms', 'world/maps/sboxion/tetrapod',
                              'world/maps/outlands/arrival', 'world/maps/outlands/commands',
                              'world/maps/outlands/data', 'world/maps/outlands/engine',
                              'world/maps/outlands/outlands', 'world/maps/outlands/recover',
                              'world/maps/outlands/switchoff',
                              'world/maps/sboxion/leftover',
                              'closet/cns_import', 'closet/commands', 'closet/dress', 'closet/fits', 'closet/json',
                              'closet/slots', 'closet/ui/model', 'closet/ui/probe',
                              'closet/colour', 'closet/shape', 'closet/thumbs', 'closet/packs', 'closet/options',
                              'closet/presets', 'closet/look', 'closet/head/cut', 'closet/head/stock',
                              'closet/head/wear', 'closet/head/made', 'closet/head/parts', 'closet/suits', 'closet/pin', 'closet/tints', 'closet/comrade_world',
                              'closet/equip/studio', 'closet/equip/toast', 'closet/equip/rows', 'closet/equip/list', 'closet/equip/icons',
                              'closet/equip/salon', 'closet/equip/page', 'closet/equip/page_model',
                              'closet/equip/mirror', 'closet/equip/search', 'closet/equip/turntable', 'closet/selftest',
                              'closet/tone', 'closet/weapon', 'closet/light',
                              'closet/equip/buttons', 'closet/equip/region_list', 'closet/equip/detail',
                              'closet/equip/camera', 'closet/equip/hints', 'closet/equip/names', 'closet/equip/comrades',
                              'closet/equip/frame_guide', 'closet/equip/layout', 'closet/equip/sb_tile',
                              'closet/equip/widget', 'closet/native',
                              'closet/cache/index', 'closet/debug', 'closet/pace', 'closet/reads', 'closet/timer',
                              'world/maps/sboxion/npcs/npcs',
                              'core/eve_bones', 'core/skeleton_size',
                              'characters/ahead', 'characters/aside', 'characters/arrival', 'characters/commands', 'characters/cuts', 'characters/face', 'characters/fit',
                              'characters/front', 'characters/raven', 'characters/roster', 'characters/rows/list', 'characters/rows/rows', 'characters/sb',
                              'characters/skins', 'characters/slots', 'characters/stage',
                              'characters/ui/creator', 'characters/ui/creator_view', 'characters/size', 'characters/wear',
                              'world/xionlift/commands', 'world/xionlift/data', 'world/xionlift/engine',
                              'world/xionlift/lift', 'world/xionlift/spot',
                              'online/staff/commands', 'online/staff/hash', 'online/staff/staff',
                              'online/modes/sp/commands', 'online/modes/sp/coop',
                              'online/modes/sp/economy/contract', 'online/modes/sp/economy/economy',
                              'online/modes/sp/economy/ledger', 'online/modes/sp/economy/online',
                              'online/modes/sp/economy/rules',
                              'online/modes/sp/economy/shop', 'online/modes/sp/outfits/variants',
                              'online/modes/sp/run/run', 'online/modes/sp/rows/list', 'online/modes/sp/rows/rows',
                              'online/modes/sp/ui/notice',
                              'online/modes/sp/ui/icons', 'online/modes/sp/ui/menu', 'online/modes/sp/ui/menu_view',
                              'online/modes/sp/ui/page',
                              'online/modes/sp/xion/clerk', 'online/modes/sp/xion/spots',
                              'online/modes/sp/audio/loops', 'online/modes/sp/audio/player',
                              'online/modes/sp/legacy/announcer', 'online/modes/sp/legacy/coop',
                              'online/modes/sp/legacy/coopmenu', 'online/modes/sp/legacy/generated',
                              'online/modes/sp/legacy/hazards', 'online/modes/sp/legacy/host',
                              'online/modes/sp/legacy/main', 'online/modes/sp/legacy/sbo',
                              'online/modes/sp/legacy/sbonet', 'online/modes/sp/legacy/spaudio',
                              'online/modes/sp/legacy/spmenu',
                              'fight/tiers/body', 'fight/tiers/commands', 'fight/tiers/hurt', 'fight/tiers/paint',
                              'fight/tiers/pay', 'fight/tiers/rows', 'fight/tiers/split', 'fight/tiers/tiers',
                              'fight/tiers/traits',
                              'fight/tiers/ui/page',
                              'world/raids/clock', 'world/raids/commands',
                              'world/raids/glow/glow', 'world/raids/glow/sword', 'world/raids/grades',
                              'world/raids/kiosk', 'world/raids/raid', 'world/raids/rules', 'world/raids/spots',
                              'world/raids/nova/talk', 'world/raids/nova/ui/talk_box',
                              'world/raids/ui/page',
                              'world/raids/zones/blink', 'world/raids/zones/bodies', 'world/raids/zones/draw',
                              'world/raids/zones/flow', 'world/raids/zones/gap', 'world/raids/zones/gap_rows',
                              'world/raids/zones/home', 'world/raids/zones/icons', 'world/raids/zones/list', 'world/raids/zones/look', 'world/raids/zones/paint',
                              'world/raids/zones/rules', 'world/raids/zones/title',
                              'fight/scaling/commands', 'fight/scaling/scaling',
                              'story/escalation/commands', 'story/escalation/missions', 'story/escalation/tier',
                              'story/escalation/ui/page',
                              'online/entry/api', 'online/entry/ban', 'online/entry/closet_look', 'online/entry/commands', 'online/entry/engine',
                              'online/entry/entry',
                              'online/entry/equip', 'online/entry/flow', 'online/entry/json', 'online/entry/map/data',
                              'online/entry/map/map', 'online/entry/place', 'online/entry/rules',
                              'online/entry/shell',
                              'online/entry/title/engine', 'online/entry/title/stage', 'online/entry/ui/screen',
                              'online/entry/look/engine', 'online/entry/look/look',
                              'online/tour/body', 'online/tour/chain', 'online/tour/commands', 'online/tour/lily', 'online/tour/load',
                              'online/tour/light', 'online/tour/quests', 'online/tour/ui/page',
                              'online/tour/objective/objective', 'online/tour/ui/objective_hud', 'online/tour/ui/marker',
                              'online/tour/intro/intro', 'online/tour/intro/pan', 'online/tour/ui/intro_box',
                              'online/tour/stops/stops', 'online/tour/voice/voice', 'online/tour/voice/lengths',
                              'online/tour/voice/mouth', 'online/tour/voice/mouths', 'online/tour/voice/gestures',
                              'fight/classes/burst/hud_icons', 'fight/classes/burst/skills', 'fight/classes/burst/slots', 'fight/classes/burst/watch',
                              'fight/classes/choice', 'fight/classes/classes', 'fight/classes/commands',
                              'fight/classes/progress/skill_nodes', 'fight/classes/progress/skill_variants',
                              'fight/classes/progress/steps',
                              'fight/classes/progress/store', 'fight/classes/progress/xp',
                              'fight/classes/progress/respec', 'fight/classes/online/record',
                              'fight/classes/trainer/aria', 'fight/classes/trainer/body',
                              'fight/classes/trainer/load', 'fight/classes/trainer/paint', 'fight/classes/trainer/talk', 'fight/classes/trainer/voice', 'fight/classes/trainer/lengths',
                              'fight/classes/trainer/gestures', 'fight/classes/trainer/ground/ground',
                              'fight/classes/trainer/ground/game',
                              'fight/classes/rows/list', 'fight/classes/rows/live', 'fight/classes/rows/rows',
                              'fight/classes/tools/cooldown', 'fight/classes/tools/dressing', 'fight/classes/tools/use',
                              'fight/classes/ui/page', 'fight/classes/ui/steps_page', 'fight/classes/ui/wheel',
                              'fight/classes/ui/talk_box', 'fight/classes/ui/art', 'fight/classes/ui/pictures',
                              'fight/classes/ui/shell', 'fight/classes/ui/choice/model', 'fight/classes/ui/choice/view',
                              'fight/classes/ui/tree/layout', 'fight/classes/ui/tree/model',
                              'fight/classes/ui/tree/view', 'fight/classes/ui/skills_entry',
                              'fight/classes/wheel/button', 'fight/classes/wheel/keys',
                              'story/escalation/commands', 'story/escalation/missions', 'story/escalation/tier',
                              'story/escalation/ui/page', 'story/escalation/online',
                              'story/replay/commands',
                              'fight/density/commands', 'fight/density/density', 'fight/density/rules',
                              'fight/density/settle',
                              'story/adam/missions/pick', 'story/adam/talk/talk', 'story/adam/ui/page',
                              'story/adam/ui/missions/art', 'story/adam/ui/missions/model', 'story/adam/ui/missions/view',
                              'story/adam/ui/results/model', 'story/adam/ui/results/view',
                              'story/adam/squad/ready', 'story/adam/ui/talk_box', 'story/adam/spot',
                              'story/adam/probe', 'story/adam/commands', 'story/adam/body/stand', 'story/adam/body/game', 'story/adam/body/holo',
                              'story/adam/body/load', 'story/adam/body/gestures', 'story/adam/talk/mouth',
                              'story/adam/voice/voice', 'story/adam/voice/lengths', 'story/adam/voice/mouths',
                              'world/areas/commands', 'world/areas/lines', 'world/areas/rule',
                              'world/areas/voice', 'world/areas/lengths',
                              'world/markers/markers',
                              'world/mapmarks/mapmarks', 'world/mapmarks/places', 'world/mapmarks/skin',
                              'world/residents/cast', 'world/residents/game', 'world/residents/gestures',
                              'world/residents/load', 'world/residents/post', 'world/residents/salon', 'world/residents/stand',
                              'online/notices/board', 'online/notices/card', 'online/notices/commands',
                              'online/notices/engine', 'online/notices/inbox', 'online/notices/notices',
                              'online/notices/ui/banner', 'online/notices/ui/card',
                              'online/presence/commands', 'online/presence/place', 'online/presence/presence',
                              'online/arrival/commands', 'online/arrival/landing', 'online/arrival/mark',
                              'online/arrival/movie/acts', 'online/arrival/movie/camera',
                              'online/arrival/movie/city', 'online/arrival/movie/faces', 'online/arrival/movie/targets',
                              'online/arrival/movie/limp',
                              'online/arrival/movie/textures',
                              'online/arrival/movie/movie', 'online/arrival/movie/music',
                              'online/arrival/movie/path', 'online/arrival/movie/shots', 'online/arrival/movie/space',
                              'online/arrival/ui/screen', 'online/arrival/ui/title/motion',
                              'online/arrival/ui/title/view',
                              'online/arrival/pods/crater', 'online/arrival/pods/fall', 'online/arrival/pods/load',
                              'online/arrival/pods/pods',
                              'online/arrival/pods/stand',
                              *(f'{module}/wiring' for module in ('online/partner', 'online/modes/nightop',
                                                                  'fight/bosses', 'online/group',
                                                                   'online/modes/race', 'eve', 'story/scenes',
                                                                   'world/maps/matrix13',
                                                                   'online/session', 'online/photo', 'fight/enemies',
                                                                   'story/quests', 'world/objects',
                                                                   'story/together', 'online/lobby', 'vehicles/bike',
                                                                   'world/daynight', 'world/weather', 'cutmenus',
                                                                   'online/saves', 'world/teamshop',
                                                                   'fight/gunmode', 'online/modes/scoreattack',
                                                                   'online/modes/fishing', 'online/modes/photohunt',
                                                                   'world/maps/sboxion', 'closet', 'characters',
                                                                   'world/xionlift', 'online/auth', 'online/mmo',
                                                                   'online/staff', 'online/entry', 'online/modes/sp',
                                                                   'fight/tiers', 'world/raids', 'fight/scaling',
                                                                   'online/tour', 'fight/classes', 'story/escalation',
                                                                   'story/replay', 'fight/density', 'story/adam',
                                                                   'world/areas', 'online/notices',
                                                                   'world/maps/outlands', 'world/markers',
                                                                   'world/mapmarks', 'world/residents',
                                                                   'online/presence', 'online/arrival')),
                              'version'))}
    assert set(files) == shipped - docs, sorted(files)
    assert not [rel for rel in files if rel != install.FILE_LIST and
                any(fnmatch(Path(rel).name, bad) for bad in ('sbo-*', '*.sav', 'steam_api*', '*.pak', '*.uasset'))]
    # package() lists every file it writes in sbo-files.txt, sorted, one a line: the sign-in's Lua hash follows it.
    assert files[install.FILE_LIST].decode().splitlines() == sorted(set(files) - {install.FILE_LIST})
    # closet/thumbs.lua's pictures of creators' outfits, in a checkout that a game's mod folder links to, never ship.
    repo = tmp / 'thumbs-checkout'
    # Nor do the SP files a Lua test run leaves in the checkout's SurvivalProtocol folder.
    for rel in ('mod/StellarBladeOnline/Scripts/main.lua', 'mod/StellarBladeOnline/closet-thumbs/fit/full.png',
                'mod/StellarBladeOnline/SurvivalProtocol/crumbs.txt'):
        (repo / rel).parent.mkdir(parents=True, exist_ok=True)
        (repo / rel).write_bytes(b'x')
    # The mod folder's files of assets/sbo (Git LFS: Stellar Closet's icons) ship in it; a pak of assets/sbo does not.
    icon = repo / 'assets/sbo' / install.MOD_ASSETS / 'Scripts/closet/ui/icons/hair.png'
    icon.parent.mkdir(parents=True)
    icon.write_bytes(b'png')
    (repo / 'assets/manifest.json').write_text(json.dumps({
        f'sbo/{install.MOD_ASSETS}Scripts/closet/ui/icons/hair.png':
            {'sha256': hashlib.sha256(b'png').hexdigest(), 'size': 3, 'version': 'v'},
        'sbo/SB/Content/Paks/~mods/zSBO_Test_P.pak': {'sha256': '0' * 64, 'size': 1, 'version': 'v'}}))
    saved = install.ROOT, install.ASSETS, install.ASSETS_MANIFEST
    install.ROOT, install.ASSETS, install.ASSETS_MANIFEST = repo, repo / 'assets', repo / 'assets/manifest.json'
    try:
        assert sorted(install.package('v', dll)) == ['Scripts/closet/ui/icons/hair.png', 'Scripts/main.lua',
                                                     'Scripts/version.lua', 'StellarBladeOnline.dll',
                                                     install.FILE_LIST]
        # A Git LFS pointer in place of an icon stops it: it never ships as a picture.
        icon.write_bytes(install.LFS_POINTER + b'oid sha256:00\n')
        assert run(install.package, 'v', dll)[0].endswith('is a Git LFS pointer, not the pak: run git lfs install '
                                                          'then git lfs pull')
    finally: install.ROOT, install.ASSETS, install.ASSETS_MANIFEST = saved

    # 12. The release zip: the same inputs give the same bytes, with the commit's time and one mode on every entry,
    # in sorted names, and SHA256SUMS.txt covers every other entry, the docs included. The art is installed, not zipped.
    when = 1760000000  # An even second: a zip stores times in two-second steps.
    zips = [tmp / 'a/one.zip', tmp / 'b/two.zip']
    for path in zips: install.write_zip(path, files, '# changes\n', when)
    assert zips[0].read_bytes() == zips[1].read_bytes()
    top = install.ZIP_DIR + '/'  # The game's own path, as UE4SS's zip has it.
    assert top == 'SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/'
    with zipfile.ZipFile(zips[0]) as archive:
        entries = archive.infolist()
        assert [e.filename for e in entries] == sorted(f'{top}{rel}' for rel in shipped - {install.ART})
        for e in entries:
            assert (e.date_time, e.external_attr, e.compress_type) == (time.gmtime(when)[:6], 0o100644 << 16,
                                                                      zipfile.ZIP_DEFLATED), e
        assert archive.read(top + 'CHANGELOG.md') == b'# changes\n'
        sums = archive.read(top + 'SHA256SUMS.txt').decode()
        assert sums == ''.join(f'{hashlib.sha256(archive.read(e)).hexdigest()}  {e.filename[len(top):]}\n'
                               for e in entries if e.filename != top + 'SHA256SUMS.txt'), sums
        assert all(f'  {name}\n' in sums for name in docs - {'SHA256SUMS.txt'}), sums
        for name in install.DOCS:  # The license files go into the zip as they are in the repository.
            assert archive.read(f'{top}{name}') == (install.ROOT / name).read_bytes(), name
        assert b'SBO License' in archive.read(top + 'LICENSE')

    # 12b. test_zip_with_paks_at_game_paths: write_zip with paks (assets/sbo's) adds each one at its path under the
    # game folder, such as SB/Content/Paks/~mods/SBORealm/, with the same time and mode. The mod's entries stay.
    # SHA256SUMS.txt keeps the mod's lines first, then gives each pak a line with its path from the mod folder: every
    # line resolves there to the entry it hashes, so `sha256sum -c SHA256SUMS.txt` in the mod folder checks the paks.
    paks_src = tmp / 'zip-realm'
    paks_src.mkdir()
    for name in install.REALM_PAK: (paks_src / name).write_bytes(f'{name} data'.encode())
    with_pak = tmp / 'c/realm.zip'
    install.write_zip(with_pak, files, '# changes\n', when,
                      {f'SB/Content/Paks/~mods/SBORealm/{name}': paks_src / name for name in install.REALM_PAK})
    with zipfile.ZipFile(with_pak) as archive, zipfile.ZipFile(zips[0]) as plain:
        realm = [e for e in archive.infolist() if not e.filename.startswith(top)]
        assert [e.filename for e in realm] == [f'SB/Content/Paks/~mods/SBORealm/zSBO_Realm_P.{ext}'
                                               for ext in ('pak', 'ucas', 'utoc')], [e.filename for e in realm]
        for e in realm:
            assert archive.read(e) == f'{e.filename.rsplit("/", 1)[1]} data'.encode()
            assert (e.date_time, e.external_attr) == (time.gmtime(when)[:6], 0o100644 << 16), e
        sums_entry = top + 'SHA256SUMS.txt'
        assert {e.filename: archive.read(e) for e in archive.infolist()
                if e.filename.startswith(top) and e.filename != sums_entry} == \
            {e.filename: plain.read(e) for e in plain.infolist() if e.filename != sums_entry}
        sums, plain_sums = archive.read(sums_entry).decode(), plain.read(sums_entry).decode()
        assert sums.startswith(plain_sums) and sums != plain_sums, sums
        lines = [line.split('  ', 1) for line in sums.splitlines()]
        assert {posixpath.normpath(top + rel): digest for digest, rel in lines} == \
            {e.filename: hashlib.sha256(archive.read(e)).hexdigest()
             for e in archive.infolist() if e.filename != sums_entry}, sums
        assert len(lines) == len(archive.infolist()) - 1, sums

    def put(root, files):
        for rel, data in files.items():
            (root / rel).parent.mkdir(parents=True, exist_ok=True)
            (root / rel).write_bytes(data)

    # 14. --pak copies the three hall lobby pak files of its folder into ~mods, made when missing, and nothing else of
    # that folder. A fresh copy backs up nothing.
    paks = install.GAME / 'SB/Content/Paks'
    lobby, src = paks / '~mods', tmp / 'pak'
    pak1, pak2 = ({name: f'{name} {n}'.encode() for name in install.PAK} for n in (1, 2))
    put(paks, {'LogicMods/x.pak': b'logic'})
    put(src, {**pak1, 'SHA256SUMS': b'sums'})
    count = len(backups())
    code, out = run(install.install_pak, install.pak_sources(src), lobby, False)
    assert code is None and out == f'Installed 3 pak files into {lobby}\n', out
    assert files_of(paks) == {'LogicMods/x.pak': b'logic', **{f'~mods/{n}': d for n, d in pak1.items()}}
    assert len(backups()) == count

    # 15. A reinstall backs up the three files it replaces and only them: another mod's paks, another mod's folder in
    # ~mods and LogicMods are never read, backed up or changed.
    others = {**{f'~mods/zOtherMod_P.{ext}': f'other {ext}'.encode() for ext in ('pak', 'ucas', 'utoc')},
              '~mods/CustomNanosuitSystem/x.pak': b'cns', 'LogicMods/x.pak': b'logic'}
    put(paks, others)
    put(src, pak2)
    old = set(backups())
    code, out = run(install.install_pak, install.pak_sources(src), lobby, False)
    new, = set(backups()) - old
    assert code is None and out == f'Backed up 3 files into {new / "Paks"}\nInstalled 3 pak files into {lobby}\n', out
    assert files_of(new / 'Paks') == pak1
    assert files_of(paks) == {**others, **{f'~mods/{n}': d for n, d in pak2.items()}}

    # 16. A copy that does not hash like its source stops the install and names the file. A folder without one of the
    # three files is refused before anything is copied.
    shutil_, install.shutil = install.shutil, types.SimpleNamespace(
        copy2=shutil.copy2, copyfile=lambda a, b: Path(b).write_bytes(b'torn'))
    try:
        code, out = run(install.install_pak, install.pak_sources(src), lobby, False)
    finally: install.shutil = shutil_
    assert code == f'{lobby / "zSBO_Lobby.pak"} does not hash like {src / "zSBO_Lobby.pak"}: install it again', code
    assert run(install.install_pak, install.pak_sources(src), lobby, False)[0] is None
    assert files_of(paks) == {**others, **{f'~mods/{n}': d for n, d in pak2.items()}}
    (src / 'zSBO_Lobby.ucas').rename(tmp / 'aside.ucas')
    assert run(install.pak_sources, src) == (f'No zSBO_Lobby.ucas in {src}', '')
    (tmp / 'aside.ucas').rename(src / 'zSBO_Lobby.ucas')

    # 17. A pak dry run says what it would do and changes nothing. While the game runs, a pak install and an uninstall
    # with the pak in ~mods change nothing either.
    before = tree()
    assert run(install.install_pak, install.pak_sources(src), lobby, True) == (
        None, f'Dry run: would back up 3 pak files first\nDry run: would install 3 pak files into {lobby}\n')
    assert tree() == before
    install.running_game = lambda: True
    assert run(install.install_pak, install.pak_sources(src), lobby, False) == (CLOSE, '')
    assert uninstall() == (CLOSE, '') and tree() == before
    install.running_game = lambda: False

    # 18. An uninstall backs up and removes the three pak files and nothing else in ~mods or LogicMods, first without
    # the mod folder, then with an installed one; its dry run says so. With no pak left it says nothing about one.
    if linked: target.unlink()  # The link of 10: no mod folder now.
    nothing = f'Nothing to uninstall: no StellarBladeOnline folder at {target}\n'
    before = tree()
    assert uninstall('--dry-run') == (None, f'Dry run: would back up 3 pak files into {install.BACKUPS} and remove '
                                            f'them from {lobby}\n{nothing}') and tree() == before
    old = set(backups())
    code, out = uninstall()
    new, = set(backups()) - old
    assert code is None and out == (f'Backed up 3 files into {new / "Paks"}\n'
                                    + ''.join(f'Removed {lobby / name}\n' for name in install.PAK) + nothing), out
    assert files_of(new / 'Paks') == pak2 and files_of(paks) == others
    before = tree()
    assert uninstall() == (None, nothing) and tree() == before
    # A tester's uninstall: the pak and an installed mod folder. The pak goes first, each into its own backup folder
    # (one frozen second, so the mod's gets -1).
    (mods / 'mods.txt').write_bytes(b'BPModLoaderMod : 1\n')  # 9's StellarBladeOnline line would add its report.
    assert run(install.install_files, target, v2)[0] is None
    assert run(install.install_pak, install.pak_sources(src), lobby, False)[0] is None
    clock = install.time
    install.time = types.SimpleNamespace(strftime=time.strftime, gmtime=lambda: time.gmtime(0))
    try:
        code, out = uninstall()
    finally: install.time = clock
    pak_dest = install.BACKUPS / '19700101T000000Z/Paks'
    mod_dest = install.BACKUPS / '19700101T000000Z-1/StellarBladeOnline'
    assert code is None and out == (f'Backed up 3 files into {pak_dest}\n'
                                    + ''.join(f'Removed {lobby / name}\n' for name in install.PAK)
                                    + f'Backed up 4 files into {mod_dest}\nRemoved {target}\n{SAVES_LINE}'), out
    assert files_of(pak_dest) == pak2 and files_of(paks) == others and not target.exists()
    assert files_of(mod_dest) == {**v2, install.MANIFEST: b''.join(f'{r}\n'.encode() for r in sorted(v2))}

    # 19. main with --pak, on a new game folder: no Paks folder, or a folder without the three files, stops it before
    # the tests (a run of them would run this test again). Then its dry run and its install each say the mod's line,
    # then the pak's, and the install copies the pak.
    game2 = tmp / 'game2'
    target2, lobby2 = game2 / 'SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline', game2 / 'SB/Content/Paks/~mods'
    target2.parent.mkdir(parents=True)
    (tmp / 'empty').mkdir()
    saved = install.subprocess, install.sanitizers, install.version, install.package

    def pak(folder, *extra):
        return run(install.main, ['--pak', str(folder), *extra, '--game', str(game2)])

    def tests_ran(*args, **kwargs):
        raise AssertionError('main ran the tests')

    install.subprocess = types.SimpleNamespace(run=tests_ran)
    try:
        assert pak(src) == (f'No Paks folder at {lobby2.parent}', '')
        lobby2.parent.mkdir(parents=True)
        assert pak(tmp / 'empty') == (f'No {", ".join(install.PAK)} in {tmp / "empty"}', '')
        install.subprocess = types.SimpleNamespace(run=lambda *args, **kwargs: None, DEVNULL=None)
        install.sanitizers, install.version = (lambda: []), (lambda: 'v')
        install.package = lambda ver, dll, local: {'enabled.txt': b''}
        assert pak(src, '--dry-run') == (None, f'Version: v\nDry run: would install 1 files into {target2}\n'
                                               f'Dry run: would install 3 pak files into {lobby2}\n')
        assert not target2.exists() and not lobby2.exists()
        assert pak(src) == (None, f'Version: v\nInstalled 1 files into {target2}\n'
                                  f'Installed 3 pak files into {lobby2}\n')
    finally: install.subprocess, install.sanitizers, install.version, install.package = saved
    assert files_of(lobby2) == pak2

    # 19b. --realm-pak: the realm pak's three files go into ~mods/SBORealm, alone (no lobby pak in its folder) or
    # beside --pak, backed up when replaced. A folder without one of them stops it before the tests and names the
    # file. --pak copies the lobby set only, even from a folder that holds the realm set too. --uninstall backs up and
    # removes the realm set as well. Never with --uninstall or --zip: the zip takes assets/sbo's paks (12b).
    realm1, realm2 = ({name: f'{name} {n}'.encode() for name in install.REALM_PAK} for n in (1, 2))
    rsrc, realm_dir = tmp / 'realm', lobby2 / install.REALM_DIR
    put(rsrc, realm1)

    def main2(*args):
        return run(install.main, [*args, '--game', str(game2)])

    saved = install.subprocess, install.sanitizers, install.version, install.package
    install.subprocess = types.SimpleNamespace(run=tests_ran)
    try:
        (rsrc / 'zSBO_Realm_P.utoc').rename(tmp / 'aside.utoc')
        assert main2('--realm-pak', str(rsrc)) == (f'No zSBO_Realm_P.utoc in {rsrc}', '')
        (tmp / 'aside.utoc').rename(rsrc / 'zSBO_Realm_P.utoc')
        assert main2('--realm-pak', str(rsrc), '--uninstall')[0] == 2
        assert main2('--realm-pak', str(rsrc), '--zip')[0] == 2
        assert not realm_dir.exists()
        install.subprocess = types.SimpleNamespace(run=lambda *args, **kwargs: None, DEVNULL=None)
        install.sanitizers, install.version = (lambda: []), (lambda: 'v')
        install.package = lambda ver, dll, local: {'enabled.txt': b''}
        code, out = main2('--realm-pak', str(rsrc))
        assert code is None and out.endswith(f'Installed 3 pak files into {realm_dir}\n'), out
        assert files_of(lobby2) == {**pak2, **{f'{install.REALM_DIR}/{n}': d for n, d in realm1.items()}}
        put(src, realm2)  # The lobby folder now holds both sets.
        old = set(backups())
        code, out = main2('--pak', str(src), '--realm-pak', str(src))
        new = sorted(set(backups()) - old)
        assert code is None and f'Installed 3 pak files into {lobby2}\n' in out and out.endswith(
            f'Installed 3 pak files into {realm_dir}\n'), out
        assert files_of(lobby2) == {**pak2, **{f'{install.REALM_DIR}/{n}': d for n, d in realm2.items()}}
        assert any(files_of(b / 'Paks') == realm1 for b in new)
        code, out = main2('--pak', str(src))
        assert code is None and f'{realm_dir}' not in out
        assert files_of(lobby2) == {**pak2, **{f'{install.REALM_DIR}/{n}': d for n, d in realm2.items()}}
    finally: install.subprocess, install.sanitizers, install.version, install.package = saved
    old = set(backups())
    code, out = main2('--uninstall')
    assert code is None and ''.join(f'Removed {realm_dir / name}\n' for name in install.REALM_PAK) in out, out
    assert files_of(lobby2) == {} and any(files_of(b / 'Paks') == realm2 for b in set(backups()) - old)

    # 19c. --sp-assets: the SP assets of a folder (or of tools/sp/assets/pack.py's archive) go to their game paths,
    # each checked against the stamp sbo-assets.lua. RoguelikeMode_P stays out with a log line unless --sp-tables.
    # A file the stamp does not list, a listed file missing or one that differs stops it before the tests. A file
    # already there with the same bytes is left alone; the ones replaced are backed up. --uninstall leaves them.
    # SP's media and the stamp sit in SP's folder inside SBO's, never in SP's own Mods/RoguelikeMode.
    SP = 'SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/SurvivalProtocol/'
    ICON = SP + 'Icons/sp_icon_1.png'
    assert install.SP_STAMP == SP + 'sbo-assets.lua'
    tables = {f'{install.SP_TABLES}{ext}': f'tables {ext}'.encode() for ext in ('pak', 'ucas', 'utoc')}
    assets = {'SB/Content/Paks/~mods/SurvivalProtocolAudio/zSBO_SPAudio_P.pak': b'audio',
              ICON: b'icon', **tables}

    def stamped(root, files):
        put(root, files)
        lines = ''.join(f"    [{rel!r}] = {{size = {len(data)}, sha256 = {hashlib.sha256(data).hexdigest()!r}}},\n"
                        for rel, data in sorted(files.items()))
        put(root, {install.SP_STAMP: f"return {{version = 'v', files = {{\n{lines}}}}}\n".encode()})

    spsrc = tmp / 'sp'
    stamped(spsrc, assets)
    stamp = (spsrc / install.SP_STAMP).read_bytes()
    no_tables = {rel: data for rel, data in assets.items() if rel not in tables}
    assert set(install.sp_files(spsrc)) == {*no_tables, install.SP_STAMP}
    assert set(install.sp_files(spsrc, True)) == {*assets, install.SP_STAMP}
    (spsrc / 'SB/stray.txt').write_bytes(b'x')
    assert run(install.sp_files, spsrc)[0] == f'{spsrc / "SB/stray.txt"} is not in {install.SP_STAMP}: pack the ' \
                                              'assets again'
    (spsrc / 'SB/stray.txt').unlink()
    (spsrc / 'SB/Content/Paks/~mods/SurvivalProtocolAudio/zSBO_SPAudio_P.pak').write_bytes(b'AUDIO')
    assert run(install.sp_files, spsrc)[0].endswith(f'differs from {install.SP_STAMP}: pack the assets again')
    (spsrc / 'SB/Content/Paks/~mods/SurvivalProtocolAudio/zSBO_SPAudio_P.pak').unlink()
    assert run(install.sp_files, spsrc)[0].startswith('No SB/Content/Paks/~mods/SurvivalProtocolAudio/zSBO_SPAudio_P')
    put(spsrc, no_tables)
    for rel in tables: (spsrc / rel).unlink()  # Listed tables missing: left out by default, refused with the flag.
    assert set(install.sp_files(spsrc)) == {*no_tables, install.SP_STAMP}
    assert run(install.sp_files, spsrc, True)[0] == f'No {install.SP_TABLES}pak in {spsrc} (3 listed files missing)'
    put(spsrc, tables)
    stamped(tmp / 'sp-archive', no_tables)  # The archive's case: its stamp lists no tables.
    assert set(install.sp_files(tmp / 'sp-archive')) == {*no_tables, install.SP_STAMP}
    assert run(install.sp_files, tmp / 'sp-archive', True)[0] == f'No RoguelikeMode_P in {tmp / "sp-archive"}'
    assert run(install.sp_files, tmp / 'empty')[0] == f'No {install.SP_STAMP} in {tmp / "empty"}: not an SP assets ' \
                                                      'folder'
    assert run(install.sp_source, tmp / 'none')[0] == f'No SP assets folder or archive at {tmp / "none"}'
    assert install.sp_source(spsrc) == spsrc
    assert main2('--sp-assets', str(spsrc), '--zip')[0] == 2
    assert main2('--sp-assets', str(spsrc), '--uninstall')[0] == 2
    assert main2('--sp-tables')[0] == 2
    old_save = game2 / 'SB/Content/Paks/~mods/SurvivalProtocolOutfits/survival_protocol_outfits.dekcns.json'
    put(game2, {ICON: b'old icon',
                old_save.relative_to(game2).as_posix(): b'player'})
    saved = install.subprocess, install.sanitizers, install.version, install.package
    try:
        install.subprocess = types.SimpleNamespace(run=lambda *args, **kwargs: None, DEVNULL=None)
        install.sanitizers, install.version = (lambda: []), (lambda: 'v')
        install.package = lambda ver, dll, local: {'enabled.txt': b''}
        code, out = main2('--sp-assets', str(spsrc), '--dry-run')
        assert code is None and out.startswith(install.SP_LEFT_OUT + '\n') and out.endswith(
            f'Dry run: would back up 1 SP asset files first\nDry run: would install 3 SP asset files into {game2} '
            '(0 already there)\n'), out
        assert (game2 / ICON).read_bytes() == b'old icon'
        old = set(backups())
        code, out = main2('--sp-assets', str(spsrc))
        assert code is None and out.endswith(f'Installed 3 SP asset files into {game2} (0 already there)\n'), out
        new = sorted(set(backups()) - old)
        assert [files_of(b / 'SP') for b in new] == [
            {ICON: b'old icon'}]
        for rel, data in {**no_tables, install.SP_STAMP: stamp}.items(): assert (game2 / rel).read_bytes() == data, rel
        assert not [rel for rel in tables if (game2 / rel).exists()], 'RoguelikeMode_P only with --sp-tables'
        assert old_save.read_bytes() == b'player', "the player's outfit list stays"
        old = set(backups())
        code, out = main2('--sp-assets', str(spsrc), '--sp-tables')
        assert code is None and install.SP_LEFT_OUT not in out and out.endswith(
            f'Installed 3 SP asset files into {game2} (3 already there)\n'), out
        assert not [b for b in set(backups()) - old if (b / 'SP').exists()], 'no SP file replaced: no SP backup'
        for rel, data in tables.items(): assert (game2 / rel).read_bytes() == data, rel
    finally: install.subprocess, install.sanitizers, install.version, install.package = saved
    # --uninstall keeps SP's folder (the player's progress and SP's media) and says so. The rest of SBO's folder goes.
    put(game2, {SP + 'progress.txt': b'tier=3\n'})
    sp_dir = game2 / SP
    before = files_of(sp_dir)
    code, out = main2('--uninstall', '--dry-run')
    assert code is None and f'Dry run: would keep {sp_dir}\n' in out and files_of(sp_dir) == before, out
    assert (target2 / install.MANIFEST).is_file()
    old = set(backups())
    code, out = main2('--uninstall')
    kept = (f"Removed everything in {target2} except SurvivalProtocol\n"
            f"Kept {sp_dir}: Survival Protocol's progress, icons and backgrounds\n")
    assert code is None and kept in out, out
    assert (game2 / install.SP_STAMP).is_file(), '--uninstall leaves the SP assets'
    assert files_of(sp_dir) == before and [p.name for p in target2.iterdir()] == ['SurvivalProtocol']
    new, = set(backups()) - old
    assert files_of(new / 'StellarBladeOnline') and not (new / 'StellarBladeOnline/SurvivalProtocol').exists()
    # An install never removes a file under SP's folder, even one an older manifest listed.
    (target2 / install.MANIFEST).write_text('SurvivalProtocol/progress.txt\nold.lua\n', encoding='utf-8')
    (target2 / 'old.lua').write_bytes(b'old')
    assert list(install.stale(target2, {})) == [target2 / 'old.lua']
    for path in (target2 / install.MANIFEST, target2 / 'old.lua'): path.unlink()

    # 19e. --sp-pak: SP's condition pak zSBO_SPConditions_P (its 39 condition assets) from a folder outside git into
    # ~mods/SurvivalProtocolConditions, only with the bytes SP_PAK_SHA256 pins; a missing file or other bytes stop it
    # before the tests. Never with --zip, --uninstall or --sp-tables. The pak it replaces is backed up. The
    # condition-only RoguelikeMode_P an older --sp-pak installed (all three files with SP_OLD_PAK_SHA256's bytes) is
    # backed up and removed. Any other RoguelikeMode_P (19c's 14-table one, or the stub .pak alone) stays, reported.
    cond = {name: f'condition {name}'.encode() for name in install.SP_PAK}
    old_cond = {name: f'old condition {name}'.encode() for name in install.SP_OLD_PAK_SHA256}
    cond_src = tmp / 'sp-pak'
    cond_dir = lobby2 / install.SP_PAK_DIR
    assert install.SP_PAK_DIR == 'SurvivalProtocolConditions'
    put(cond_src, cond)
    pinned, old_pinned = install.SP_PAK_SHA256, install.SP_OLD_PAK_SHA256
    install.SP_PAK_SHA256 = {name: hashlib.sha256(data).hexdigest() for name, data in cond.items()}
    install.SP_OLD_PAK_SHA256 = {name: hashlib.sha256(data).hexdigest() for name, data in old_cond.items()}
    kept = install.SP_OLD_KEPT.format(lobby2) + '\n'
    assert kept.startswith("SP's old tables pak RoguelikeMode_P is in ~mods: set it aside"), kept
    saved = install.subprocess, install.sanitizers, install.version, install.package
    try:
        install.subprocess = types.SimpleNamespace(run=tests_ran)
        assert main2('--sp-pak', str(cond_src), '--zip')[0] == 2
        assert main2('--sp-pak', str(cond_src), '--uninstall')[0] == 2
        assert main2('--sp-pak', str(cond_src), '--sp-assets', str(spsrc), '--sp-tables')[0] == 2
        assert main2('--sp-pak', str(tmp / 'empty')) == (f'No {", ".join(install.SP_PAK)} in {tmp / "empty"}', '')
        (cond_src / 'zSBO_SPConditions_P.ucas').write_bytes(b'14 full tables')
        assert main2('--sp-pak', str(cond_src)) == (f'{cond_src / "zSBO_SPConditions_P.ucas"} is not the SP condition '
                                                    'pak this SBO knows (its sha256 differs from SP_PAK_SHA256)', '')
        put(cond_src, cond)
        install.subprocess = types.SimpleNamespace(run=lambda *args, **kwargs: None, DEVNULL=None)
        install.sanitizers, install.version = (lambda: []), (lambda: 'v')
        install.package = lambda ver, dll, local: {'enabled.txt': b''}
        olds = list(install.SP_OLD_PAK_SHA256)
        tables_before = {name: (lobby2 / name).read_bytes() for name in olds}  # 19c's old 14-table pak.
        code, out = main2('--sp-pak', str(cond_src), '--dry-run')
        assert code is None and out.endswith(f'Dry run: would install 3 pak files into {cond_dir}\n' + kept), out
        assert not cond_dir.exists()
        old = set(backups())
        code, out = main2('--sp-pak', str(cond_src))
        assert code is None and out.endswith(f'Installed 3 pak files into {cond_dir}\n' + kept), out
        assert files_of(cond_dir) == cond and set(backups()) == old, 'nothing replaced: no backup'
        assert {name: (lobby2 / name).read_bytes() for name in olds} == tables_before, "SP's tables pak stays"
        # The stub .pak alone with the old pin's bytes is not SBO's condition pak: it stays too.
        for name in olds[1:]: (lobby2 / name).unlink()
        put(lobby2, {olds[0]: old_cond[olds[0]]})
        code, out = main2('--sp-pak', str(cond_src))
        assert code is None and out.endswith(kept) and (lobby2 / olds[0]).read_bytes() == old_cond[olds[0]], out
        # An older --sp-pak's condition-only RoguelikeMode_P: backed up and removed. The new pak's copy is backed up.
        put(lobby2, old_cond)
        code, out = main2('--sp-pak', str(cond_src), '--dry-run')
        assert code is None and out.endswith(f'Dry run: would back up 3 pak files first\n'
                                             f'Dry run: would install 3 pak files into {cond_dir}\n'
                                             f'Dry run: would back up 3 pak files into {install.BACKUPS} and remove '
                                             f'them from {lobby2}\n'), out
        assert {name: (lobby2 / name).read_bytes() for name in olds} == old_cond
        old = set(backups())
        code, out = main2('--sp-pak', str(cond_src))
        assert code is None and out.endswith(''.join(f'Removed {lobby2 / name}\n' for name in olds)), out
        assert not [name for name in olds if (lobby2 / name).exists()] and files_of(cond_dir) == cond
        assert any(files_of(b / 'Paks') == old_cond for b in set(backups()) - old), 'the old pak is backed up'
        assert any(files_of(b / 'Paks') == cond for b in set(backups()) - old), 'the replaced new pak is backed up'
        put(lobby2, tables_before)  # 19c's state again for the parts after this one.
    finally:
        install.subprocess, install.sanitizers, install.version, install.package = saved
        install.SP_PAK_SHA256, install.SP_OLD_PAK_SHA256 = pinned, old_pinned
    assert set(pinned) == set(install.SP_PAK) and all(len(h) == 64 for h in pinned.values())
    assert set(old_pinned) == {f'RoguelikeMode_P.{ext}' for ext in ('pak', 'ucas', 'utoc')}
    assert all(len(h) == 64 for h in old_pinned.values())

    # 19d. sp_source unpacks pack.py's archive into build/sp-assets (a real 7-Zip, where one is installed).
    if not shutil.which(install.SEVENZIP):
        print(f'install_test: --sp-assets with an archive not tested: no 7-Zip at {install.SEVENZIP}')
    else:
        archive, unpacked = tmp / 'sp.7z', install.SP_UNPACKED
        install.SP_UNPACKED = tmp / 'unpacked'
        try:
            subprocess.run([install.SEVENZIP, 'a', '-t7z', str(archive), 'SB'], cwd=spsrc, check=True,
                           capture_output=True)
            assert install.sp_source(archive) == install.SP_UNPACKED
            assert set(install.sp_files(install.SP_UNPACKED)) == {*no_tables, install.SP_STAMP}
            (install.SP_UNPACKED / 'SB/left.txt').write_bytes(b'x')  # An earlier unpack's file goes first.
            install.sp_source(archive)
            assert not (install.SP_UNPACKED / 'SB/left.txt').exists()
            (tmp / 'bad.7z').write_bytes(b'not 7z')
            assert run(install.sp_source, tmp / 'bad.7z')[0].startswith(f'7-Zip could not unpack {tmp / "bad.7z"}')
        finally: install.SP_UNPACKED = unpacked

    # 20. --ue4ss writes SBO's UE4SS package (tools/ue4ss.py) into SB/Binaries/Win64 over a 1.3 install. It first
    # backs up each file it replaces or removes. The signature scripts the package lacks (FText_Constructor.lua,
    # another build's) and the 1.3 package's Changelog.md go. The player's ConsoleEnablerMod gives way to the
    # package's: its old main.lua is in the backup. The player's mods.txt, other mods, StellarBladeOnline, the .example
    # files, the log, the usmap and the game stay.
    win64 = tmp / 'game3/SB/Binaries/Win64'
    old13 = {'dwmapi.dll': b'proxy 1.3', 'ue4ss/UE4SS.dll': b'ue4ss 3.0.1', 'ue4ss/UE4SS-settings.ini': b'settings 1.3',
             'ue4ss/MemberVariableLayout.ini': b'layout 1.3', 'ue4ss/VTableLayout.ini': b'vtables 1.3',
             'ue4ss/Changelog.md': b'rc1', 'ue4ss/UE4SS_Signatures/FText_Constructor.lua': b'ftext',
             'ue4ss/UE4SS_Signatures/GNatives.lua': b'gnatives 1.3',
             'ue4ss/Mods/Keybinds/Scripts/main.lua': b'keys 1.3',
             'ue4ss/Mods/ConsoleEnablerMod/Scripts/main.lua': b'console 1.3'}
    kept = {'ue4ss/Mods/mods.txt': b'ConsoleEnablerMod : 1\r\nKeybinds : 1\r\n',
            'ue4ss/Mods/OtherMod/Scripts/main.lua': b'other', 'ue4ss/Mods/StellarBladeOnline/enabled.txt': b'',
            'ue4ss/UE4SS_Signatures/GUObjectArray.lua.example': b'example', 'ue4ss/UE4SS.log': b'log',
            'ue4ss/SB-4.26.2-0+++UE4+Release-4.26-08a0733.usmap': b'usmap', 'SB-Win64-Shipping.exe': b'game'}
    put(win64, {**old13, **kept})
    ue4ss_files = {'dwmapi.dll': b'proxy 4', 'ue4ss/UE4SS.dll': b'ue4ss 4', 'ue4ss/LICENSE': b'MIT',
                   'ue4ss/UE4SS-settings.ini': b'sbo settings', 'ue4ss/MemberVariableLayout.ini': b'sbo layout',
                   'ue4ss/VTableLayout.ini': b'vtables', 'ue4ss/UE4SS_Signatures/GNatives.lua': b'gnatives',
                   'ue4ss/UE4SS_Signatures/GUObjectArray.lua': b'guobjectarray',
                   'ue4ss/Mods/mods.txt': b'Keybinds : 1\r\n', 'ue4ss/Mods/Keybinds/Scripts/main.lua': b'keys 4',
                   'ue4ss/Mods/ConsoleEnablerMod/Scripts/main.lua': b'console 4',
                   'ue4ss/Mods/ConsoleEnablerMod/enabled.txt': b''}
    gone = [win64 / 'ue4ss/Changelog.md', win64 / 'ue4ss/UE4SS_Signatures/FText_Constructor.lua']
    before = tree()
    assert run(install.install_ue4ss, win64, ue4ss_files, True) == (
        None, 'Dry run: would back up 10 UE4SS files first\n' + ''.join(f'Dry run: would remove {p}\n' for p in gone)
        + f'Dry run: would install 11 UE4SS files into {win64}\n') and tree() == before
    install.running_game = lambda: True
    assert run(install.install_ue4ss, win64, ue4ss_files, False) == (CLOSE, '') and tree() == before
    install.running_game = lambda: False
    old = set(backups())
    code, out = run(install.install_ue4ss, win64, ue4ss_files, False)
    new, = set(backups()) - old
    assert code is None and out == (f'Backed up 10 files into {new / "Win64"}\n'
                                    + ''.join(f'Removing {p}\n' for p in gone)
                                    + f'Installed 11 UE4SS files into {win64}\n'), out
    assert files_of(new / 'Win64') == old13
    assert files_of(win64) == {**kept, **{r: d for r, d in ue4ss_files.items() if r != 'ue4ss/Mods/mods.txt'}}
    # A game folder without UE4SS gets the whole package with its mods.txt. Nothing is backed up.
    win64b = tmp / 'game4/SB/Binaries/Win64'
    win64b.mkdir(parents=True)
    old = set(backups())
    assert run(install.install_ue4ss, win64b, ue4ss_files, False) == (
        None, f'Installed 12 UE4SS files into {win64b}\n')
    assert files_of(win64b) == ue4ss_files and set(backups()) == old
    # python3 -I leaves the script's folder out of sys.path, as the gate runs install.py. install.py adds that folder
    # itself, so it still finds tools/ue4ss.py.
    done = subprocess.run([sys.executable, '-I', install.__file__, '--help'], capture_output=True, text=True,
                          timeout=60)
    assert done.returncode == 0 and '--ue4ss' in done.stdout, (done.returncode, done.stderr)

    # 21. main with --ue4ss: never with --zip or --uninstall. A game folder without the executable, an executable with
    # no build set in ue4ss/builds/, a missing UE4SS.dll build, a UE4SS.dll of other bytes and a cached release zip of
    # other bytes each stop it before the tests. Then its dry run and its install each say the mod's lines, then the
    # UE4SS lines. A Win64 folder without UE4SS is enough.
    def header(stamp, size):
        """The first 0x100 bytes of a 64-bit PE file with this TimeDateStamp and SizeOfImage."""
        head = bytearray(0x100)
        head[:2], head[0x3c:0x40], head[0x80:0x84] = b'MZ', (0x80).to_bytes(4, 'little'), b'PE\0\0'
        head[0x88:0x8c], head[0x98:0x9a] = stamp.to_bytes(4, 'little'), (0x20b).to_bytes(2, 'little')
        head[0xd0:0xd4] = size.to_bytes(4, 'little')
        return bytes(head)

    def with_ue4ss(*extra):
        return run(install.main, ['--ue4ss', *extra, '--game', str(tmp / 'game5')])

    win64c = tmp / 'game5/SB/Binaries/Win64'
    target5, exe = win64c / 'ue4ss/Mods/StellarBladeOnline', win64c / 'SB-Win64-Shipping.exe'
    for other in ('--zip', '--uninstall'):
        code, out = with_ue4ss(other)
        assert code == 2 and 'argument --ue4ss: not allowed with --zip or --uninstall' in out, (code, out)
    saved = (install.subprocess, install.sanitizers, install.version, install.package, install.ue4ss.CACHE,
             install.ue4ss.DLL, install.ue4ss.DLL_SHA256)
    install.subprocess = types.SimpleNamespace(run=tests_ran)
    try:
        code, out = with_ue4ss()
        assert code.startswith(f'Cannot read {exe}: ') and out == '', (code, out)
        win64c.mkdir(parents=True)
        exe.write_bytes(header(0x6ad8eff1, 0x15fa3001))
        builds = ', '.join(sorted(p.name for p in install.ue4ss.BUILDS.iterdir()))
        assert with_ue4ss() == (f'SBO has no UE4SS files for this Stellar Blade build (6ad8eff1-15fa3001), only for '
                                f'{builds}. SBO waits for an update. Nothing was written.', '')
        exe.write_bytes(header(0x6ad8eff1, 0x15fa3000))  # Build 26123051's, as check_build() pins it.
        install.ue4ss.DLL = tmp / 'ue4ss-build/UE4SS.dll'
        code, out = with_ue4ss()
        assert code.startswith(f'Cannot read {install.ue4ss.DLL}: ') and code.endswith(
            '. Build it with python3 tools/ue4ss_build.py. Nothing was written.') and out == '', (code, out)
        put(install.ue4ss.DLL.parent, {'UE4SS.dll': b'other bytes'})
        assert with_ue4ss() == (f"{install.ue4ss.DLL} is not SBO's build of UE4SS.dll (SHA-256 "
                                f'{hashlib.sha256(b"other bytes").hexdigest()}, expected '
                                f'{install.ue4ss.DLL_SHA256}): refused. Nothing was written.', '')
        put(install.ue4ss.DLL.parent, {'UE4SS.dll': b'sbo ue4ss'})
        install.ue4ss.DLL_SHA256 = hashlib.sha256(b'sbo ue4ss').hexdigest()
        install.ue4ss.CACHE = tmp / 'cache/UE4SS_v4.0.0.zip'
        put(install.ue4ss.CACHE.parent, {install.ue4ss.CACHE.name: b'not the release'})
        assert with_ue4ss() == (f'{install.ue4ss.CACHE} is not the UE4SS v4.0.0 release zip (SHA-256 '
                                f'{hashlib.sha256(b"not the release").hexdigest()}, expected {install.ue4ss.SHA256}): '
                                'refused', '')
        assert sorted(p.relative_to(tmp / 'game5').as_posix() for p in (tmp / 'game5').rglob('*')) == [
            'SB', 'SB/Binaries', 'SB/Binaries/Win64', 'SB/Binaries/Win64/SB-Win64-Shipping.exe']
        install.subprocess = types.SimpleNamespace(run=lambda *args, **kwargs: None, DEVNULL=None)
        install.sanitizers, install.version = (lambda: []), (lambda: 'v')
        install.package = lambda ver, dll, local: {'enabled.txt': b''}
        packaged = []
        real_package, install.ue4ss.package = install.ue4ss.package, lambda path: packaged.append(path) or ue4ss_files
        try:
            assert with_ue4ss('--dry-run') == (None, f'Version: v\nDry run: would install 1 files into {target5}\n'
                                                     f'Dry run: would install 12 UE4SS files into {win64c}\n')
            assert sorted(p.name for p in win64c.iterdir()) == ['SB-Win64-Shipping.exe']
            assert with_ue4ss() == (None, f'Version: v\nInstalled 1 files into {target5}\n'
                                          f'Installed 12 UE4SS files into {win64c}\n')
        finally: install.ue4ss.package = real_package
        assert packaged == [exe, exe], packaged
    finally:
        (install.subprocess, install.sanitizers, install.version, install.package, install.ue4ss.CACHE,
         install.ue4ss.DLL, install.ue4ss.DLL_SHA256) = saved
    assert files_of(win64c) == {**ue4ss_files, 'SB-Win64-Shipping.exe': header(0x6ad8eff1, 0x15fa3000),
                                'ue4ss/Mods/StellarBladeOnline/enabled.txt': b'',
                                f'ue4ss/Mods/StellarBladeOnline/{install.MANIFEST}': b'enabled.txt\n'}

    # 22. --auth-local: never with --zip, refused before the tests. It configures build/windows-auth-local with
    # -DSBO_AUTH_LOCAL=ON and says so; every other run configures build/windows with OFF. Each run builds the native
    # endpoint test twice: as it is, then with -DSBO_AUTH_LOCAL under a name that ends in _SBO_AUTH_LOCAL. package()
    # gets local only with --auth-local: every other run refuses a DLL of the local test build (part 11).
    saved = install.subprocess, install.sanitizers, install.version, install.package
    install.subprocess = types.SimpleNamespace(run=tests_ran)
    try:
        code, out = run(install.main, ['--auth-local', '--zip', '--game', str(game2)])
        assert code == 2 and ('argument --auth-local: not allowed with --zip: a release never carries the local '
                              'sign-in') in out, (code, out)
        calls = []
        install.subprocess = types.SimpleNamespace(run=lambda argv, **kwargs: calls.append([str(a) for a in argv]),
                                                   DEVNULL=None)
        install.sanitizers, install.version = (lambda: []), (lambda: 'v')
        locals_ = []
        install.package = lambda ver, dll, local: locals_.append(local) or {'enabled.txt': b''}
        endpoint = install.ROOT / 'tests/native/online/auth/endpoint_test.cpp'
        for extra, folder, value in (([], 'build/windows', 'OFF'),
                                     (['--auth-local'], 'build/windows-auth-local', 'ON')):
            calls.clear()
            locals_.clear()
            code, out = run(install.main, [*extra, '--dry-run', '--game', str(game2)])
            assert code is None and out.startswith('Version: v\n'), (code, out)
            assert locals_ == [bool(extra)], locals_  # package() checks the DLL unless --auth-local.
            said = 'Local test build: the SBO sign-in goes to http://127.0.0.1:8787\n' in out
            assert said == bool(extra), out
            configure = [c for c in calls if c[:2] == ['cmake', '-S']]
            assert len(configure) == 1 and configure[0][configure[0].index('-B') + 1] == str(install.ROOT / folder)
            assert [a for a in configure[0] if 'AUTH_LOCAL' in a] == [f'-DSBO_AUTH_LOCAL={value}'], configure
            built = [c for c in calls if c[0] == install.CXX and '-o' in c and Path(c[c.index('-o') - 1]) == endpoint]
            assert sorted(('-DSBO_AUTH_LOCAL' in c, c[-1].endswith('_SBO_AUTH_LOCAL')) for c in built) == [
                (False, False), (True, True)], built
    finally: install.subprocess, install.sanitizers, install.version, install.package = saved

    # 22b. --build-copy DIR: the build's files in the zip's layout, Scripts/version.lua with the version the DLL gets
    # (-DSBO_VERSION), sbo-files.txt, the --pak files at their game paths. Refused with --zip or --uninstall, inside
    # the game folder and into a folder that holds a file. Written with --dry-run too, never into the game folder.
    repo, copy = tmp / 'copy-checkout', tmp / 'build-copy'
    for rel, data in (('mod/StellarBladeOnline/Scripts/main.lua', b'main'), ('build/windows/StellarBladeOnline.dll',
                                                                             b'dll')):
        (repo / rel).parent.mkdir(parents=True, exist_ok=True)
        (repo / rel).write_bytes(data)
    (repo / 'assets/manifest.json').parent.mkdir(parents=True, exist_ok=True)
    (repo / 'assets/manifest.json').write_text('{}')  # No assets/sbo file ships in this checkout.
    saved = (install.subprocess, install.sanitizers, install.version, install.ROOT, install.ASSETS,
             install.ASSETS_MANIFEST)
    try:
        for bad in ('--zip', '--uninstall'):
            code, out = run(install.main, ['--build-copy', str(copy), bad, '--game', str(game2)])
            assert code == 2 and 'argument --build-copy: not allowed with --zip or --uninstall' in out, (code, out)
        code, out = run(install.main, ['--build-copy', str(game2 / 'copy'), '--dry-run', '--game', str(game2)])
        assert code == 2 and 'argument --build-copy: DIR is inside the game folder' in out, (code, out)
        calls = []
        install.subprocess = types.SimpleNamespace(run=lambda argv, **kwargs: calls.append([str(a) for a in argv]),
                                                   DEVNULL=None)
        install.sanitizers, install.version, install.ROOT = (lambda: []), (lambda: 'v0.12.1-3-gabc'), repo
        install.ASSETS, install.ASSETS_MANIFEST = repo / 'assets', repo / 'assets/manifest.json'
        code, out = run(install.main, ['--build-copy', str(copy), '--pak', str(src), '--dry-run', '--game',
                                       str(game2)])
        assert code is None and f'Wrote the build copy of 4 files and 3 paks into {copy}\n' in out, (code, out)
        assert [a for a in calls if a[:2] == ['cmake', '-S']][0].count('-DSBO_VERSION=v0.12.1-3-gabc') == 1
        mod = copy / install.ZIP_DIR
        assert (mod / 'Scripts/version.lua').read_bytes() == b"return 'v0.12.1-3-gabc'\n"
        assert (mod / 'StellarBladeOnline.dll').read_bytes() == b'dll' and (mod / 'Scripts/main.lua').read_bytes() == b'main'
        assert (mod / install.FILE_LIST).read_text().splitlines() == ['Scripts/main.lua', 'Scripts/version.lua',
                                                                     'StellarBladeOnline.dll']
        assert files_of(copy / 'SB/Content/Paks/~mods') == pak2
        code, out = run(install.main, ['--build-copy', str(copy), '--dry-run', '--game', str(game2)])
        assert code == f'{copy} is not an empty folder: --build-copy writes a new one', (code, out)
    finally:
        install.subprocess, install.sanitizers, install.version, install.ROOT, install.ASSETS, \
            install.ASSETS_MANIFEST = saved

# 13. CHANGELOG.md: features and fixes from the commit subjects, newest first; other types and empty sections left out.
# The subjects are those after the last GPL-3.0 commit: none of 0.9.0's history.
head = '# Stellar Blade Online v1\n\nBuilt from the commit of 2025-10-09; generated from the commits after 0.9.0.\n'
assert install.changelog('v1', 1760000000, ['feat: a', 'feat(native)!: b', 'fix: c', 'docs: d', 'test: e']) == (
    f'{head}\n## Features\n- a\n- native: b (breaking)\n\n## Fixes\n- c\n')
assert install.changelog('v1', 1760000000, ['docs: d', 'fix(tools): c']) == f'{head}\n## Fixes\n- tools: c\n'
install.git('merge-base', '--is-ancestor', install.LAST_GPL, 'HEAD')  # Fails when the range would not start there.
assert install.subjects() and 'chore(main): release 0.9.0' not in install.subjects()

# 14. The dry run's tests run side by side. Each one's output is written in the tests' own order, whatever the order
# they end in. The first failure writes its output, names its command and stops the run: no later test starts.
def wrote(text, wait=0):
    def task():
        time.sleep(wait)
        return text
    return task


def fails():
    raise install.Failed('lua5.4 x_test.lua', 3, b'boom\n')


assert run(install.side_by_side, [wrote(b'a\n', 0.2), wrote(b'b\n'), wrote(b'c\n', 0.1)], 3) == (None, 'a\nb\nc\n')
started = []
assert run(install.side_by_side, [wrote(b'a\n'), fails, lambda: started.append(1) or b'late\n'], 1) == (
    'Failed (exit code 3): lua5.4 x_test.lua', 'a\nboom\n') and not started
assert install.JOBS >= 1

# 14b. Each Lua test runs with its address space capped at LUA_MEMORY. One that asks for more stops with "not enough
# memory" and fails the run before the other steps, never filling the PC's RAM (issue #192: one grew to 25 GB). Here
# the cap is 64 MB and the test asks for 256 MB. Without prlimit (Windows) the Lua tests still run with no cap.
with tempfile.TemporaryDirectory() as tmp:
    repo, game = Path(tmp) / 'repo', Path(tmp) / 'game'
    (game / 'SB/Binaries/Win64/ue4ss/Mods').mkdir(parents=True)
    grow = repo / 'tests/lua/grow_test.lua'
    grow.parent.mkdir(parents=True)
    grow.write_text("local s = string.rep('x', 256 << 20)\nerror('256 MB allocated: no cap')\n")
    saved = install.ROOT, install.LUA_MEMORY, install.shutil
    install.ROOT, install.LUA_MEMORY = repo, 64 << 20
    try:
        if shutil.which('prlimit'):
            code, out = run(install.main, ['--dry-run', '--game', str(game)])
            assert str(code).startswith('Failed (exit code 1): '), code
            assert str(code).endswith(' tests/lua/grow_test.lua'), code
            assert 'not enough memory' in out and 'no cap' not in out, out
        else:
            print('install_test: 14b (the Lua memory cap) not tested: no prlimit here')
        install.shutil = types.SimpleNamespace(which=lambda name: None if name == 'prlimit' else shutil.which(name))
        code, out = run(install.main, ['--dry-run', '--game', str(game)])
        lua = shutil.which('lua5.4') or 'lua5.4'
        assert code == f'Failed (exit code 1): {lua} {Path("tests/lua/grow_test.lua")}', code
        assert 'no cap' in out, out
    finally: install.ROOT, install.LUA_MEMORY, install.shutil = saved

# 15. A native test is built again only when its source, a file it includes, the flags or the compiler changed, and
# it is run every time. When the compiler cannot list what it includes, it is built every time.
with tempfile.TemporaryDirectory() as tmp:
    repo = Path(tmp)
    test, header = repo / 'tests/native/ui/a_test.cpp', repo / 'native/src/h.h'
    for path in (test, header, repo / 'build/host/x'):
        path.parent.mkdir(parents=True)
    test.write_text('#include "h.h"\nint main() {}\n')
    header.write_text('// 1\n')
    exe, built, lists = repo / 'build/host/ui_a_test', [], [0]

    def fake_run(argv, **kwargs):
        if '-MM' in argv:
            return types.SimpleNamespace(returncode=lists[0], stdout=f'a.o: {test} \\\n {header}\n'.encode())
        if '-o' in argv:
            built.append(argv)
            exe.write_bytes(b'built')
        return types.SimpleNamespace(returncode=0, stdout=b'ran\n' if argv == [str(exe)] else b'', stderr=b'')

    saved = install.subprocess, install.ROOT
    install.subprocess, install.ROOT = types.SimpleNamespace(run=fake_run), repo
    try:
        assert install.native_test(test, [], 'c++ 1') == b'ran\n' and len(built) == 1
        assert install.native_test(test, [], 'c++ 1') == b'ran\n' and len(built) == 1, 'Kept: run, not built'
        header.write_text('// 2\n')
        assert install.native_test(test, [], 'c++ 1') == b'ran\n' and len(built) == 2, 'An included file changed'
        assert install.native_test(test, ['-g'], 'c++ 1') == b'ran\n' and len(built) == 3, 'The flags changed'
        assert install.native_test(test, ['-g'], 'c++ 2') == b'ran\n' and len(built) == 4, 'The compiler changed'
        assert install.native_test(test, ['-g'], 'c++ 2') == b'ran\n' and len(built) == 4
        exe.unlink()
        assert install.native_test(test, ['-g'], 'c++ 2') == b'ran\n' and len(built) == 5, 'The built test is gone'
        lists[0] = 1
        assert install.native_test(test, ['-g'], 'c++ 2') == b'ran\n' and len(built) == 6, 'No list: built again'
        assert install.native_test(test, ['-g'], 'c++ 2') == b'ran\n' and len(built) == 7
    finally: install.subprocess, install.ROOT = saved

# The rename to SBO: mods.txt's old line renamed (its value, a BOM and CRLF kept) or dropped beside a new one.
assert install.renamed_line('A : 1\r\nStellarCoop : 0\r\n') == 'A : 1\r\nStellarBladeOnline : 0\r\n'
assert install.renamed_line('\ufeffStellarCoop : 1\n') == '\ufeffStellarBladeOnline : 1\n'
assert install.renamed_line('StellarCoop : 1\nStellarBladeOnline : 1\n') == 'StellarBladeOnline : 1\n'
assert install.renamed_line('StellarCoopX : 1\nB : 1\n') is None and install.renamed_line('') is None

# An install beside an SBO older than the rename: the old folder's player files copied where missing (its shipped
# files, its manifest and its logs not), the whole folder backed up then removed, mods.txt backed up and renamed. The
# dry run changes nothing. A link in its place is left alone.
with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    install.BACKUPS = tmp / 'backups'
    mods = tmp / 'Mods'
    target, old = mods / 'StellarBladeOnline', mods / 'StellarCoop'
    shipped = {'enabled.txt': b'', 'Scripts/main.lua': b'old main', 'StellarCoop.dll': b'old dll'}
    player = {'coop-settings.txt': b'send_rate=20\n', 'coop-blocked.txt': b'7656\n', 'closet-thumbs/fit/a.png': b'png',
              'closet-index.txt': b'index'}
    for rel, data in {**shipped, **player, 'coop-link.log': b'log', install.MANIFEST: ''.join(
            f'{rel}\n' for rel in shipped).encode()}.items():
        (old / rel).parent.mkdir(parents=True, exist_ok=True)
        (old / rel).write_bytes(data)
    target.mkdir()
    (target / 'coop-blocked.txt').write_bytes(b'newer\n')  # Already here: never overwritten.
    (mods / 'mods.txt').write_bytes(b'BPModLoaderMod : 1\r\nStellarCoop : 1\r\n')
    assert install.old_files(old) == sorted(player)
    before = {p.relative_to(tmp).as_posix(): p.read_bytes() for p in tmp.rglob('*') if p.is_file()}
    code, out = run(install.move_old, target, True)
    assert code is None and out == (f'Dry run: would copy 3 player files of {old} into {target}, back up 9 files into '
                                    f'{install.BACKUPS} and remove {old}\nDry run: would rename the StellarCoop line '
                                    f'of {mods / "mods.txt"} to StellarBladeOnline\n'), out
    assert {p.relative_to(tmp).as_posix(): p.read_bytes() for p in tmp.rglob('*') if p.is_file()} == before
    code, out = run(install.move_old, target, False)
    assert code is None and not old.exists(), out
    assert (target / 'coop-settings.txt').read_bytes() == b'send_rate=20\n'
    assert (target / 'coop-blocked.txt').read_bytes() == b'newer\n'
    assert (target / 'closet-thumbs/fit/a.png').read_bytes() == b'png' and not (target / 'coop-link.log').exists()
    assert not (target / 'StellarCoop.dll').exists() and not (target / install.MANIFEST).exists()
    assert (mods / 'mods.txt').read_bytes() == b'BPModLoaderMod : 1\r\nStellarBladeOnline : 1\r\n'
    saved = sorted(install.BACKUPS.iterdir())
    assert len(saved) == 2 and (saved[0] / 'StellarCoop/coop-link.log').read_bytes() == b'log', saved
    assert (saved[1] / 'Mods/mods.txt').read_bytes() == b'BPModLoaderMod : 1\r\nStellarCoop : 1\r\n'
    assert run(install.move_old, target, False) == (None, ''), 'Nothing old left: nothing done'
    if link(old, target, 'the old folder as a link'):
        code, out = run(install.move_old, target, False)
        assert out == f'{old} is a link, left alone: remove it by hand, UE4SS would load both\n' and old.is_symlink()

print('install_test: ok')
