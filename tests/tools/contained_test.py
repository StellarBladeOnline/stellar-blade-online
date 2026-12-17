#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/contained.py save, contain, restore and the allowlist on a fake game folder in a temporary directory. It
never opens steam:// and never reads the real game folder: every run gives --game, the launch is a stand-in.
Run: python3 tests/tools/contained_test.py"""
import contextlib
import io
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools'))
import contained  # noqa: E402

launch_and_wait = contained.launch_and_wait  # Tested alone with a stand-in opener. Runs of main() get no_launch.

MODS_TXT = ('CheatManagerEnablerMod : 1\nActorDumperMod : 0\nConsoleCommandsMod : 1\nConsoleEnablerMod : 1\n'
            'LineTraceMod : 1\nBPML_GenericFunctions : 1\nBPModLoaderMod : 1\nCNSToggle : 1\nStellarBladeOnline : 1\n'
            'UltraViolenceBlood : 1\nStellarPoseStudio : 0\n\n; Built-in keybinds, do not move up!\nKeybinds : 1\n')
MODS_JSON = json.dumps([{'mod_name': 'CNSToggle', 'mod_enabled': True},
                        {'mod_name': 'StellarBladeOnline', 'mod_enabled': True},
                        {'mod_name': 'Keybinds', 'mod_enabled': True}], indent=4)


@contextlib.contextmanager
def patched(**values):
    """Sets these names of contained for the block, then puts the old values back."""
    old = {name: getattr(contained, name) for name in values}
    for name, value in values.items(): setattr(contained, name, value)
    try:
        yield
    finally:
        for name, value in old.items(): setattr(contained, name, value)


def no_launch(*_):
    raise AssertionError('a test reached the real launch')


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


def check(tmp):
    game = Path(tmp) / 'StellarBlade'
    make(game)
    before = tree(game)
    paks, mods = game / 'SB/Content/Paks/~mods', game / contained.MODS

    # 1. A dry run prints every move and changes nothing.
    code, out = run('--game', game, '--dry-run')
    assert code is None and tree(game) == before, out
    assert 'Dry run: would move SB/Content/Paks/~mods/UltraViolence' in out, out
    assert 'Dry run: would move SB/Content/Paks/LogicMods/Photo_P.pak' in out, out
    assert f'Dry run: would move {contained.MODS}/UltraViolenceBlood/enabled.txt' in out, out
    assert 'UltraViolenceBlood : 1  ->  UltraViolenceBlood : 0' in out, out
    assert 'zSBO_Online' not in out and 'SBORealm' not in out and 'vortex.deployment' not in out, out

    # 2. Contain: only SBO's paks, Vortex's files and the allowlist stay; only SBO, the built-ins and --keep-mod stay on.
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
    assert (game / contained.STATE / 'saved/mods.txt').read_text() == MODS_TXT
    assert all(mod['mod_enabled'] for mod in json.loads((mods / 'mods.json').read_text()))
    # The game folder's extras are never touched.
    for rel in ('SB/Binaries/Win64/d3d12.dll.off', 'SB/Config/Engine.ini'): assert tree(game)[rel] == before[rel]

    # 3. A second contained run refuses until a restore.
    code, out = run('--game', game, '--dry-run')
    assert code and 'run --restore first' in code, (code, out)

    # 4. Restore puts back every file byte for byte and removes SBO-contained.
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
    assert (mods / 'mods.txt').read_text() == MODS_TXT and (paks / 'loose_P.pak').read_bytes() == b'loose'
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
    finally:
        contained.os.replace = real_replace
    assert contained.restore(game) is True and tree(game) == before

    # 8. Launch waits for the game to start and exit; one that never starts gives up after STARTS_WITHIN.
    states, opened = iter([False, True, True, False]), []
    with patched(running_game=lambda: next(states)):
        assert launch_and_wait(opened.append, lambda s: None) is True and opened == [contained.LAUNCH]
    assert launch_and_wait(opened.append, lambda s: None) is False

    # 9. Nothing changes while the game runs.
    with patched(running_game=lambda: True):
        code, out = run('--game', game)
    assert code == contained.install.CLOSE_GAME and tree(game) == before, out

    # 10. Outside Windows a contained run refuses before it changes anything, with --game or without. --dry-run and
    # --restore run there with --game only: no default points at a game folder.
    with patched(WINDOWS=False):
        for argv in ((), ('--game', game)):
            code, out = run(*argv)
            assert 'on Windows only' in code and tree(game) == before, (code, out)
        for argv in (('--dry-run',), ('--restore',)):
            code, out = run(*argv)
            assert 'with --game' in code and tree(game) == before, (code, out)
        code, out = run('--game', game, '--dry-run')
        assert code is None and 'Dry run: would move' in out and tree(game) == before, out
        assert 'Nothing to restore' in run('--game', game, '--restore')[1]

    # 11. Without a window (pythonw), the output is added to the log under a dated line and a stop shows a message
    # box. The log keeps the earlier runs.
    shown, log, real = [], Path(tmp) / 'contained.log', (sys.stdout, sys.stderr)
    log.write_text('an earlier run\n', encoding='utf-8')
    with patched(running_game=lambda: True):
        contained.windowless(['--game', str(game)], log, shown.append)
    sys.stdout, sys.stderr = real
    assert len(shown) == 1 and shown[0].startswith(contained.install.CLOSE_GAME), shown
    contained.windowless(['--game', str(game), '--dry-run'], log, shown.append)
    sys.stdout, sys.stderr = real
    text = log.read_text(encoding='utf-8')
    assert len(shown) == 1 and 'Dry run: would move' in text and text.startswith('an earlier run\n'), text
    assert text.count('===== ') == 2 and f'contained.py --game {game} --dry-run' in text, text


with tempfile.TemporaryDirectory() as tmp, patched(WINDOWS=True, running_game=lambda: False, launch_and_wait=no_launch):
    check(tmp)
print('contained_test: ok')
