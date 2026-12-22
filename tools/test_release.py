#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Test releases: the same build of test-prs on every tester's PC. docs/dev/test-releases.md explains them.
cut: runs the tests, builds test-prs's commit, tags it test-<date>, then attaches the zip to a draft release on that
tag. A draft is only visible to people with write access. The zip holds the mod and every pak of assets/ (SBO's and
SP's). With --dry-run it stops after the zip: no tag, nothing sent.
install: downloads the zip of a test release with gh, checks its SHA-256 and installs it. No build. Without a tag it
lists the test releases.
Run: python3 tools/test_release.py cut [--test TEXT] [--dry-run]
     python3 tools/test_release.py install [TAG] [--game FOLDER] [--zip PATH] [--dry-run]"""
import argparse
import json
import re
import shutil
import subprocess
import sys
import time
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # python3 -I leaves the script's folder out.
import install  # noqa: E402

REPO = 'StellarBladeOnline/stellar-blade-online'
BRANCH = 'test-prs'
WORK = install.ROOT / 'build/test-releases'  # The zips, built or downloaded: on disk, git-ignored.
STEAM = Path(r'C:\Program Files (x86)\Steam\steamapps\common\StellarBlade')
GAME = STEAM if sys.platform == 'win32' else install.GAME
TAG = re.compile(r'test-\d{4}-\d\d-\d\d(-\d+)?')
OURS = re.compile(r'(zSBO_|zMXIII_P|zNGMSpike_P|SurvivalProtocol|RoguelikeMode_P).*\.(pak|ucas|utoc)')  # SBO's and SP's paks.


def run(*args):
    """The command's stdout; a failure exits with its stderr."""
    done = subprocess.run([str(arg) for arg in args], cwd=install.ROOT, capture_output=True, text=True,
                          encoding='utf-8')
    if done.returncode: sys.exit(f'{" ".join(map(str, args))} failed: {done.stderr.strip()}')
    return done.stdout.strip()


def zip_name(tag):
    return f'{install.NAME}-{tag}.zip'


def releases():
    """{tag: (release, its zip's asset or None)} of the test releases, newest first. Drafts are in this list only for
    a gh login with write access."""
    found = {}
    for release in json.loads(run('gh', 'api', f'repos/{REPO}/releases?per_page=100')):
        tag = release['tag_name']
        if TAG.fullmatch(tag):
            found[tag] = release, next((a for a in release['assets'] if a['name'] == zip_name(tag)), None)
    return found


def next_tag(day, tags):
    """test-<day>, or test-<day>-2 and up when that tag exists: a test tag is never moved or used twice."""
    tag, n = f'test-{day}', 1
    while tag in tags:
        n += 1
        tag = f'test-{day}-{n}'
    return tag


def notes(tag, commit, sha, pulls, what):
    lines = [f'Test build of `{BRANCH}` at {commit}. Not a player release.', '', '**What to test**', '',
             what or 'Not given.', '', '**Open pull requests in it**', '',
             *([f'- #{pull["number"]} {pull["title"]}' for pull in pulls] or ['None.']), '',
             '**Install**', '', '```', f'python3 tools/test_release.py install {tag}', '```', '',
             f'On Windows: `tools\\install-test.bat {tag}`. The zip\'s SHA-256 is `{sha}`.']
    return '\n'.join(lines) + '\n'


def included(commit):
    """The open pull requests whose last commit is in commit. One pushed since it was merged here is left out."""
    pulls = json.loads(run('gh', 'pr', 'list', '-R', REPO, '--limit', '100', '--json', 'number,title,headRefOid'))
    return [pull for pull in pulls if subprocess.run(
        ['git', 'merge-base', '--is-ancestor', pull['headRefOid'], commit], cwd=install.ROOT,
        capture_output=True).returncode == 0]


def cut(args):
    if run('git', 'status', '--porcelain'): sys.exit('A test release needs a clean tree: commit first.')
    run('git', 'fetch', 'origin', f'+refs/heads/{BRANCH}:refs/remotes/origin/{BRANCH}', '--tags')
    commit = run('git', 'rev-parse', 'HEAD')
    if commit != run('git', 'rev-parse', f'refs/remotes/origin/{BRANCH}'):
        if not args.dry_run: sys.exit(f'HEAD is not origin/{BRANCH}: switch to {BRANCH}, then pull or push it first.')
        print(f'Dry run: HEAD is not origin/{BRANCH}, a real cut would stop here', flush=True)
    tag = next_tag(time.strftime('%Y-%m-%d'), run('git', 'tag', '--list', 'test-*').split())
    print(f'{tag}: {commit}', flush=True)
    paks = {rel: install.ASSETS / kind / rel for kind in ('sbo', 'sp') for rel in install.asset_files(kind)}
    install.run_tests()
    files = install.package(tag, install.build_dll(tag))
    when = int(run('git', 'log', '-1', '--format=%ct', commit))
    path = WORK / zip_name(tag)
    install.write_zip(path, files, install.changelog(tag, when, install.subjects()), when, paks)
    sha = install.sha256(path)
    print(f'Built {path}: {path.stat().st_size} bytes, sha256 {sha}', flush=True)
    if run('git', 'status', '--porcelain') or run('git', 'rev-parse', 'HEAD') != commit:
        sys.exit('The tree changed during the build: run the cut again.')
    text = path.with_suffix('.md')
    text.write_text(notes(tag, commit, sha, included(commit), args.test), encoding='utf-8')
    create = ['gh', 'release', 'create', tag, path, '--draft', '--prerelease', '--verify-tag', '--title',
              f'Test build {tag[5:]}', '--notes-file', text, '-R', REPO]
    if args.dry_run: return print(f'Dry run: would push the tag {tag}, then run: {" ".join(map(str, create))}')
    # No local tag first: when another tester took the name meanwhile, only this push fails and the next cut goes on.
    run('git', 'push', 'origin', f'{commit}:refs/tags/{tag}')
    print(f'Pushed the tag {tag}. Uploading the zip.', flush=True)
    run(*create)
    asset = releases().get(tag, (None, None))[1]
    if not asset or asset['digest'] != f'sha256:{sha}': sys.exit(f'The zip on the release {tag} differs from {path}')
    print(f'Draft release {tag} is ready, zip checked. Install it with: tools/test_release.py install {tag}')


def download(tag):
    """The release's zip in WORK, with the SHA-256 GitHub reports. One already there with it is not fetched again."""
    release, asset = releases().get(tag, (None, None))
    if not release: sys.exit(f'No test release {tag} for this gh login. Drafts need write access: gh auth status')
    if not asset: sys.exit(f'{tag} has no {zip_name(tag)}: its upload did not finish')
    path = WORK / zip_name(tag)
    if not (path.is_file() and f'sha256:{install.sha256(path)}' == asset['digest']):
        WORK.mkdir(parents=True, exist_ok=True)
        print(f'Downloading {path.name}: {asset["size"] // 1000000} MB', flush=True)
        run('gh', 'release', 'download', tag, '--pattern', path.name, '--dir', WORK, '--clobber', '-R', REPO)
        if f'sha256:{install.sha256(path)}' != asset['digest']:
            sys.exit(f'{path} does not have the SHA-256 GitHub reports: run the install again')
    return path


def install_zip(tag, path, game, dry_run):
    """Puts the zip's mod files and paks into game through tools/install.py's own steps, which back up what they
    replace. SP's folder in the mod folder holds the player's progress: its files go in as paks do, so no later
    install takes them for stale mod files."""
    mods = game / 'SB/Binaries/Win64/ue4ss/Mods'
    if not mods.is_dir(): sys.exit(f'No UE4SS Mods folder at {mods}. Is --game the Stellar Blade folder?')
    if not dry_run and install.running_game(): sys.exit(install.CLOSE_GAME)
    root, unpacked = f'{install.ZIP_DIR}/', WORK / 'unpacked'
    if unpacked.exists(): shutil.rmtree(unpacked)
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if bad := [name for name in names if not name.startswith('SB/') or ':' in name
                   or {'', '..'} & set(name.split('/'))]:
            sys.exit(f'{path} is no test release: it holds {bad[0]}')
        files = {name[len(root):]: archive.read(name) for name in names
                 if name.startswith(root) and not name.startswith(f'{root}{install.SP_FOLDER}/')}
        if files.get('Scripts/version.lua') != f"return '{tag}'\n".encode(): sys.exit(f'{path} is not the build {tag}')
        paks = [name for name in names if name.removeprefix(root) not in files]
        archive.extractall(unpacked, paks)
    target = mods / install.NAME
    if dry_run: print(f'Dry run: would install {len(files)} files into {target}')
    else: install.install_files(target, files)
    install.move_old(target, dry_run)
    install.install_sp(unpacked, {rel: install.sha256(unpacked / rel) for rel in paks}, game, dry_run, 'pak', 'Paks')
    shutil.rmtree(unpacked)
    folder = game / 'SB/Content/Paks/~mods'
    for pak in sorted(folder.rglob('*')):
        if not OURS.fullmatch(pak.name) or pak.relative_to(game).as_posix() in paks: continue
        print(f'Not part of {tag}, left there: {pak}. Move it away to test the same build.')
    for name in ('UE4SS.dll', 'ue4ss/UE4SS.dll'):
        if (dll := mods.parents[1] / name).is_file(): print(f'UE4SS.dll (not in the zip): sha256 {install.sha256(dll)}')
    print(f'{"Dry run: checked" if dry_run else "Installed"} {tag}: zip sha256 {install.sha256(path)}')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest='command', required=True)
    sub = commands.add_parser('cut', help=f'build {BRANCH} and put it on a new draft test release')
    sub.add_argument('--test', metavar='TEXT', help='what to test, for the release notes')
    sub.add_argument('--dry-run', action='store_true', help='test and build only: no tag, nothing sent')
    sub = commands.add_parser('install', help='install a test release into the game')
    sub.add_argument('tag', nargs='?', help='such as test-2026-12-12 (default: list the test releases)')
    sub.add_argument('--game', type=Path, default=GAME, help='Stellar Blade folder (default: %(default)s)')
    sub.add_argument('--zip', type=Path, help='a zip already on this PC: nothing is downloaded')
    sub.add_argument('--dry-run', action='store_true', help='download and check, change nothing in the game folder')
    args = parser.parse_args(argv)
    if args.command == 'cut': return cut(args)
    if not args.tag:
        for tag, (release, _) in releases().items(): print(tag, 'draft' if release['draft'] else 'published')
        return
    if not TAG.fullmatch(args.tag): parser.error(f'{args.tag} is not a test tag')
    install_zip(args.tag, args.zip or download(args.tag), args.game, args.dry_run)


if __name__ == '__main__':
    main()
