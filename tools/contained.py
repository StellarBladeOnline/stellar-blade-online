#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Contained run: Stellar Blade with only SBO, the UE4SS built-in mods and an allowlist of paks, then the player's
normal setup back. UE4SS mods and mounted paks cannot be unloaded while the game runs, so this happens before launch.

It saves ue4ss/Mods/mods.txt and mods.json, then turns off in them every mod but SBO, the built-ins (BUILT_INS) and
--keep-mod. It moves away the enabled.txt of those mods. It moves every entry of SB/Content/Paks/~mods and LogicMods
out of Paks, into <game>/SBO-contained/stash, except SBO's and SP's paks, Vortex's deployment files and --keep.
A move is a rename on the same disk: no copy. Then it starts the game through Steam, waits until the game exits and
puts everything back. SBO itself is not part of the normal setup: outside a contained run its paks and its
enabled.txt wait in <game>/SBO-parked and the mod lists turn it off (--park does that after an install). Nothing
else in the game folder changes: SB/Binaries/Win64 (the perf dlls, UE4SS), Engine.ini and the root files stay.

After a crash or a kill, --restore puts everything back. A second contained run refuses to start until then. Restore
never overwrites: an entry that is back in place (Vortex deployed it again) stays, its stashed copy is kept and
listed. Nothing runs while SB-Win64-Shipping.exe runs.

Run: python tools/contained.py [--keep PATTERN]... [--keep-mod NAME]... [--dry-run]
     python tools/contained.py --restore [--dry-run]
     python tools/contained.py --park [--dry-run]
     pythonw tools/contained.py   (no window: output in ~/SBO-launcher.log, a message box only when something
                                   needs the player)
     python tools/contained.py @keep.txt    (one argument per line, such as --keep=*CNS*)"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
from fnmatch import fnmatchcase
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # python3 -I leaves the script's folder out.
import install  # noqa: E402

STEAM = Path(r'C:\Program Files (x86)\Steam\steamapps\common\StellarBlade')
GAME = STEAM if sys.platform == 'win32' else install.GAME
LAUNCH = 'steam://rungameid/3489700'  # Stellar Blade's Steam app id.
MODS = 'SB/Binaries/Win64/ue4ss/Mods'
PAK_FOLDERS = ('SB/Content/Paks/~mods', 'SB/Content/Paks/LogicMods')
# UE4SS's own mods: Console (two), CheatManager, LineTrace, BPML, BPModLoader and Keybinds.
BUILT_INS = ('CheatManagerEnablerMod', 'ConsoleCommandsMod', 'ConsoleEnablerMod', 'LineTraceMod',
             'BPML_GenericFunctions', 'BPModLoaderMod', 'Keybinds')
# SBO's and SP's paks and pak folders in ~mods: never moved.
OURS = ('zSBO_*', 'zMXIII_P.*', 'zNGMSpike_P.*', 'SBO*', 'SurvivalProtocol*', 'RoguelikeMode_P.*')
VORTEX = ('vortex.deployment.*',)  # Vortex's record of what it deployed: it stays, so Vortex sees its folder as before.
STATE = 'SBO-contained'  # In the game folder, outside SB/Content/Paks: the game mounts no pak there.
PARKED = 'SBO-parked'  # SBO's own files while the game runs without it (the normal launch). Also outside Paks.
LISTS = ('mods.txt', 'mods.json')  # UE4SS's mod lists: saved, then rewritten.
STARTS_WITHIN = 300  # Seconds Steam may take to start the game.
POLL = 5
GONE_FOR = 30  # Seconds without a game process before the run counts as over.


def running_game():
    if sys.platform != 'win32': return install.running_game()
    # Bytes: its "no tasks" line is in the language and code page of this Windows.
    # CREATE_NO_WINDOW: under pythonw each tasklist would flash a console window.
    return b'SB-Win64' in subprocess.run(['tasklist', '/NH', '/FI', 'IMAGENAME eq SB-Win64*'], capture_output=True,
                                         check=True, creationflags=subprocess.CREATE_NO_WINDOW).stdout


def kept(name, patterns):
    return any(fnmatchcase(name.lower(), pattern.lower()) for pattern in patterns)


def plan(game, keep=(), keep_mods=()):
    """The moves of a contained run, as [from, to] relative to game, and the UE4SS mods left on."""
    moves = []
    for folder in PAK_FOLDERS:
        if not (game / folder).is_dir(): continue
        for entry in sorted((game / folder).iterdir()):
            if not kept(entry.name, (*OURS, *VORTEX, *keep)):
                rel = entry.relative_to(game).as_posix()
                moves.append([rel, f'{STATE}/stash/{rel}'])
    on = sorted({install.NAME, *BUILT_INS, *keep_mods})
    for flag in sorted((game / MODS).glob('*/enabled.txt')):
        if flag.parent.name not in on:
            rel = flag.relative_to(game).as_posix()
            moves.append([rel, f'{STATE}/stash/{rel}'])
    return moves, on


def contained_txt(text, on):
    """mods.txt with every mod line set to 1 for the mods in on, 0 for the others. Comments, order and the blank
    lines stay: Keybinds stays last."""
    lines = []
    for line in text.splitlines():
        name, colon, _ = line.partition(':')
        if colon and name.strip() and not line.lstrip().startswith(';'):
            line = f'{name.strip()} : {int(name.strip() in on)}'
        lines.append(line)
    return '\n'.join(lines) + '\n'


def contained_json(text, on):
    """mods.json with mod_enabled true only for the mods in on."""
    mods = json.loads(text)
    for mod in mods: mod['mod_enabled'] = mod.get('mod_name') in on
    return json.dumps(mods, indent=4) + '\n'


def switched(name, text, mod, value):
    """The mods.txt or mods.json text with only mod's line set to value."""
    if name == 'mods.json':
        mods = json.loads(text)
        for entry in mods:
            if entry.get('mod_name') == mod: entry['mod_enabled'] = value
        return json.dumps(mods, indent=4) + '\n'
    lines = [f'{mod} : {int(value)}' if line.partition(':')[0].strip() == mod and ':' in line
             and not line.lstrip().startswith(';') else line for line in text.splitlines()]
    return '\n'.join(lines) + '\n'


def sbo_entries(game):
    """SBO's files in the game, relative to it: its and SP's paks and pak folders, and the mod's enabled.txt."""
    rels = [entry.relative_to(game).as_posix() for folder in PAK_FOLDERS if (game / folder).is_dir()
            for entry in sorted((game / folder).iterdir()) if kept(entry.name, OURS) and not kept(entry.name, VORTEX)]
    flag = game / MODS / install.NAME / 'enabled.txt'
    return rels + ([flag.relative_to(game).as_posix()] if flag.is_file() else [])


def park(game, dry_run=False):
    """Takes SBO out of the normal setup: moves sbo_entries() into PARKED and turns SBO off in the mod lists. A parked
    copy already there is an older build: the one in place replaces it."""
    for rel in sbo_entries(game):
        print(f'{"Dry run: would park" if dry_run else "Park"} {rel} -> {PARKED}/{rel}')
        if dry_run: continue
        dest = game / PARKED / rel
        if dest.is_dir(): shutil.rmtree(dest)
        dest.parent.mkdir(parents=True, exist_ok=True)
        os.replace(game / rel, dest)
    for name in LISTS:
        path = game / MODS / name
        if path.is_file():
            text = path.read_text(encoding='utf-8-sig')
            if (new := switched(name, text, install.NAME, False)) != text:
                print(f'{"Dry run: would turn" if dry_run else "Turn"} {install.NAME} off in {MODS}/{name}')
                if not dry_run: path.write_bytes(new.encode())


def unpark(game, dry_run=False):
    """Puts the parked SBO back in place for a contained run. An entry already in place (a newer install) stays and
    its parked copy is dropped."""
    parked = game / PARKED
    rels = [entry.relative_to(parked).as_posix() for folder in PAK_FOLDERS if (parked / folder).is_dir()
            for entry in sorted((parked / folder).iterdir())]
    if (parked / MODS / install.NAME / 'enabled.txt').is_file(): rels.append(f'{MODS}/{install.NAME}/enabled.txt')
    for rel in rels:
        if (game / rel).exists():
            print(f'{rel} is in place (a newer install): {"would drop" if dry_run else "dropping"} its parked copy')
            if not dry_run:
                shutil.rmtree(parked / rel) if (parked / rel).is_dir() else (parked / rel).unlink()
            continue
        print(f'{"Dry run: would unpark" if dry_run else "Unpark"} {PARKED}/{rel} -> {rel}')
        if not dry_run:
            (game / rel).parent.mkdir(parents=True, exist_ok=True)
            os.replace(parked / rel, game / rel)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def contain(game, keep=(), keep_mods=(), dry_run=False):
    """Saves the mod lists, writes the contained ones and moves the entries of plan() into the stash. state.json is
    written before the first change, so --restore can undo a run that stopped halfway."""
    state = game / STATE
    if (state / 'state.json').is_file(): sys.exit(f'A contained run is still set up: run --restore first ({state})')
    if not (game / MODS).is_dir(): sys.exit(f'No UE4SS Mods folder at {game / MODS}. Is --game the Stellar Blade folder?')
    moves, on = plan(game, keep, keep_mods)
    lists = {}
    for name in LISTS:
        path = game / MODS / name
        if path.is_file():
            text = path.read_text(encoding='utf-8-sig')
            lists[name] = (text, (contained_txt if name == 'mods.txt' else contained_json)(text, on))
    word = 'Dry run: would move' if dry_run else 'Move'
    for source, dest in moves: print(f'{word} {source} -> {dest}')
    for name, (old, new) in lists.items():
        print(f'{"Dry run: would save and rewrite" if dry_run else "Rewrite"} {MODS}/{name}')
        if name == 'mods.txt':
            for before, after in zip(old.splitlines(), new.splitlines()):
                if before.strip() != after.strip(): print(f'  {before.strip()}  ->  {after}')
    print(f'UE4SS mods left on: {", ".join(on)}')
    print(f'{len(moves)} moves. Kept in place: SBO and SP paks, Vortex deployment files'
          f'{", " + ", ".join(keep) if keep else ""}.')
    if dry_run:
        unpark(game, True)
        return moves
    if running_game(): sys.exit(install.CLOSE_GAME)
    (state / 'saved').mkdir(parents=True, exist_ok=True)
    for name, (old, _) in lists.items(): shutil.copy2(game / MODS / name, state / 'saved' / name)
    record = {'moves': moves, 'written': {name: sha(new.encode()) for name, (_, new) in lists.items()},
              'started': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())}
    (state / 'state.json.tmp').write_text(json.dumps(record, indent=1), encoding='utf-8')
    os.replace(state / 'state.json.tmp', state / 'state.json')
    unpark(game)
    for source, dest in moves:
        (game / dest).parent.mkdir(parents=True, exist_ok=True)
        os.replace(game / source, game / dest)
    for name, (_, new) in lists.items(): (game / MODS / name).write_bytes(new.encode())
    print(f'Contained: {len(moves)} entries in {state / "stash"}')
    return moves


def restore(game, dry_run=False):
    """Puts back every moved entry and the saved mod lists. Never overwrites an entry that is back in place. Removes
    SBO-contained only when nothing is left in its stash. True when all went back."""
    state = game / STATE
    if not (state / 'state.json').is_file():
        print(f'Nothing to restore: no {STATE}/state.json in {game}')
        return True
    if not dry_run and running_game(): sys.exit(install.CLOSE_GAME)
    record = json.loads((state / 'state.json').read_text(encoding='utf-8'))
    left = []
    for source, dest in reversed(record['moves']):
        if not (game / dest).exists(): continue  # Never moved: the run stopped before it.
        if (game / source).exists():
            left.append(dest)
            print(f'Both exist, left in the stash: {dest} (in place: {source}). Compare them, then delete one.')
            continue
        print(f'{"Dry run: would move back" if dry_run else "Move back"} {dest} -> {source}')
        if not dry_run:
            (game / source).parent.mkdir(parents=True, exist_ok=True)
            os.replace(game / dest, game / source)
    for name, written in record['written'].items():
        path, saved = game / MODS / name, state / 'saved' / name
        # Neither the contained list nor the saved one (a run that stopped before rewriting it): someone changed it.
        if path.is_file() and sha(path.read_bytes()) not in (written, sha(saved.read_bytes())):
            print(f'{MODS}/{name} changed during the contained run: that version is kept as {STATE}/changed/{name}')
            if not dry_run:
                (state / 'changed').mkdir(exist_ok=True)
                shutil.copy2(path, state / 'changed' / name)
                left.append(f'{STATE}/changed/{name}')
        print(f'{"Dry run: would restore" if dry_run else "Restore"} {MODS}/{name}')
        if not dry_run: shutil.copy2(saved, path)
    park(game, dry_run)  # The normal setup runs without SBO.
    if dry_run: return not left
    if left:
        (state / 'state.json').rename(state / f'state.restored-{time.strftime("%Y%m%dT%H%M%SZ", time.gmtime())}.json')
        print(f'Restored, except {len(left)} entries left in {state}: see above.')
        return False
    shutil.rmtree(state)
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
    print('The game runs. Everything is put back once it exits (Ctrl+C here: run --restore after it).', flush=True)
    gone = 0  # The game can exit and come back once while it starts: only a long absence ends the run.
    while gone < GONE_FOR:
        sleep(POLL)
        gone = 0 if running_game() else gone + POLL
    return True


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter,
                                     fromfile_prefix_chars='@')
    parser.add_argument('--game', type=Path, default=GAME, help='Stellar Blade folder (default: %(default)s)')
    parser.add_argument('--keep', action='append', default=[], metavar='PATTERN',
                        help='also keep the ~mods or LogicMods entries whose name matches, case ignored, such as '
                             '"*CNS*" (repeatable)')
    parser.add_argument('--keep-mod', action='append', default=[], metavar='NAME',
                        help='also leave this UE4SS mod on, such as CNSToggle (repeatable)')
    parser.add_argument('--restore', action='store_true', help='put the normal setup back after a crash or a kill')
    parser.add_argument('--park', action='store_true',
                        help='take SBO out of the normal setup now, such as after an install (a restore does it too)')
    parser.add_argument('--dry-run', action='store_true', help='print every move, change nothing, start nothing')
    args = parser.parse_args(argv)
    if args.restore: return restore(args.game, args.dry_run)
    if args.park:
        if not args.dry_run and running_game(): sys.exit(install.CLOSE_GAME)
        return park(args.game, args.dry_run)
    if running_game(): sys.exit(install.CLOSE_GAME)
    contain(args.game, args.keep, args.keep_mod, args.dry_run)
    if args.dry_run: return
    try:
        if not launch_and_wait(): print(f'The game did not start within {STARTS_WITHIN} s.')
    except KeyboardInterrupt:
        sys.exit('Stopped. Once the game is closed, run: python tools/contained.py --restore')
    if not restore(args.game): sys.exit(f'Restored, except some entries left in {args.game / STATE}: see the log.')


LOG = Path.home() / 'SBO-launcher.log'  # Where a run without a window (pythonw) writes what it did.


def alert(text):
    """A Windows message box: the only thing a run without a window shows."""
    import ctypes
    ctypes.windll.user32.MessageBoxW(None, text, 'Stellar Blade Online', 0x30)  # MB_ICONWARNING


def windowless(argv=None, log=LOG, show=alert):
    """main() for pythonw, which has no console: its output goes to log, a stop or an incomplete restore shows a
    message box. A clean run shows nothing."""
    with open(log, 'w', encoding='utf-8') as out:
        sys.stdout = sys.stderr = out
        try:
            main(argv)
        except SystemExit as stop:
            if stop.code not in (None, 0): show(f'{stop.code}\n\nLog: {log}')
        except Exception as error:  # Shown, not lost: nobody sees a traceback without a console.
            print(repr(error))
            show(f'The SBO launcher failed: {error!r}\nRun: python tools/contained.py --restore\n\nLog: {log}')


if __name__ == '__main__':
    windowless() if sys.stdout is None else main()
