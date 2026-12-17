#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/contained.py save, contain, restore and the allowlist on a fake game folder in a temporary directory.
Run: python3 tests/tools/contained_test.py"""
import contextlib
import io
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools'))
import contained  # noqa: E402

contained.running_game = lambda: False  # The real check would fail this test while Stellar Blade runs.
MODS_TXT = ('CheatManagerEnablerMod : 1\nActorDumperMod : 0\nConsoleCommandsMod : 1\nConsoleEnablerMod : 1\n'
            'LineTraceMod : 1\nBPML_GenericFunctions : 1\nBPModLoaderMod : 1\nCNSToggle : 1\nStellarBladeOnline : 1\n'
            'UltraViolenceBlood : 1\nStellarPoseStudio : 0\n\n; Built-in keybinds, do not move up!\nKeybinds : 1\n')
MODS_JSON = json.dumps([{'mod_name': 'CNSToggle', 'mod_enabled': True},
                        {'mod_name': 'StellarBladeOnline', 'mod_enabled': True},
                        {'mod_name': 'Keybinds', 'mod_enabled': True}], indent=4)


def run(*argv):
    """(exit code, stdout + stderr) of contained with these arguments."""
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        try:
            code = contained.main([str(a) for a in argv])
        except SystemExit as stop:
            code = stop.code
    return code, out.getvalue()


def tree(root):
    """{relative path: bytes} of every file under root."""
    return {p.relative_to(root).as_posix(): p.read_bytes() for p in sorted(root.rglob('*')) if p.is_file()}


def make(game):
    paks, logic, mods = (game / 'SB/Content/Paks/~mods', game / 'SB/Content/Paks/LogicMods',
                         game / contained.MODS)
    files = {
        paks / 'zSBO_Online.pak': b'sbo', paks / 'zMXIII_P.utoc': b'mx', paks / 'SBORealm/zSBO_Realm_P.pak': b'realm',
        paks / 'SurvivalProtocolMusic/a.pak': b'sp', paks / 'vortex.deployment.stellarblade-uesortablepak.json': b'{}',
        paks / 'AAN-(REQUIRED)XXTB Core Files/x.pak': b'xxtb',
        paks / 'AAN-(REQUIRED)XXTB Core Files/__folder_managed_by_vortex': b'',
        paks / 'ABE-1. Base Assets and CNS/b.pak': b'cns', paks / 'CustomNanosuitSystem/c.pak': b'cns core',
        paks / 'UltraViolence/u.pak': b'uv', paks / 'loose_P.pak': b'loose',
        logic / 'Photo_P.pak': b'photo', logic / 'vortex.deployment.stellarblade-logicmods.json': b'{}',
        mods / 'mods.txt': MODS_TXT.encode(), mods / 'mods.json': MODS_JSON.encode(),
        mods / 'StellarBladeOnline/enabled.txt': b'', mods / 'Keybinds/enabled.txt': b'',
        mods / 'CNSToggle/enabled.txt': b'', mods / 'UltraViolenceBlood/enabled.txt': b'',
        mods / 'UltraViolenceBlood/Scripts/main.lua': b'-- uv',
        game / 'SB/Binaries/Win64/d3d12.dll.off': b'proxy', game / 'SB/Config/Engine.ini': b'[SystemSettings]\n',
    }
    for path, data in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


with tempfile.TemporaryDirectory() as tmp:
    game = Path(tmp) / 'StellarBlade'
    make(game)
    paks, mods, parked = game / 'SB/Content/Paks/~mods', game / contained.MODS, game / contained.PARKED

    # 0. Park: the normal setup runs without SBO. Its and SP's paks and its enabled.txt go into SBO-parked; the mod
    # lists turn it off. Vortex's files and the other mods stay.
    code, out = run('--game', game, '--park', '--dry-run')
    assert 'Dry run: would park SB/Content/Paks/~mods/zSBO_Online.pak' in out and not parked.exists(), out
    contained.park(game)
    assert sorted(p.name for p in (parked / 'SB/Content/Paks/~mods').iterdir()) == [
        'SBORealm', 'SurvivalProtocolMusic', 'zMXIII_P.utoc', 'zSBO_Online.pak']
    assert (parked / contained.MODS / 'StellarBladeOnline/enabled.txt').is_file()
    assert not (mods / 'StellarBladeOnline/enabled.txt').exists() and (paks / 'UltraViolence/u.pak').is_file()
    assert (paks / 'vortex.deployment.stellarblade-uesortablepak.json').is_file()
    NORMAL = (mods / 'mods.txt').read_text()
    assert NORMAL == MODS_TXT.replace('StellarBladeOnline : 1', 'StellarBladeOnline : 0'), NORMAL
    assert [m['mod_enabled'] for m in json.loads((mods / 'mods.json').read_text())] == [True, False, True]
    before = tree(game)

    # 1. A dry run prints every move and changes nothing.
    code, out = run('--game', game, '--dry-run')
    assert code is None and tree(game) == before, out
    assert 'Dry run: would move SB/Content/Paks/~mods/UltraViolence' in out, out
    assert 'Dry run: would move SB/Content/Paks/LogicMods/Photo_P.pak' in out, out
    assert f'Dry run: would move {contained.MODS}/UltraViolenceBlood/enabled.txt' in out, out
    assert 'UltraViolenceBlood : 1  ->  UltraViolenceBlood : 0' in out, out
    assert not [line for line in out.splitlines() if 'would move' in line and ('zSBO' in line or 'SBORealm' in line
                or 'vortex.deployment' in line)], out
    assert 'Dry run: would unpark SBO-parked/SB/Content/Paks/~mods/zSBO_Online.pak' in out, out

    # 2. Contain: SBO comes out of SBO-parked; only SBO's paks, Vortex's files and the allowlist stay; only SBO, the built-ins and --keep-mod stay on.
    moves = contained.contain(game, keep=['*CNS*', 'CustomNanosuitSystem'], keep_mods=['CNSToggle'])
    left = sorted(p.name for p in paks.iterdir())
    assert left == ['ABE-1. Base Assets and CNS', 'CustomNanosuitSystem', 'SBORealm', 'SurvivalProtocolMusic',
                    'vortex.deployment.stellarblade-uesortablepak.json', 'zMXIII_P.utoc', 'zSBO_Online.pak'], left
    stash = game / contained.STATE / 'stash'
    assert (stash / 'SB/Content/Paks/~mods/AAN-(REQUIRED)XXTB Core Files/x.pak').read_bytes() == b'xxtb'
    assert (stash / 'SB/Content/Paks/~mods/AAN-(REQUIRED)XXTB Core Files/__folder_managed_by_vortex').is_file()
    assert sorted(p.name for p in (game / 'SB/Content/Paks/LogicMods').iterdir()) == [
        'vortex.deployment.stellarblade-logicmods.json']
    assert not (mods / 'UltraViolenceBlood/enabled.txt').exists()
    assert (mods / 'UltraViolenceBlood/Scripts/main.lua').is_file()  # Only the enabled.txt moves.
    assert (mods / 'CNSToggle/enabled.txt').is_file() and (mods / 'StellarBladeOnline/enabled.txt').is_file()
    text = (mods / 'mods.txt').read_text()
    assert 'UltraViolenceBlood : 0' in text and 'CNSToggle : 1' in text and 'StellarBladeOnline : 1' in text, text
    assert 'ConsoleEnablerMod : 1' in text and text.endswith('; Built-in keybinds, do not move up!\nKeybinds : 1\n')
    assert (game / contained.STATE / 'saved/mods.txt').read_text() == NORMAL
    assert all(mod['mod_enabled'] for mod in json.loads((mods / 'mods.json').read_text()))
    # The game folder's extras are never touched.
    for rel in ('SB/Binaries/Win64/d3d12.dll.off', 'SB/Config/Engine.ini'): assert tree(game)[rel] == before[rel]

    # 3. A second contained run refuses until a restore.
    code, out = run('--game', game, '--dry-run')
    assert code and 'run --restore first' in code, (code, out)

    # 4. Restore puts back every file byte for byte, parks SBO again and removes SBO-contained.
    code, out = run('--game', game, '--restore', '--dry-run')
    assert 'Dry run: would move back' in out and (game / contained.STATE).is_dir(), out
    assert contained.restore(game) is True
    assert tree(game) == before and not (game / contained.STATE).exists()
    assert 'Nothing to restore' in run('--game', game, '--restore')[1]

    # 5. Without an allowlist the CNS paks move too, and CNSToggle goes off.
    contained.contain(game)
    assert not (paks / 'ABE-1. Base Assets and CNS').exists() and not (mods / 'CNSToggle/enabled.txt').exists()
    assert 'CNSToggle : 0' in (mods / 'mods.txt').read_text()
    assert [m['mod_enabled'] for m in json.loads((mods / 'mods.json').read_text())] == [False, True, True]

    # 6. Restore never overwrites: Vortex deployed an entry again and changed mods.txt meanwhile. That entry and its
    # stashed copy both stay; the changed mods.txt is kept aside; everything else goes back.
    (paks / 'UltraViolence').mkdir()
    (paks / 'UltraViolence/u.pak').write_bytes(b'uv again')
    (mods / 'mods.txt').write_text('Vortex : 1\n')
    assert contained.restore(game) is False
    state = game / contained.STATE
    assert (paks / 'UltraViolence/u.pak').read_bytes() == b'uv again'
    assert (state / 'stash/SB/Content/Paks/~mods/UltraViolence/u.pak').read_bytes() == b'uv'
    assert (state / 'changed/mods.txt').read_text() == 'Vortex : 1\n'
    assert (mods / 'mods.txt').read_text() == NORMAL and (paks / 'loose_P.pak').read_bytes() == b'loose'
    assert not (state / 'state.json').exists() and list(state.glob('state.restored-*.json'))
    after = tree(game)
    assert {rel: data for rel, data in after.items() if not rel.startswith(contained.STATE)} == {
        **before, 'SB/Content/Paks/~mods/UltraViolence/u.pak': b'uv again'}

    # 7. A run that stopped halfway (only the first move done) restores too.
    import shutil
    shutil.rmtree(state)
    (paks / 'UltraViolence/u.pak').write_bytes(b'uv')
    real_replace, calls = contained.os.replace, []

    def stop_after_first(source, dest):
        calls.append(source)
        if len(calls) == 3: raise OSError('stopped')  # state.json, then the first entry, then the stop.
        real_replace(source, dest)

    contained.os.replace = stop_after_first
    try:
        contained.contain(game)
    except OSError:
        pass
    contained.os.replace = real_replace
    assert contained.restore(game) is True and tree(game) == before

    # 8. A newer install put SBO in place again: the contained run uses it and drops the older parked copy; the
    # restore parks the new one.
    (paks / 'zSBO_Online.pak').write_bytes(b'sbo new')
    contained.contain(game)
    assert (paks / 'zSBO_Online.pak').read_bytes() == b'sbo new'
    assert not (parked / 'SB/Content/Paks/~mods/zSBO_Online.pak').exists()
    assert contained.restore(game) is True
    assert tree(game) == {**before, f'{contained.PARKED}/SB/Content/Paks/~mods/zSBO_Online.pak': b'sbo new'}
    (parked / 'SB/Content/Paks/~mods/zSBO_Online.pak').write_bytes(b'sbo')

    # 9. Launch waits for the game to start and exit; one that never starts gives up after STARTS_WITHIN.
    # A game process that is gone for a moment, then back (seen 2026-12-16), does not end the run.
    states = iter([False, True, True, False, False, True, True] + [False] * 6)
    opened, left = [], []
    contained.running_game = lambda: next(states)
    assert contained.launch_and_wait(opened.append, lambda s: None) is True and opened == [contained.LAUNCH]
    assert list(states) == [], 'the run ended at the first gap'
    contained.running_game = lambda: False
    assert contained.launch_and_wait(opened.append, lambda s: None) is False

    # 10. Nothing changes while the game runs.
    contained.running_game = lambda: True
    code, out = run('--game', game)
    assert code == contained.install.CLOSE_GAME and tree(game) == before, out

    # 11. Without a window (pythonw), the output goes to the log and a stop shows a message box.
    shown, log, real = [], Path(tmp) / 'launcher.log', (sys.stdout, sys.stderr)
    contained.windowless(['--game', str(game)], log, shown.append)
    sys.stdout, sys.stderr = real
    assert len(shown) == 1 and shown[0].startswith(contained.install.CLOSE_GAME), shown
    contained.running_game = lambda: False
    contained.windowless(['--game', str(game), '--dry-run'], log, shown.append)
    sys.stdout, sys.stderr = real
    assert len(shown) == 1 and 'Dry run: would move' in log.read_text(encoding='utf-8')

print('contained_test: ok')
