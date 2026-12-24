#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/contained.py save, contain, restore and the allowlist on a fake game folder in a temporary directory. It
never opens steam:// and never touches the real game folder. Each run that gets past the checks gives --game. The
launch is a stand-in. Run: python3 tests/tools/contained_test.py"""
import contextlib
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tools'))
import contained  # noqa: E402

launch_and_wait = contained.launch_and_wait  # Tested alone with a stand-in opener. Runs of main() get no_launch.

# Built-ins on and off as a player may set them: a contained run leaves each as it is.
MODS_TXT = ('CheatManagerEnablerMod : 0\nActorDumperMod : 0\nConsoleCommandsMod : 1\nConsoleEnablerMod : 1\n'
            'LineTraceMod : 0\nBPML_GenericFunctions : 1\nBPModLoaderMod : 1\nCNSToggle : 1\nStellarBladeOnline : 1\n'
            'UltraViolenceBlood : 1\nStellarPoseStudio : 0\n\n; Built-in keybinds, do not move up!\nKeybinds : 1\n')
MODS_JSON = json.dumps([{'mod_name': 'CNSToggle', 'mod_enabled': True},
                        {'mod_name': 'StellarBladeOnline', 'mod_enabled': True},
                        {'mod_name': 'Keybinds', 'mod_enabled': True},
                        {'mod_name': 'ConsoleCommandsMod', 'mod_enabled': False}], indent=4)
# Paths of assets/manifest.json in the fake ~mods: SBO's and SP's shipped paks, kept by exact name.
OURS = ('zSBO_Online.pak', 'zMXIII_P.utoc', 'SBORealm/zSBO_Realm_P.pak',
        'SurvivalProtocolMusic/SurvivalProtocolMusic_P.pak')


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
        **{paks / name: name.encode() for name in OURS},
        paks / 'zsbo_xion.pak': b'zSBO_Xion.pak in another case: the same file on Windows',
        paks / 'SurvivalProtocolMusic/extra_P.pak': b'not SP', paks / 'SBOverhaul_P.pak': b'not SBO',
        paks / 'RoguelikeMode_P.pak': b'old SP tables',
        paks / 'SBONewer/zSBO_Newer_P.pak': b'shipped by a newer build, not in this manifest',
        paks / 'SBONewer/readme.txt': b'not a pak of ours',
        paks / 'vortex.deployment.stellarblade-uesortablepak.json': b'{}',
        paks / 'AAN-(REQUIRED)XXTB Core Files/x.pak': b'xxtb',
        paks / 'AAN-(REQUIRED)XXTB Core Files/__folder_managed_by_vortex': b'',
        paks / 'ABE-1. Base Assets and CNS/b.pak': b'cns', paks / 'CustomNanosuitSystem/c.pak': b'cns core',
        paks / 'UltraViolence/u.pak': b'uv', paks / 'loose_P.pak': b'loose',
        logic / 'Photo_P.pak': b'photo', logic / 'vortex.deployment.stellarblade-logicmods.json': b'{}',
        mods / 'mods.txt': MODS_TXT.encode(), mods / 'mods.json': MODS_JSON.encode(),
        mods / 'StellarBladeOnline/enabled.txt': b'', mods / 'Keybinds/enabled.txt': b'',
        mods / 'LineTraceMod/enabled.txt': b'',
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

    # 2. Contain: only SBO's and SP's shipped paks by exact name, Vortex's files and the allowlist stay. Third-party
    # paks whose names look like theirs move, so do the other files of SP's folder and SP's old tables pak.
    # Only SBO, the built-ins and --keep-mod stay as they are: no mod is turned on. --keep ignores case.
    shipped = {*contained.install.asset_names('sbo'), *contained.install.asset_names('sp')}
    assert all(f'SB/Content/Paks/~mods/{name}' in shipped for name in OURS), OURS
    moves = contained.contain(game, keep=['*cns*', 'customnanosuitsystem'], keep_mods=['CNSToggle'])
    left = sorted(p.name for p in paks.iterdir())
    assert left == ['ABE-1. Base Assets and CNS', 'CustomNanosuitSystem', 'SBONewer', 'SBORealm',
                    'SurvivalProtocolMusic',
                    'vortex.deployment.stellarblade-uesortablepak.json', 'zMXIII_P.utoc', 'zSBO_Online.pak',
                    'zsbo_xion.pak'], left
    assert [p.name for p in (paks / 'SurvivalProtocolMusic').iterdir()] == ['SurvivalProtocolMusic_P.pak']
    # A pak a newer SBO ships (zSBO_*) stays though this checkout's manifest lacks it; the rest of its folder moves.
    assert not any('zSBO_Newer_P' in rel for rel in shipped)
    assert [p.name for p in (paks / 'SBONewer').iterdir()] == ['zSBO_Newer_P.pak']
    stash = game / contained.STATE / 'stash'
    for name in ('SBOverhaul_P.pak', 'RoguelikeMode_P.pak', 'SurvivalProtocolMusic/extra_P.pak'):
        assert (stash / 'SB/Content/Paks/~mods' / name).is_file(), name
    assert (stash / 'SB/Content/Paks/~mods/AAN-(REQUIRED)XXTB Core Files/x.pak').read_bytes() == b'xxtb'
    assert (stash / 'SB/Content/Paks/~mods/AAN-(REQUIRED)XXTB Core Files/__folder_managed_by_vortex').is_file()
    assert sorted(p.name for p in (game / 'SB/Content/Paks/LogicMods').iterdir()) == [
        'vortex.deployment.stellarblade-logicmods.json']
    assert not (mods / 'UltraViolenceBlood/enabled.txt').exists()
    assert (mods / 'UltraViolenceBlood/Scripts/main.lua').is_file()  # Only the enabled.txt moves.
    assert (mods / 'CNSToggle/enabled.txt').is_file() and (mods / 'StellarBladeOnline/enabled.txt').is_file()
    assert (mods / 'LineTraceMod/enabled.txt').is_file() and (mods / 'Keybinds/enabled.txt').is_file()
    text = (mods / 'mods.txt').read_text()
    assert text == MODS_TXT.replace('UltraViolenceBlood : 1', 'UltraViolenceBlood : 0'), text
    assert (game / contained.STATE / 'saved/mods.txt').read_text() == MODS_TXT
    assert [m['mod_enabled'] for m in json.loads((mods / 'mods.json').read_text())] == [True, True, True, False]
    # The game folder's extras are never touched.
    for rel in ('SB/Binaries/Win64/d3d12.dll.off', 'SB/Config/Engine.ini'): assert tree(game)[rel] == before[rel]

    # 3. A second contained run refuses until a restore.
    code, out = run('--game', game, '--dry-run')
    assert 'is not empty' in code and contained.restore_command(game) in code, (code, out)

    # 4. Restore puts back every file byte for byte and removes SBO-contained.
    held = tree(game)
    code, out = run('--game', game, '--restore', '--dry-run')
    assert 'Dry run: would move back' in out and tree(game) == held, out
    assert contained.restore(game) is True
    assert tree(game) == before and not (game / contained.STATE).exists()
    assert 'Nothing to restore' in run('--game', game, '--restore')[1]

    # 5. Without an allowlist the CNS paks move too. CNSToggle goes off.
    contained.contain(game)
    assert not (paks / 'ABE-1. Base Assets and CNS').exists() and not (mods / 'CNSToggle/enabled.txt').exists()
    assert 'CNSToggle : 0' in (mods / 'mods.txt').read_text()
    assert [m['mod_enabled'] for m in json.loads((mods / 'mods.json').read_text())] == [False, True, True, False]

    # 6. Restore never overwrites. During the run Vortex deployed a folder and a loose pak again, mods.txt changed.
    # Those entries and their stashed copies both stay, the changed mods.txt is moved aside, everything else goes
    # back. state.json stays as it is, so the run still counts as set up. The exit code is not 0.
    state = game / contained.STATE
    (paks / 'UltraViolence').mkdir()
    (paks / 'UltraViolence/u.pak').write_bytes(b'uv again')
    (paks / 'loose_P.pak').write_bytes(b'loose again')
    (mods / 'mods.txt').write_text('Vortex : 1\n')
    code, out = run('--game', game, '--restore')
    assert 'Not everything went back' in code and contained.restore_command(game) in code, (code, out)
    stashed = state / 'stash/SB/Content/Paks/~mods'
    assert f'Both exist, left in the stash: {stashed / "loose_P.pak"} (in place: {paks / "loose_P.pak"})' in out, out
    assert (paks / 'UltraViolence/u.pak').read_bytes() == b'uv again'
    assert (stashed / 'UltraViolence/u.pak').read_bytes() == b'uv'
    assert (paks / 'loose_P.pak').read_bytes() == b'loose again' and (stashed / 'loose_P.pak').read_bytes() == b'loose'
    assert (state / 'changed/mods.txt').read_text() == 'Vortex : 1\n' and (mods / 'mods.txt').read_text() == MODS_TXT
    assert (state / 'state.json').is_file() and sorted(p.name for p in state.iterdir()) == ['changed', 'stash',
                                                                                          'state.json']
    after = tree(game)
    assert {rel: data for rel, data in after.items() if not rel.startswith(contained.STATE)} == {
        **before, 'SB/Content/Paks/~mods/UltraViolence/u.pak': b'uv again',
        'SB/Content/Paks/~mods/loose_P.pak': b'loose again'}

    # 7. A second run after that refuses and changes nothing: the kept copies stay. --restore again still lists what
    # needs a decision and exits with an error.
    for argv in (('--game', game), ('--game', game, '--dry-run')):
        code, out = run(*argv)
        assert 'is not empty' in code and contained.restore_command(game) in code and tree(game) == after, (code, out)
    code, out = run('--game', game, '--restore')
    assert 'Not everything went back' in code and 'Both exist' in out and tree(game) == after, (code, out)

    # 8. Once the tester has chosen (here the copies of the run go), a later --restore finishes the job.
    shutil.rmtree(paks / 'UltraViolence')
    (paks / 'loose_P.pak').unlink()
    (state / 'changed/mods.txt').unlink()
    code, out = run('--game', game, '--restore')
    assert code is None and 'Restored the normal setup.' in out and tree(game) == before, (code, out)
    assert not state.exists() and not (game / contained.LOCK).exists()

    # 9. A run that stopped halfway (a move failed after the first one) leaves a state that restore undoes.
    real_move, calls = contained.move, []

    def fail_second(source, dest):
        calls.append(source)
        if len(calls) == 2: raise OSError('stopped')
        real_move(source, dest)

    with patched(move=fail_second):
        try:
            contained.contain(game)
            raise AssertionError('contain went on after a failed move')
        except OSError:
            pass
    assert len(calls) == 2 and contained.restore(game) is True and tree(game) == before

    # 10. A move never replaces what is at its destination.
    try:
        contained.move(paks / 'loose_P.pak', paks / 'zSBO_Online.pak')
        raise AssertionError('move replaced a file')
    except FileExistsError:
        pass
    assert tree(game) == before

    # 11. Restore removes only what it moved back: a file the run did not put in SBO-contained stays, with
    # state.json, until the tester has looked at it.
    contained.contain(game)
    (state / 'notes.txt').write_text('mine')
    assert contained.restore(game) is False and (state / 'notes.txt').read_text() == 'mine'
    assert (state / 'state.json').is_file() and {rel: data for rel, data in tree(game).items()
                                                 if not rel.startswith(contained.STATE)} == before
    (state / 'notes.txt').unlink()
    assert contained.restore(game) is True and not state.exists()

    # 12. A link whose target is missing (Vortex's staging drive is away) counts as an entry: it moves and comes back.
    link = paks / 'Linked'
    link.symlink_to(Path(tmp) / 'staging/Linked')
    contained.contain(game)
    assert not os.path.lexists(link) and (stashed / 'Linked').is_symlink()
    # Deployed again during the run, also with its target missing: both links stay, restore lists them.
    link.symlink_to(Path(tmp) / 'staging/Linked again')
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        assert contained.restore(game) is False
    assert f'Both exist, left in the stash: {stashed / "Linked"}' in out.getvalue(), out.getvalue()
    assert link.is_symlink() and (stashed / 'Linked').is_symlink()
    link.unlink()
    assert contained.restore(game) is True and link.is_symlink() and not state.exists()
    link.unlink()

    # 12b. A mods.txt deployed as a hard link or a symlink to a staging copy (Vortex) stays one. Restore writes the
    # saved list back through it, so the staging copy holds the player's list again.
    copy = Path(tmp) / 'staging-copy/mods.txt'
    copy.parent.mkdir()
    for link_to in (lambda path: os.link(copy, path), lambda path: path.symlink_to(copy)):
        copy.write_bytes(MODS_TXT.encode())
        (mods / 'mods.txt').unlink()
        link_to(mods / 'mods.txt')
        contained.contain(game)
        assert 'UltraViolenceBlood : 0' in copy.read_text()
        assert contained.restore(game) is True and os.path.samefile(copy, mods / 'mods.txt')
        assert copy.read_text() == MODS_TXT and tree(game) == before
    (mods / 'mods.txt').unlink()
    (mods / 'mods.txt').write_bytes(MODS_TXT.encode())
    shutil.rmtree(copy.parent)
    assert tree(game) == before

    # 13. One run at a time: the lock of a run going on, or the one a killed run left, stops a run and a --restore
    # with the full restore command. Nothing changes, the lock stays.
    lock = game / contained.LOCK
    lock.write_bytes(b'Process 1\n')
    for argv in (('--game', game), ('--game', game, '--restore')):
        code, out = run(*argv)
        assert f'{lock} exists (Process 1)' in code and contained.restore_command(game) in code, (code, out)
        assert tree(game) == {**before, contained.LOCK: b'Process 1\n'}
    lock.unlink()

    # 13b. The tester deletes the lock during a run, as its message says for a stale one. The run still ends with its
    # own stop (here a loose pak deployed again), not an error about the lock. A lock another run made since stays.
    for other in (None, 'Process 2\n'):
        def swap():
            lock.unlink()
            if other: lock.write_text(other)
            (paks / 'loose_P.pak').write_bytes(b'loose again')
            return True

        with patched(launch_and_wait=swap):
            code, out = run('--game', game)
        assert 'Not everything went back' in code and contained.restore_command(game) in code, (code, out)
        assert lock.read_text() == other if other else not lock.exists(), other
        if other: lock.unlink()
        (paks / 'loose_P.pak').unlink()
        assert run('--game', game, '--restore')[0] is None and tree(game) == before

    # 14. A state.json that cannot be read stops --restore with a message that names the stash, not a traceback.
    (state / 'stash').mkdir(parents=True)
    for text in ('{"moves": [', '{}'):
        (state / 'state.json').write_text(text)
        code, out = run('--game', game, '--restore')
        assert 'cannot be read' in code and str(state / 'stash') in code, (code, out)
    shutil.rmtree(state)

    # 15. Leftovers without a state.json (an older version renamed it after a partial restore): a run refuses,
    # --restore lists them with an error. Nothing is lost.
    (stashed / 'old_P.pak').parent.mkdir(parents=True)
    (stashed / 'old_P.pak').write_bytes(b'kept by an older version')
    (state / 'state.restored-20261216T182000Z.json').write_text('{}')
    held = tree(game)
    for argv in (('--game', game), ('--game', game, '--restore')):
        code, out = run(*argv)
        assert code and tree(game) == held, (code, out)
    assert 'is not empty' in run('--game', game)[0] and 'state.restored-20261216T182000Z.json' in out, out
    shutil.rmtree(state)

    # 16. A mod list that cannot be written stops the run before the first move.
    if getattr(os, 'geteuid', lambda: 1)() == 0:
        print('contained_test: not tested: a read-only mods.txt (root writes it anyway)')
    else:
        (mods / 'mods.txt').chmod(0o444)
        try:
            code, out = run('--game', game)
        finally:
            (mods / 'mods.txt').chmod(0o644)
        assert 'cannot be written' in code and tree(game) == before and not state.exists(), (code, out)

    # 17. state.json and the saved lists reach the disk (fsync) before the first move.
    names, synced, real_fsync = {}, [], os.fsync

    def opened(path, mode):  # Remembers each handle's file: only Linux can read the name back from the handle.
        out = open(path, mode)
        names[out.fileno()] = Path(path).name
        return out

    def fsync(handle):
        synced.append(names[handle])
        real_fsync(handle)

    contained.open, os.fsync = opened, fsync
    try:
        contained.contain(game)
    finally:
        del contained.open
        os.fsync = real_fsync
    assert synced == ['state.json.tmp', 'mods.txt', 'mods.json'], synced
    assert contained.restore(game) is True and tree(game) == before

    # 18. A whole run through main(): while the game runs, the entries are in the stash and the lock is held. After it
    # exits, everything is back and the lock is gone.
    seen = []

    def play():
        seen.append(tree(game))
        return True

    with patched(launch_and_wait=play):
        code, out = run('--game', game)
    assert code is None and tree(game) == before and not state.exists(), (code, out)
    assert 'SB/Content/Paks/~mods/loose_P.pak' not in seen[0] and contained.LOCK in seen[0], sorted(seen[0])

    # 19. A move that fails halfway through contain is undone at once: the run stops with the normal setup back.
    calls.clear()
    with patched(move=fail_second):
        code, out = run('--game', game)
    assert 'OSError: stopped' in code and 'The normal setup is back' in code, (code, out)
    assert len(calls) == 3 and tree(game) == before and not state.exists()  # 2 moves in, 1 back.

    # 20. An error from the launch (Steam has no steam:// handler) rolls back the same way. The message names the
    # file or address of the error.
    def no_handler():
        raise FileNotFoundError(2, 'No program opens it', contained.LAUNCH)

    with patched(launch_and_wait=no_handler):
        code, out = run('--game', game)
    assert 'The normal setup is back' in code and tree(game) == before and not state.exists(), (code, out)
    assert f"FileNotFoundError: [Errno 2] No program opens it: '{contained.LAUNCH}'" in code, code

    # 20b. An entry that cannot be moved back (a file held open on Windows) stays in the stash. The other entries and
    # the mod lists still go back. The message names the file. A later --restore finishes the job.
    def held_open(source, dest):
        if source.name == 'loose_P.pak': raise PermissionError(13, 'In use', str(source))
        real_move(source, dest)

    contained.contain(game)
    out = io.StringIO()
    with patched(move=held_open), contextlib.redirect_stdout(out):
        assert contained.restore(game) is False
    out = out.getvalue()
    assert f"Could not move back {stashed / 'loose_P.pak'}: PermissionError: [Errno 13] In use: " in out, out
    assert (stashed / 'loose_P.pak').is_file() and (state / 'state.json').is_file()
    assert {rel: data for rel, data in tree(game).items() if not rel.startswith(contained.STATE)} == {
        rel: data for rel, data in before.items() if rel != 'SB/Content/Paks/~mods/loose_P.pak'}
    assert contained.restore(game) is True and tree(game) == before

    # 21. When the game runs at that point, nothing moves back: the message says to close it, with the command.
    running = [False]

    def started_then_failed():
        running[0] = True
        raise subprocess.CalledProcessError(1, 'tasklist')

    with patched(launch_and_wait=started_then_failed, running_game=lambda: running[0]):
        code, out = run('--game', game)
    assert f'Close it, then run: {contained.restore_command(game)}' in code, (code, out)
    assert (state / 'state.json').is_file() and not (paks / 'loose_P.pak').exists()
    assert not (game / contained.LOCK).exists()
    assert run('--game', game, '--restore')[0] is None and tree(game) == before

    # 22. When tasklist fails in the rollback too, nothing moves back blind: the message gives the command.
    checks = iter([False, False])  # main()'s check, then contain()'s.

    def tasklist():
        for answer in checks: return answer
        raise subprocess.CalledProcessError(1, 'tasklist')

    with patched(launch_and_wait=no_handler, running_game=tasklist):
        code, out = run('--game', game)
    assert 'failed too' in code and contained.restore_command(game) in code and (state / 'state.json').is_file()
    assert run('--game', game, '--restore')[0] is None and tree(game) == before

    # 22b. The game shows as running when restore starts, at the end of a run or in the rollback (it started again
    # after the last check): nothing moves back. The message says to close it, with the full restore command.
    # The answers: main()'s check, contain()'s, rollback()'s if any, then restore()'s.
    for launch, answers in ((lambda: True, [False, False, True]), (no_handler, [False, False, False, True])):
        checks = iter(answers)
        with patched(launch_and_wait=launch, running_game=lambda: next(checks)):
            code, out = run('--game', game)
        assert contained.install.CLOSE_GAME in code and contained.restore_command(game) in code, (code, out)
        assert (state / 'state.json').is_file() and not (paks / 'loose_P.pak').exists()
        assert not (game / contained.LOCK).exists() and next(checks, 'all used') == 'all used'
        assert run('--game', game, '--restore')[0] is None and tree(game) == before

    # 23. Ctrl+C: the game may still run, so nothing moves back. The message gives the full restore command.
    def interrupted():
        raise KeyboardInterrupt

    with patched(launch_and_wait=interrupted):
        code, out = run('--game', game)
    assert 'Stellar Blade may still run' in code and contained.restore_command(game) in code, (code, out)
    assert (state / 'state.json').is_file() and not (game / contained.LOCK).exists()
    assert run('--game', game, '--restore')[0] is None and tree(game) == before

    # 24. A game that never starts: the setup goes back, the message says that a later start is NOT contained.
    with patched(launch_and_wait=lambda: False):
        code, out = run('--game', game)
    assert 'did not start within 300 s' in code and 'NOT contained' in code and tree(game) == before, (code, out)

    # 24b. A game that never starts after Vortex deployed a pak again: the message says both, with the command.
    def redeployed_no_start():
        (paks / 'loose_P.pak').write_bytes(b'loose again')
        return False

    with patched(launch_and_wait=redeployed_no_start):
        code, out = run('--game', game)
    assert 'did not start within 300 s' in code and 'NOT contained' in code, (code, out)
    assert 'Not everything went back' in code and contained.restore_command(game) in code, (code, out)
    (paks / 'loose_P.pak').unlink()
    assert run('--game', game, '--restore')[0] is None and tree(game) == before

    # 25. The restore command is complete: this Python, the tool's absolute path, --restore and the game folder.
    assert contained.restore_command(game) == (f'"{sys.executable}" "{Path(contained.__file__).resolve()}" '
                                               f'--restore --game "{game}"')

    # 26. Launch waits for the game to start and exit; one that never starts gives up after STARTS_WITHIN.
    states, opened = iter([False, True, True, False]), []
    with patched(running_game=lambda: next(states)):
        assert launch_and_wait(opened.append, lambda s: None) is True and opened == [contained.LAUNCH]
    assert launch_and_wait(opened.append, lambda s: None) is False

    # 27. Nothing changes while the game runs.
    with patched(running_game=lambda: True):
        code, out = run('--game', game)
    assert code == contained.install.CLOSE_GAME and tree(game) == before, out

    # 28. Outside Windows a contained run refuses before it changes anything, with --game or without. --dry-run and
    # --restore run there with --game only: no default points at a game folder.
    with patched(WINDOWS=False):
        for argv in ((), ('--game', game)):
            code, out = run(*argv)
            assert 'on Windows only' in code and tree(game) == before, (code, out)
        for argv in (('--dry-run',), ('--restore',)):
            code, out = run(*argv)
            assert 'outside Windows there is no default' in code and tree(game) == before, (code, out)
        code, out = run('--game', game, '--dry-run')
        assert code is None and 'Dry run: would move' in out and tree(game) == before, out
        assert 'Nothing to restore' in run('--game', game, '--restore')[1]

    # 29. Without a window (pythonw), the output is added to the log under a dated line and a stop shows a message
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

    # 30. Without a window, a game that never starts shows a box: the setup is back, a later start is NOT contained.
    with patched(launch_and_wait=lambda: False):
        assert contained.windowless(['--game', str(game)], log, shown.append) == 1
    assert len(shown) == 2 and 'NOT contained' in shown[-1] and tree(game) == before, shown

    # 31. Without a window, a restore that leaves entries shows a box with the command, at the end of a run and on
    # --restore. The exit code is 1. Once the tester has chosen, --restore finishes without a box.
    def redeploy():
        (game / 'SB/Content/Paks/~mods/loose_P.pak').write_bytes(b'loose again')
        return True

    with patched(launch_and_wait=redeploy):
        assert contained.windowless(['--game', str(game)], log, shown.append) == 1
    assert 'Not everything went back' in shown[-1] and contained.restore_command(game) in shown[-1], shown
    assert contained.windowless(['--game', str(game), '--restore'], log, shown.append) == 1
    assert len(shown) == 4 and 'Not everything went back' in shown[-1], shown
    (game / 'SB/Content/Paks/~mods/loose_P.pak').unlink()
    assert contained.windowless(['--game', str(game), '--restore'], log, shown.append) == 0
    assert len(shown) == 4 and tree(game) == before
    assert 'Not everything went back' in log.read_text(encoding='utf-8')

    # 32. Without a window, an error before the run's first change (tasklist fails before the lock) shows one box that
    # says so. When an earlier run is still set up, the box gives the restore command. The exit code is 1.
    def no_tasklist():
        raise subprocess.CalledProcessError(1, 'tasklist')

    with patched(running_game=no_tasklist):
        assert contained.windowless(['--game', str(game)], log, shown.append) == 1
        assert len(shown) == 5 and 'before this run changed anything' in shown[-1], shown
        assert contained.restore_command(game) not in shown[-1] and tree(game) == before, shown
        (state / 'stash').mkdir(parents=True)
        assert contained.windowless(['--game', str(game)], log, shown.append) == 1
    assert len(shown) == 6 and contained.restore_command(game) in shown[-1], shown
    shutil.rmtree(state)

    # 33. Without a window, an error main() does not turn into a stop (a dry run that reads a broken mods.json) shows
    # one box. The exit code is 1. Nothing changes.
    (mods / 'mods.json').write_text('[{')
    assert contained.windowless(['--game', str(game), '--dry-run'], log, shown.append) == 1
    assert len(shown) == 7 and 'before it changed anything' in shown[-1], shown
    (mods / 'mods.json').write_bytes(MODS_JSON.encode())
    assert tree(game) == before


with tempfile.TemporaryDirectory() as tmp, patched(WINDOWS=True, running_game=lambda: False, launch_and_wait=no_launch):
    check(tmp)
print('contained_test: ok')
