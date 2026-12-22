#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Contained run, a tester tool: Stellar Blade with SBO, the paks SBO and SP ship, the UE4SS built-in mods as the
player set them and an allowlist. Testers use it to tell an SBO bug from another mod's. A plain Steam launch stays
as it was, with SBO installed as tools/install.py leaves it. The changes are made before the launch. They are undone
once the game has exited.

It saves ue4ss/Mods/mods.txt and mods.json, then turns off in them every mod but SBO, the built-ins (BUILT_INS) and
--keep-mod. It never turns a mod on: a built-in the player set to 0 stays at 0. It moves away the enabled.txt of the
mods it turns off. It moves every entry of SB/Content/Paks/~mods and LogicMods into <game>/SBO-contained/stash,
except Vortex's deployment files, --keep and the files SBO and SP ship. Those are the paths of assets/manifest.json,
matched by exact name (case ignored, as on Windows): a folder that holds some of them stays, its other entries move.
SP's old tables pak RoguelikeMode_P moves like any other pak. A move is a rename on the same disk: no copy. Then it
starts the game through Steam, waits until the game exits and puts everything back.

Not contained: SB/Binaries/Win64 (UE4SS and any dll another mod puts there, such as a dinput8.dll or version.dll
loader), paks directly in SB/Content/Paks, Engine.ini and the root files. They stay as they are.

A run starts the game on Windows only: elsewhere it refuses before it changes anything. --dry-run and --restore run
on any system, with --game outside Windows. After an error the tool puts everything back at once when the game does
not run. After Ctrl+C, a kill or a crash, --restore puts everything back. Restore never overwrites: an entry that is
back in place (Vortex deployed it again) stays, its stashed copy stays in the stash. Both are listed with their full
paths. SBO-contained/state.json stays until the tester has kept one of them and run --restore again. An entry that
cannot be moved back (a file held open) stays in the stash too: the others go back. Until then --restore exits with an
error and a new run refuses to start. SBO-contained.lock allows one run or --restore at a time. Nothing changes while
SB-Win64-Shipping.exe runs.

Run: python tools/contained.py [--game FOLDER] [--keep PATTERN]... [--keep-mod NAME]... [--dry-run]
     python tools/contained.py --restore [--game FOLDER] [--dry-run]
     pythonw tools/contained.py   (no window: output added to ~/SBO-contained.log, a message box only when something
                                   needs the tester)
     python tools/contained.py @keep.txt    (one argument per line, such as --keep=*CNS*)"""
import argparse
import contextlib
import errno
import hashlib
import json
import os
import subprocess
import sys
import time
from fnmatch import fnmatchcase
from pathlib import Path, PurePosixPath

sys.path.insert(0, str(Path(__file__).resolve().parent))  # python3 -I leaves the script's folder out.
import install  # noqa: E402

WINDOWS = sys.platform == 'win32'  # A contained run starts the game only there. The tests set it.
STEAM = Path(r'C:\Program Files (x86)\Steam\steamapps\common\StellarBlade')  # --game's default, on Windows only.
LAUNCH = 'steam://rungameid/3489700'  # Stellar Blade's Steam app id.
MODS = 'SB/Binaries/Win64/ue4ss/Mods'
PAK_FOLDERS = ('SB/Content/Paks/~mods', 'SB/Content/Paks/LogicMods')
# UE4SS's own mods: Console (two), CheatManager, LineTrace, BPML, BPModLoader and Keybinds. Left on or off as set.
BUILT_INS = ('CheatManagerEnablerMod', 'ConsoleCommandsMod', 'ConsoleEnablerMod', 'LineTraceMod',
             'BPML_GenericFunctions', 'BPModLoaderMod', 'Keybinds')
SHIPS = 'zsbo_*'  # Every pak SBO ships starts so: kept even when this checkout's manifest is older than the install.
VORTEX = ('vortex.deployment.*',)  # Vortex's record of what it deployed: it stays, so Vortex sees its folder as before.
STATE = 'SBO-contained'  # The stash, the saved lists and state.json: in the game folder, outside SB/Content/Paks.
LOCK = 'SBO-contained.lock'  # Beside STATE: made only when it does not exist, so one run or --restore at a time.
LISTS = ('mods.txt', 'mods.json')  # UE4SS's mod lists: saved, then rewritten.
STARTS_WITHIN = 300  # Seconds Steam may take to start the game.
POLL = 5


def running_game():
    if not WINDOWS: return install.running_game()
    # Bytes: its "no tasks" line is in the language and code page of this Windows.
    # CREATE_NO_WINDOW: under pythonw each tasklist would flash a console window.
    return b'SB-Win64' in subprocess.run(['tasklist', '/NH', '/FI', 'IMAGENAME eq SB-Win64*'], capture_output=True,
                                         check=True, creationflags=subprocess.CREATE_NO_WINDOW).stdout


def kept(name, patterns):
    return any(fnmatchcase(name.lower(), pattern.lower()) for pattern in patterns)


def plan(game, keep=(), keep_mods=()):
    """The moves of a contained run ([from, to] relative to game) and the UE4SS mods left as the player set them."""
    ours = {path.lower() for kind in ('sbo', 'sp') for path in install.asset_names(kind)}  # Paths under game.
    folders = {parent.as_posix() for path in ours for parent in PurePosixPath(path).parents}
    moves = []

    def visit(folder):
        for entry in sorted(folder.iterdir()):
            rel = entry.relative_to(game).as_posix()
            if rel.lower() in ours or kept(entry.name, (*VORTEX, *keep)): continue
            if entry.is_file() and kept(entry.name, (SHIPS,)): continue
            if entry.is_dir() and (rel.lower() in folders or any(kept(f.name, (SHIPS,)) for f in entry.rglob('*'))):
                visit(entry)  # Holds some of ours: only the rest moves.
            else: moves.append([rel, f'{STATE}/stash/{rel}'])

    for folder in PAK_FOLDERS:
        if (game / folder).is_dir(): visit(game / folder)
    on = sorted({install.NAME, *BUILT_INS, *keep_mods})
    for flag in sorted((game / MODS).glob('*/enabled.txt')):
        if flag.parent.name not in on:
            rel = flag.relative_to(game).as_posix()
            moves.append([rel, f'{STATE}/stash/{rel}'])
    return moves, on


def contained_txt(text, on):
    """mods.txt with each mod line set to 1 turned to 0, except for the mods in on. No line turns to 1. Comments,
    order and the blank lines stay: Keybinds stays last."""
    lines = []
    for line in text.splitlines():
        name, colon, value = line.partition(':')
        if colon and value.strip() == '1' and name.strip() not in on and not line.lstrip().startswith(';'):
            line = f'{name.strip()} : 0'
        lines.append(line)
    return '\n'.join(lines) + '\n'


def contained_json(text, on):
    """mods.json with mod_enabled turned false for the mods outside on. None turns true."""
    mods = json.loads(text)
    for mod in mods:
        if mod.get('mod_enabled') and mod.get('mod_name') not in on: mod['mod_enabled'] = False
    return json.dumps(mods, indent=4) + '\n'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def restore_command(game):
    """The full command that puts the normal setup back: this Python, this file, --restore and the game folder."""
    return f'"{sys.executable}" "{Path(__file__).resolve()}" --restore --game "{game}"'


def described(error):
    """The error's type and text. repr() leaves out the file an OSError names, its text has it."""
    return f'{type(error).__name__}: {error}'


def move(source, dest):
    """A rename that never replaces what is at dest. os.rename replaces a file outside Windows."""
    if os.path.lexists(dest): raise FileExistsError(errno.EEXIST, 'Already there, not replaced', str(dest))
    os.rename(source, dest)


def write_synced(path, data):
    """Writes data and flushes it to the disk, so a power cut right after cannot leave the file empty."""
    with open(path, 'wb') as out:
        out.write(data)
        out.flush()
        os.fsync(out.fileno())


@contextlib.contextmanager
def locked(game):
    """One contained run or --restore at a time in this game folder. A kill leaves the lock file: the message says
    what to do then."""
    path, line = game / LOCK, f'Process {os.getpid()}, {time.strftime("%Y-%m-%d %H:%M:%S")}\n'
    try:
        handle = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
    except FileExistsError:
        try:
            held = path.read_text(encoding='utf-8').strip()
        except (OSError, ValueError):
            held = 'unreadable'
        sys.exit(f'{path} exists ({held}): another contained run or --restore is going on, or one was killed. '
                 f'Nothing was changed. If none is going on, delete {path}, then run: {restore_command(game)}')
    try:
        with os.fdopen(handle, 'w', encoding='utf-8') as out:
            out.write(line)
        yield
    finally:
        # Only this run's own lock. The tester may have deleted it, a new run may have made its own: either way the
        # run's own stop must not turn into an error here. A lock left behind is reported by the next run.
        with contextlib.suppress(OSError, ValueError):
            if path.read_text(encoding='utf-8') == line: os.remove(path)


def contain(game, keep=(), keep_mods=(), dry_run=False):
    """Saves the mod lists, moves the entries of plan() into the stash and writes the contained lists. Refuses while
    SBO-contained holds anything, so no stash path exists before the first move. state.json is written first, so
    --restore can undo a run that stopped halfway."""
    state = game / STATE
    if os.path.lexists(state) and (not state.is_dir() or any(state.iterdir())):
        sys.exit(f'{state} is not empty: a contained run is still set up, or a restore left entries in it. Nothing '
                 f'was changed. Run: {restore_command(game)}')
    if not (game / MODS).is_dir():
        sys.exit(f'No UE4SS Mods folder at {game / MODS}. Is --game the Stellar Blade folder?')
    moves, on = plan(game, keep, keep_mods)
    lists = {}
    for name in LISTS:
        path = game / MODS / name
        if path.is_file():
            old = path.read_bytes()
            text = old.decode('utf-8-sig')
            lists[name] = (old, (contained_txt if name == 'mods.txt' else contained_json)(text, on).encode())
    word = 'Dry run: would move' if dry_run else 'Move'
    for source, dest in moves: print(f'{word} {source} -> {dest}')
    for name, (old, new) in lists.items():
        print(f'{"Dry run: would save and rewrite" if dry_run else "Rewrite"} {MODS}/{name}')
        if name == 'mods.txt':
            for before, after in zip(old.decode('utf-8-sig').splitlines(), new.decode().splitlines()):
                if before.strip() != after.strip(): print(f'  {before.strip()}  ->  {after}')
    print(f'UE4SS mods left as they are, on or off: {", ".join(on)}. Every other one is turned off.')
    print(f'{len(moves)} moves. Kept in place: the paks SBO and SP ship (assets/manifest.json), Vortex deployment files'
          f'{", " + ", ".join(keep) if keep else ""}.')
    print('Not contained: SB/Binaries/Win64 (UE4SS and any dll another mod puts there) and paks directly in '
          'SB/Content/Paks.')
    if dry_run: return moves
    if running_game(): sys.exit(install.CLOSE_GAME)
    for name in lists:
        try:
            with open(game / MODS / name, 'r+b'): pass  # Opened to write, nothing written: read-only fails here.
        except OSError as error:
            sys.exit(f'{game / MODS / name} cannot be written ({error.strerror}). Nothing was changed.')
    state.mkdir(exist_ok=True)
    record = {'moves': moves, 'written': {name: sha(new) for name, (_, new) in lists.items()},
              'started': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())}
    write_synced(state / 'state.json.tmp', json.dumps(record, indent=1).encode())
    os.replace(state / 'state.json.tmp', state / 'state.json')
    (state / 'saved').mkdir()
    for name, (old, _) in lists.items(): write_synced(state / 'saved' / name, old)
    for source, dest in moves:
        (game / dest).parent.mkdir(parents=True, exist_ok=True)
        move(game / source, game / dest)
    for name, (_, new) in lists.items(): (game / MODS / name).write_bytes(new)
    print(f'Contained: {len(moves)} entries in {state / "stash"}')
    return moves


def restore(game, dry_run=False):
    """Puts back every moved entry and the saved mod lists. Never overwrites: an entry that is back in place (Vortex
    deployed it again) stays, its stashed copy stays in the stash. So does an entry that cannot be moved back. Removes
    only what it moved back and the empty folders the run made. state.json stays while anything is left, so a later
    --restore finishes the job. True when all went back."""
    state = game / STATE
    if not os.path.lexists(state / 'state.json'):
        rest = sorted(p.name for p in state.iterdir()) if state.is_dir() else []
        if not rest:
            print(f'Nothing to restore: no {STATE}/state.json in {game}')
            return True
        print(f'No {STATE}/state.json in {game}, so no run is recorded. {state} still holds: {", ".join(rest)}. The '
              f'stash keeps each entry under its path in the game folder: move back by hand what belongs there, then '
              f'delete {state}.')
        return False
    if not dry_run and running_game():  # Also at the end of a run: the game may have started again just before.
        sys.exit(f'{install.CLOSE_GAME} Nothing was put back. Once it is closed, run: {restore_command(game)}')
    try:
        record = json.loads((state / 'state.json').read_text(encoding='utf-8'))
        moves, written = record['moves'], record['written']
    except (OSError, ValueError, KeyError, TypeError) as error:
        sys.exit(f'{state / "state.json"} cannot be read ({described(error)}). Nothing was moved back. Each moved '
                 f'entry is in {state / "stash"} under its path in the game folder: move it back by hand. The saved '
                 f'mod lists are in {state / "saved"}.')
    left = []
    for source, dest in reversed(moves):
        if not os.path.lexists(game / dest): continue  # Never moved (the run stopped before it), or already back.
        if os.path.lexists(game / source):
            left.append(dest)
            print(f'Both exist, left in the stash: {game / dest} (in place: {game / source}). Keep one of them, delete '
                  f'the other.')
            continue
        print(f'{"Dry run: would move back" if dry_run else "Move back"} {dest} -> {source}')
        if not dry_run:
            try:
                (game / source).parent.mkdir(parents=True, exist_ok=True)
                move(game / dest, game / source)
            except OSError as error:  # A file held open (an antivirus, Explorer): the other entries still go back.
                print(f'Could not move back {game / dest}: {described(error)}. It stays in the stash.')
    for name, written_sha in written.items():
        path, saved, changed = game / MODS / name, state / 'saved' / name, state / 'changed' / name
        if os.path.lexists(saved):  # Gone once restored: a later --restore leaves the list alone.
            # Neither the contained list nor the saved one (a run that stopped before rewriting it): someone changed it.
            if path.is_file() and sha(path.read_bytes()) not in (written_sha, sha(saved.read_bytes())):
                print(f'{path} changed during the contained run: that version is moved to {changed}')
                if dry_run: left.append(changed)
                else:
                    changed.parent.mkdir(exist_ok=True)
                    move(path, changed)
            print(f'{"Dry run: would restore" if dry_run else "Restore"} {path}')
            if not dry_run:
                # Written in place, as contain() wrote it: a hard link or symlink (Vortex) stays one, its other side
                # gets the saved list back. Over the contained list, or the same bytes: nothing is lost.
                write_synced(path, saved.read_bytes())
                os.remove(saved)
        if os.path.lexists(changed):
            left.append(changed)
            print(f'Left: {changed}, the {name} written during the contained run. Keep the one you want as {path}, '
                  f'then delete {changed}.')
    if dry_run: return not left
    # The folders the run made in SBO-contained, deepest first, when empty. An entry left in the stash stays.
    made = {parent for _, dest in moves for parent in Path(dest).parents if len(parent.parts) > 1}
    for folder in sorted(made | {Path(STATE, 'saved'), Path(STATE, 'changed')}, key=lambda p: -len(p.parts)):
        with contextlib.suppress(OSError): os.rmdir(game / folder)
    rest = sorted(p.name for p in state.iterdir() if p.name != 'state.json')
    if left or rest:
        print(f'Not everything went back: {state} still holds {", ".join(rest)}. Its state.json stays, so a later '
              f'--restore finishes the job.')
        return False
    os.remove(state / 'state.json')
    os.rmdir(state)
    print('Restored the normal setup.')
    return True


def launch_and_wait(open_url=None, sleep=time.sleep):
    """Starts the game through Steam, then waits until it has started and exited again. False when it never
    started."""
    (open_url or os.startfile)(LAUNCH)
    print(f'Started {LAUNCH}. Waiting for the game.', flush=True)
    waited = 0
    while not running_game():
        if waited >= STARTS_WITHIN: return False
        sleep(POLL)
        waited += POLL
    print('The game runs. Everything is put back once it exits.', flush=True)
    while running_game(): sleep(POLL)
    return True


def rollback(game, error):
    """After an error in a contained run or a --restore: puts back what was moved, unless the game runs. Returns the
    message for the tester."""
    said = described(error)
    print(f'Stopped by an error: {said}', flush=True)
    try:
        if running_game():
            return f'Stopped by an error while Stellar Blade runs: {said}. Close it, then run: {restore_command(game)}'
        if restore(game): return f'Stopped by an error: {said}. The normal setup is back.'
        return (f'Stopped by an error: {said}. Not everything went back: see the "Both exist", "Could not move back" '
                f'and "Left" lines. Then run: {restore_command(game)}')
    except Exception as again:
        return (f'Stopped by an error: {said}. Putting the normal setup back failed too: {described(again)}. Once '
                f'Stellar Blade is closed, run: {restore_command(game)}')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter,
                                     fromfile_prefix_chars='@')
    parser.add_argument('--game', type=Path, help=f'Stellar Blade folder (default on Windows: {STEAM}, none elsewhere)')
    parser.add_argument('--keep', action='append', default=[], metavar='PATTERN',
                        help='also keep the ~mods or LogicMods entries whose name matches, case ignored, such as '
                             '"*CNS*" (repeatable)')
    parser.add_argument('--keep-mod', action='append', default=[], metavar='NAME',
                        help='also leave this UE4SS mod on, such as CNSToggle (repeatable)')
    parser.add_argument('--restore', action='store_true',
                        help='put the normal setup back after Ctrl+C, a kill or a crash, or after a restore that left '
                             'entries')
    parser.add_argument('--dry-run', action='store_true', help='print every move, change nothing, start nothing')
    args = parser.parse_args(argv)
    if not (WINDOWS or args.dry_run or args.restore):
        sys.exit('A contained run starts Stellar Blade through Steam on Windows only. Nothing was changed. --dry-run '
                 'and --restore run on this system too, with --game.')
    if args.game is None and not WINDOWS:
        sys.exit('Give the Stellar Blade folder with --game: outside Windows there is no default. Nothing was changed.')
    game = Path(os.path.abspath(args.game or STEAM))
    if not game.is_dir(): sys.exit(f'No folder {game}. Give the Stellar Blade folder with --game.')
    if args.dry_run:
        restore(game, True) if args.restore else contain(game, args.keep, args.keep_mod, True)
        return
    partly = (f'Not everything went back: see the "Both exist", "Could not move back" and "Left" lines. Then run: '
              f'{restore_command(game)}')
    try:
        if running_game(): sys.exit(install.CLOSE_GAME)
        with locked(game):  # Released after the rollback below: a second run cannot start in between.
            try:
                started = True
                if not args.restore:
                    contain(game, args.keep, args.keep_mod)
                    started = launch_and_wait()
                done = restore(game)
            except KeyboardInterrupt:
                sys.exit(f'Stopped. Stellar Blade may still run. Once it is closed, run: {restore_command(game)}')
            except Exception as error:  # A failed move, the launch, tasklist: anything after the first change.
                sys.exit(rollback(game, error))
    except Exception as error:  # tasklist or the lock, before the run's first change. An earlier run may be set up.
        earlier = (f' {game / STATE} still holds an earlier run. Once Stellar Blade is closed, run: '
                   f'{restore_command(game)}' if os.path.lexists(game / STATE) else '')
        sys.exit(f'Stopped by an error before this run changed anything: {described(error)}.{earlier}')
    late = '' if started else (f'Stellar Blade did not start within {STARTS_WITHIN} s. If Steam starts the game later, '
                               f'that session is NOT contained. ')
    if not done: sys.exit(late + partly)
    if not started: sys.exit(f'{late}The normal setup is back.')


LOG = Path.home() / 'SBO-contained.log'  # Where a run without a window (pythonw) adds what it did.


def alert(text):
    """A Windows message box: the only thing a run without a window shows."""
    import ctypes
    ctypes.windll.user32.MessageBoxW(None, text, 'Stellar Blade Online', 0x30)  # MB_ICONWARNING


def windowless(argv=None, log=LOG, show=alert):
    """main() for pythonw, which has no console. Its output is added to log under a dated line. A stop or an
    incomplete restore shows a message box, a clean run shows nothing. Returns the exit code."""
    with open(log, 'a', encoding='utf-8') as out:
        sys.stdout = sys.stderr = out
        args = ' '.join(sys.argv[1:] if argv is None else argv)
        print(f'===== {time.strftime("%Y-%m-%d %H:%M:%S")} contained.py {args}')
        try:
            main(argv)
            return 0
        except SystemExit as stop:
            if stop.code in (None, 0): return 0
            print(stop.code)
            show(f'{stop.code}\n\nLog: {log}')
            return 1
        except Exception as error:  # main() turns every error after the first change into a message with a stop.
            print(described(error))
            show(f'The contained run stopped before it changed anything: {described(error)}\n\nLog: {log}')
            return 1
        finally:
            sys.stdout, sys.stderr = sys.__stdout__, sys.__stderr__


if __name__ == '__main__':
    sys.exit(windowless() if sys.stdout is None else main())
