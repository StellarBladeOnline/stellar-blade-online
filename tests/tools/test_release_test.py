#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/test_release.py with git, gh, the tests and the build faked. Nothing leaves this machine. The game is a folder
made here. Run: python3 tests/tools/test_release_test.py"""
import contextlib
import importlib.util
import io
import json
import re
import shutil
import sys
import tempfile
import types
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import install  # noqa: E402
import test_release as tool  # noqa: E402

spec = importlib.util.spec_from_file_location('install_real', ROOT / 'tools/install.py')
real = importlib.util.module_from_spec(spec)  # Case 11's own copy: the cases before it fake running_game.
spec.loader.exec_module(real)

TAG, HEAD = 'test-2026-12-12', 'a' * 40


def run(*argv):
    """(exit message or None, stdout) of the tool's main."""
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        try:
            code = tool.main([str(arg) for arg in argv])
        except SystemExit as stop:
            code = stop.code
    return code, out.getvalue()


class Fake:
    """git and gh: every command is recorded, the GitHub release is made by gh release create."""

    def __init__(self, remote=HEAD, tags='', status='', digest=None):
        self.remote, self.tags, self.status, self.digest = remote, tags, status, digest
        self.calls, self.releases, self.files, self.head = [], [], {}, HEAD

    def __call__(self, *args):
        args = [str(arg) for arg in args]
        self.calls.append(' '.join(args[:3]))
        if args[:2] == ['git', 'fetch']: assert '--tags' in args  # next_tag needs the other testers' tags.
        if args[:2] == ['git', 'status']: return self.status
        if args[:2] == ['git', 'rev-parse']: return self.head if args[2] == 'HEAD' else self.remote
        if args[:3] == ['git', 'tag', '--list']: return self.tags
        if args[:2] == ['git', 'log']: return '1760000000'
        if args[:2] == ['git', 'push']: self.pushed = args[3]
        if args[:2] == ['gh', 'api']: return json.dumps(self.releases)
        if args[:3] == ['gh', 'release', 'create']:
            path = Path(args[4])
            self.create, self.files[args[3]] = args, path.read_bytes()
            self.releases.append({'tag_name': args[3], 'draft': '--draft' in args, 'assets': [
                {'name': path.name, 'size': path.stat().st_size, 'digest': self.digest or f'sha256:{install.sha256(path)}'}]})
        if args[:3] == ['gh', 'release', 'download']:
            (Path(args[args.index('--dir') + 1]) / tool.zip_name(args[3])).write_bytes(self.files[args[3]])
        return ''


def fake(**kw):
    tool.run = Fake(**kw)
    return tool.run


with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    tool.WORK, install.BACKUPS, install.ASSETS = tmp / 'work', tmp / 'backups', tmp / 'assets'
    install.running_game = lambda: False
    pak, sp = 'SB/Content/Paks/~mods/zSBO_New.pak', f'{install.ZIP_DIR}/{install.SP_FOLDER}/icon.png'
    for kind, rel in (('sbo', pak), ('sp', sp)):
        (install.ASSETS / kind / rel).parent.mkdir(parents=True)
        (install.ASSETS / kind / rel).write_bytes(rel.encode())
    install.asset_files = lambda kind: {pak if kind == 'sbo' else sp: ''}
    ran = []
    install.run_tests = lambda: ran.append('tests')
    install.build_dll = lambda ver: ran.append(ver) or tmp / 'dll'
    install.package = lambda ver, dll: {'Scripts/version.lua': f"return '{ver}'\n".encode(), 'enabled.txt': b'',
                                        'StellarBladeOnline.dll': b'dll'}
    install.subjects = lambda: []
    tool.included = lambda commit: [{'number': 7, 'title': 'feat(x): y'}]
    tool.time = type('time', (), {'strftime': lambda form: '2026-12-12'})

    # 1. A day's tags: the plain one, then -2 and up.
    assert tool.next_tag('2026-12-12', []) == TAG and tool.next_tag('2026-12-12', [TAG, f'{TAG}-2']) == f'{TAG}-3'

    # 2. A dirty tree or a HEAD that is not origin/test-all stops the cut before the tests.
    fake(status=' M x')
    assert run('cut')[0].startswith('A test release needs a clean tree')
    fake(remote='b' * 40)
    assert run('cut')[0].startswith('HEAD is not origin/test-all') and ran == []

    # 3. A dry run builds the zip. It makes no tag, pushes nothing and makes no release.
    commands = fake(remote='b' * 40)
    code, out = run('cut', '--dry-run')
    assert code is None and ran == ['tests', TAG] and (tool.WORK / tool.zip_name(TAG)).is_file(), (code, out)
    assert not {'git push origin', 'gh release create'} & set(commands.calls), commands.calls

    # 4. A cut tags the commit, pushes the tag, then makes a draft with the zip. The next one that day is -2.
    commands = fake()
    code, out = run('cut', '--test', 'Kill Tachy')
    assert code is None, (code, out)
    order = [call for call in commands.calls if call in ('git push origin', 'gh release create')]
    assert order == ['git push origin', 'gh release create'] and commands.pushed == f'{HEAD}:refs/tags/{TAG}', order
    assert {'--draft', '--prerelease', '--verify-tag'} <= set(commands.create), commands.create
    text = (tool.WORK / tool.zip_name(TAG)).with_suffix('.md').read_text(encoding='utf-8')
    assert 'Kill Tachy' in text and '- #7 feat(x): y' in text
    assert f'`tools\\install-test.bat {TAG}`' in text and HEAD in text, text
    kept = commands
    commands = fake(tags=TAG)
    assert run('cut')[0] is None and commands.create[3] == f'{TAG}-2'

    # 5. An upload GitHub holds with another SHA-256 is reported.
    fake(digest='sha256:' + '0' * 64)
    assert 'differs from' in run('cut')[0]

    # 5b. A commit made or a file changed during the build stops the cut before the tag.
    commands = fake()
    for change in ({'head': 'c' * 40}, {'status': ' M x'}):
        commands = fake()
        install.run_tests = lambda: vars(commands).update(change)
        assert run('cut')[0].startswith('The tree changed') and 'git push origin' not in commands.calls
    install.run_tests = lambda: None

    # 6. install needs UE4SS's Mods folder and a closed game, lists the releases without a tag, refuses an unknown one.
    tool.run = kept
    game = tmp / 'game'
    assert run('install', TAG, '--game', game)[0].startswith('No UE4SS Mods folder')
    mods, paks = game / 'SB/Binaries/Win64/ue4ss/Mods', game / 'SB/Content/Paks/~mods'
    target = mods / install.NAME
    (target / install.SP_FOLDER).mkdir(parents=True)
    paks.mkdir(parents=True)
    install.running_game = lambda: True
    assert run('install', TAG, '--game', game)[0] == install.CLOSE_GAME
    install.running_game = lambda: False
    assert run('install') == (None, f'{TAG} draft\n')
    assert run('install', 'test-2026-01-01', '--game', game)[0].startswith('No test release test-2026-01-01')
    assert run('install', 'v0.12.1', '--game', game)[0] == 2

    # 7. A dry run changes nothing in the game. The install then replaces the old build and removes its stale files,
    # with a backup. The player's files, mods.txt and other mods stay. A pak of another SBO build is named.
    before = {'mods.txt': b'Other : 1\n', f'{install.NAME}/sbo-settings.txt': b'mine',
              f'{install.NAME}/old.lua': b'old',
              f'{install.NAME}/{install.MANIFEST}': b'old.lua\n',
              f'{install.NAME}/{install.SP_FOLDER}/progress.txt': b'progress'}
    for rel, data in before.items(): (mods / rel).write_bytes(data)
    (paks / 'zSBO_Old_P.pak').write_bytes(b'old pak')
    (paks / 'Other.pak').write_bytes(b'other')
    shutil.rmtree(tool.WORK)
    code, out = run('install', TAG, '--game', game, '--dry-run')
    assert code is None and 'Downloading' in out, (code, out)
    assert {p.relative_to(mods).as_posix(): p.read_bytes() for p in mods.rglob('*') if p.is_file()} == before
    code, out = run('install', TAG, '--game', game)
    assert code is None and 'Downloading' not in out, (code, out)  # The checked zip is kept.
    assert (target / 'Scripts/version.lua').read_text() == f"return '{TAG}'\n"
    assert (game / pak).read_bytes() == pak.encode() and (game / sp).read_bytes() == sp.encode()
    assert not (target / 'old.lua').exists() and [p.name for p in install.BACKUPS.rglob('old.lua')] == ['old.lua']
    for rel in ('mods.txt', f'{install.NAME}/sbo-settings.txt', f'{install.NAME}/{install.SP_FOLDER}/progress.txt'):
        assert (mods / rel).read_bytes() == before[rel], rel
    assert install.SP_FOLDER not in (target / install.MANIFEST).read_text()
    assert re.findall(r'left there: .*?(\w+\.pak)', out) == ['zSBO_Old_P.pak'], out
    assert not (tool.WORK / 'unpacked').exists()

    # 8. A download with other bytes, and a zip of another build, change nothing in the game.
    shutil.rmtree(tool.WORK)
    good, kept.files[TAG] = kept.files[TAG], b'damaged'
    (target / 'Scripts/version.lua').write_text('untouched')
    assert 'does not have the SHA-256' in run('install', TAG, '--game', game)[0]
    (tmp / 'other.zip').write_bytes(good)
    code, out = run('install', f'{TAG}-9', '--zip', tmp / 'other.zip', '--game', game)
    assert code.endswith(f'is not the build {TAG}-9'), code
    assert (target / 'Scripts/version.lua').read_text() == 'untouched'

    for name in (f'{install.ZIP_DIR}/../evil', 'evil', f'{install.ZIP_DIR}/C:/evil', f'{install.ZIP_DIR}//evil'):
        with zipfile.ZipFile(tmp / 'bad.zip', 'w') as archive: archive.writestr(name, b'')
        assert run('install', TAG, '--zip', tmp / 'bad.zip', '--game', game)[0].endswith(f'it holds {name}'), name
    kept.releases[0]['assets'] = []
    assert 'its upload did not finish' in run('install', TAG, '--game', game)[0]

    # 9. No test release reaches Nexus: the upload job runs for v* tags only.
    job = (ROOT / '.github/workflows/nexus-upload.yml').read_text(encoding='utf-8').split('jobs:', 1)[1]
    assert """    if: >-
      github.repository == 'StellarBladeOnline/stellar-blade-online' &&
      startsWith(github.event.release.tag_name || inputs.tag, 'v')
""" in job

# 10. Every pak name of assets/manifest.json is one the leftover check knows.
names = [Path(rel).name for rel in json.loads((ROOT / 'assets/manifest.json').read_text(encoding='utf-8'))]
assert [n for n in names if n.endswith(('.pak', '.ucas', '.utoc')) and not tool.OURS.fullmatch(n)] == []

# 11. Windows' tasklist answers in its own language and code page.
real.sys = types.SimpleNamespace(platform='win32')
for said, running in ((b'INFORMATION : aucune t\x83che', False), (b'ausgef\x81hrt', False),
                      (b'SB-Win64-Shipping.exe  8612 Console', True)):
    real.subprocess = types.SimpleNamespace(run=lambda *args, **kw: types.SimpleNamespace(stdout=said))
    assert real.running_game() is running, said

# 12. The tests left out on Windows are there: a renamed one must not stay left out under its old name.
assert [name for name in install.LINUX_ONLY if not (ROOT / name).is_file()] == []

print('test_release_test: ok')
