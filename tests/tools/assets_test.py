#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""The paks of assets/ (Git LFS) and assets/manifest.json: every pak has its line and matches it, pulled or not. Then
tools/install.py's checks and --assets on fake assets and a fake game folder in a temporary directory.
Run: python3 tests/tools/assets_test.py"""
import contextlib
import hashlib
import io
import json
import re
import subprocess
import sys
import tempfile
import types
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import install  # noqa: E402

install.running_game = lambda: False  # The real check would fail this test while Stellar Blade runs.
install.LINUX_ONLY = ()  # No test runs from here: on Windows their names would be in main's output.
KINDS = ('.pak', '.ucas', '.utoc', '.7z', '.png', '.bk2')  # .png: SP's menu icons and backgrounds; .bk2: title movie


def run(fn, *args):
    """(exit code or sys.exit message, stdout + stderr) of fn(*args)."""
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        try:
            code = fn(*args)
        except SystemExit as stop:
            code = stop.code
    return code, out.getvalue()


def pointer(data):
    """Git LFS's pointer file for these bytes."""
    return (f'{install.LFS_POINTER.decode()}oid sha256:{hashlib.sha256(data).hexdigest()}\n'
            f'size {len(data)}\n').encode()


# 1. The repository: assets/manifest.json lists every pak and SP picture under assets/ and nothing else. Each file matches its line:
# a pulled pak by its bytes, a pointer (a clone without Git LFS) by the oid and size it names. Every listed path is
# under assets/sbo/SB/ or assets/sp/SB/, has a version and goes through Git LFS. RoguelikeMode_P is never listed.
manifest = json.loads(install.ASSETS_MANIFEST.read_text(encoding='utf-8'))
found = sorted(p.relative_to(install.ASSETS).as_posix() for p in install.ASSETS.rglob('*') if p.suffix in KINDS)
assert sorted(manifest) == found, (sorted(set(found) - set(manifest)), sorted(set(manifest) - set(found)))
for rel, line in manifest.items():
    assert re.fullmatch(r'(sbo|sp)/SB/[^\s]+', rel) and set(line) == {'sha256', 'size', 'version'}, (rel, line)
    assert 'RoguelikeMode_P' not in rel, f'{rel}: its 14 full SB tables never ship'
    assert re.fullmatch(r'[0-9a-f]{64}', line['sha256']) and line['size'] > 0 and line['version'], (rel, line)
    data = (install.ASSETS / rel).read_bytes()
    if data.startswith(install.LFS_POINTER):
        assert f'oid sha256:{line["sha256"]}\nsize {line["size"]}\n' in data.decode(), f'{rel}: pointer differs'
    else:
        assert len(data) == line['size'] and hashlib.sha256(data).hexdigest() == line['sha256'], f'{rel} differs'
# The paths go through stdin: together they are longer than a command line of Windows takes (32767 characters).
# As bytes: text mode would end each path with \r there.
attrs = subprocess.run(['git', 'check-attr', '--stdin', 'filter'], cwd=ROOT, capture_output=True,
                       input='\n'.join(f'assets/{rel}' for rel in manifest).encode())
if attrs.returncode:
    print(f'assets_test: Git LFS attributes not checked: git check-attr failed ({attrs.stderr.decode().strip()})')
else:
    assert attrs.stdout.count(b': filter: lfs\n') == len(manifest), attrs.stdout.decode()
assert install.asset_names('sbo') and install.asset_names('sp')
# assets/sp holds every file of the SP assets archive (tools/sp/assets/pack.py): its paks, icons and backgrounds.
sys.path.insert(0, str(ROOT / 'tools' / 'sp' / 'assets'))
import pack  # noqa: E402
assert pack.collect(install.ASSETS / 'sp') == sorted(install.asset_names('sp')), 'assets/sp differs from pack.py'
# Matrix XIII's test area pak is kept in assets/sbo, never in the release zip.
assert any(Path(rel).name.startswith('zMXIII_P.') for rel in install.asset_names('sbo'))
assert not any(Path(rel).name.startswith('zMXIII_P.') for rel in install.zip_assets())
# Aria's, Adam's and Lily's voices, the title movie and the title music likewise.
for name in ('zSBO_AriaVoice_P.', 'zSBO_AdamVoice_P.', 'zSBO_LilyVoice_P.', 'zSBO_Arrival_P.', 'zSBO_Title_P.',
             'SBO_Title.bk2'):
    assert any(Path(rel).name.startswith(name) for rel in install.asset_names('sbo')), name
    assert not any(Path(rel).name.startswith(name) for rel in install.zip_assets()), name
# Each voice pak holds every wave its lengths.lua names. A wave the pak lacks plays nothing (Aria's Online lines, 2026-12-22).
# The .utoc keeps the waves' names as plain text. A pointer (a clone without Git LFS) has none to read.
for pak, tables in (('Aria', ('fight/classes/trainer',)), ('Adam', ('story/adam/voice',)),
                    ('Lily', ('online/tour/voice', 'world/areas'))):
    toc = (install.ASSETS / f'sbo/SB/Content/Paks/~mods/SBO{pak}Voice/zSBO_{pak}Voice_P.utoc').read_bytes()
    if toc.startswith(install.LFS_POINTER):
        print(f'assets_test: the waves of zSBO_{pak}Voice_P not checked: Git LFS file not pulled')
        continue
    for table in tables:
        text = (ROOT / 'mod/StellarBladeOnline/Scripts' / table / 'lengths.lua').read_text(encoding='utf-8')
        waves = set(re.findall(r'^\W*(SBO_\w+)\W*=', text, re.M))
        assert waves, table
        lacks = sorted(wave for wave in waves if not re.search(rf'{wave}\W'.encode(), toc))
        assert not lacks, f'zSBO_{pak}Voice_P lacks {len(lacks)} of the {len(waves)} waves of {table}: {lacks}'
# INSTALL.md ships in the zip: its Install, Off and Uninstall sections name each pak the zip carries (and their
# ~mods subfolders), or zip players keep them loaded after they turn the mod off or remove it.
guide = (ROOT / 'INSTALL.md').read_text(encoding='utf-8').split('\n## ')
for title in ('Install\n', 'Uninstall\n'):
    text = next(part for part in guide if part.startswith(title))
    for rel in install.zip_assets():
        if not rel.startswith('SB/Content/Paks/~mods/'):  # The title movie: named with its folder.
            assert f'`{Path(rel).name}`' in text and Path(rel).parent.as_posix() in text, (title, rel)
            continue
        folder = Path(rel).parent.relative_to('SB/Content/Paks/~mods').as_posix()
        assert f'`{Path(rel).stem}`' in text and (folder == '.' or folder in text), (title, rel)
off = next(part for part in guide if part.startswith('Turn the mod off or on\n'))
assert 'paks in `SB/Content/Paks/~mods` stay installed' in off, off

with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    assert not tmp.resolve().is_relative_to('/mnt')  # Never the real game folder.
    install.ASSETS, install.ASSETS_MANIFEST = tmp / 'assets', tmp / 'assets/manifest.json'
    install.BACKUPS = tmp / 'backups'
    paks = {'sbo/SB/Content/Paks/~mods/zSBO_Test.pak': b'sbo pak', 'sbo/SB/Content/Paks/~mods/zSBO_Test.ucas': b'u',
            'sp/SB/Content/Paks/~mods/SurvivalProtocolAudio/zSBO_SPAudio_P.ucas': b'sp audio'}

    def put(files):
        for rel, data in files.items():
            (install.ASSETS / rel).parent.mkdir(parents=True, exist_ok=True)
            (install.ASSETS / rel).write_bytes(data)

    put(paks)
    install.ASSETS_MANIFEST.write_text(json.dumps({rel: {'sha256': hashlib.sha256(data).hexdigest(), 'size': len(data),
                                                         'version': 'v'} for rel, data in paks.items()}))

    # 2. asset_files: {path under the game folder: sha256} of one set, each pak checked against its line.
    assert install.asset_files('sbo') == {rel.split('/', 1)[1]: hashlib.sha256(data).hexdigest()
                                          for rel, data in paks.items() if rel.startswith('sbo/')}
    assert install.asset_names('sp') == ['SB/Content/Paks/~mods/SurvivalProtocolAudio/zSBO_SPAudio_P.ucas']

    # 3. test_lfs_pointer_refused: a pak checked out without Git LFS is its pointer. It stops with the commands to run.
    ucas = install.ASSETS / 'sbo/SB/Content/Paks/~mods/zSBO_Test.ucas'
    ucas.write_bytes(pointer(b'u'))
    assert run(install.asset_files, 'sbo')[0] == (f'{ucas} is a Git LFS pointer, not the pak: run git lfs install '
                                                  'then git lfs pull')
    ucas.write_bytes(b'U')  # Same size, other bytes.
    assert run(install.asset_files, 'sbo')[0] == (f'{ucas} differs from manifest.json: run git lfs pull, or check out '
                                                  'the file again')
    ucas.unlink()
    assert run(install.asset_files, 'sbo')[0] == f'No {ucas}: run git lfs pull'
    put(paks)

    # 4. main with --assets: the mod first, then the paks of both sets at their game paths; never with --zip or
    # --uninstall. A pointer stops it before the tests. A second run finds them all there. --uninstall backs up and
    # removes SBO's paks (and the hall lobby's) and leaves SP's.
    game = tmp / 'game'
    (game / 'SB/Binaries/Win64/ue4ss/Mods').mkdir(parents=True)
    (game / 'SB/Content/Paks').mkdir(parents=True)
    lobby = game / 'SB/Content/Paks/~mods/zSBO_Lobby.pak'
    lobby.parent.mkdir()
    lobby.write_bytes(b'lobby')

    def main(*args):
        return run(install.main, [*args, '--game', str(game)])

    def tests_ran(*args, **kwargs):
        raise AssertionError('main ran the tests')

    assert main('--assets', '--zip')[0] == 2 and main('--assets', '--uninstall')[0] == 2
    saved = install.subprocess, install.sanitizers, install.version, install.package
    try:
        install.subprocess = types.SimpleNamespace(run=tests_ran)
        ucas.write_bytes(pointer(b'u'))
        assert main('--assets')[0].endswith('is a Git LFS pointer, not the pak: run git lfs install then git lfs pull')
        put(paks)
        install.subprocess = types.SimpleNamespace(run=lambda *args, **kwargs: None, DEVNULL=None)
        install.sanitizers, install.version = (lambda: []), (lambda: 'v')
        install.package = lambda ver, dll, local: {'enabled.txt': b''}
        target = game / 'SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline'
        assert main('--assets', '--dry-run') == (None, f'Version: v\nDry run: would install 1 files into {target}\n'
                                                       f'Dry run: would install 2 pak files into {game} (0 already '
                                                       f'there)\nDry run: would install 1 pak files into {game} (0 '
                                                       'already there)\n')
        assert main('--assets') == (None, f'Version: v\nInstalled 1 files into {target}\nInstalled 2 pak files into '
                                          f'{game} (0 already there)\nInstalled 1 pak files into {game} (0 already '
                                          'there)\n')
        for rel, data in paks.items(): assert (game / rel.split('/', 1)[1]).read_bytes() == data, rel
        code, out = main('--assets')
        assert code is None and out.endswith(f'Installed 0 pak files into {game} (1 already there)\n'), out
    finally: install.subprocess, install.sanitizers, install.version, install.package = saved
    code, out = main('--uninstall')
    mods = game / 'SB/Content/Paks/~mods'
    assert code is None and out.startswith('Backed up 3 files into ') and (
        f'Removed {lobby}\nRemoved {mods / "zSBO_Test.pak"}\nRemoved {mods / "zSBO_Test.ucas"}\n') in out, out
    left = sorted(p.relative_to(game).as_posix() for p in (game / 'SB/Content').rglob('*') if p.is_file())
    assert left == ['SB/Content/Paks/~mods/SurvivalProtocolAudio/zSBO_SPAudio_P.ucas'], left


print('assets_test: ok')
