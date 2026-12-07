# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""pack.py - writes one archive with the Survival Protocol assets that SBO's online/modes/sp reads from the game
folder: the audio pak (tools/sp/audio/build.py), SP's music, outfit and condition paks, the menu icons and
backgrounds in ue4ss/Mods/StellarBladeOnline/SurvivalProtocol, SP's one folder inside SBO's. The archive is attached to
each release (and Nexus) beside the mod's zip. tools/install.py --sp-assets installs it. Every file of the archive but
the stamp sbo-assets.lua is also in assets/sp through Git LFS. The archive serves players and people without Git LFS. The source is a
local folder with the game's own paths (SB/...), such as an assets folder or a game folder (assets/sp/README.md). The
source's icons and backgrounds may sit in SP's old folder Mods/RoguelikeMode or in Mods/StellarBladeOnline/
SurvivalProtocol. The archive always puts them under the second.

  python3 -I tools/sp/assets/pack.py --version <text> --source <folder> [--out <file>] [--sevenzip <7z>]

--source has no default. assets/sp, pulled through Git LFS, is one such folder. The default archive is
build/SBO-SP-Assets-<version>.7z. SP's game tables pak RoguelikeMode_P stays out (PENDING): its 14 full SB tables never
ship. SBO adds SP's rows at run time. Runs and raids still need SP's condition pak zSBO_SPConditions_P
(tools/sp/conditions/build.py): the archive holds it in ~mods/SurvivalProtocolConditions. tools/install.py --sp-pak
installs it alone.

The archive holds the game's own paths (SB/...), like tools/install.py's release zip: unzipped into the game folder,
every file lands where SBO reads it. It also holds SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/SurvivalProtocol/
sbo-assets.lua, which names the version and each file's size and sha256. Vortex's Stellar Blade extension (1.3.x)
keeps only the paks of an archive that holds a .pak, flattened into one ~mods folder, unless the archive also holds a
.lua file and an SB folder: then its UE4SS Combo installer copies every file to its own path. The .lua file keeps this
archive in that installer, so the icons and backgrounds are installed too.
The archive is 7z, LZMA2 at the highest level, solid, without file times: the same files give the same bytes. The
archive's sha256 goes into <file>.sha256. 7-Zip tests the archive and its list must be the expected files.
It reads the source folder and never writes in it. A missing pak part, or a pattern that matches no file, stops it.
Only the icons and backgrounds that SBO loads go in (MEDIA_FILES). With SBO installed, SP's own menu never opens
(legacy/main.lua rlSboTitleOff): its key and pad glyphs and its shades are left out. The title video icons are left
out (the title videos are dropped from SP). So is reward_outfit_acc (the new menu shows the accessory versions in the
signature art). So are the round hz_ icons (legacy/hazards.lua shows the hzb_ plates) and the background layers
(ui/menu_view.lua loads them only when the tier's sp_menu_<tier>_1280x720.png is missing).
Also left out on purpose: survival_protocol_outfits.dekcns.json (legacy/spmenu.lua's syncOutfits writes it from the player's
unlocked outfits at each start: shipping it would overwrite them), SP's own Scripts, enabled.txt and beta.txt (SBO
runs its own copy of SP's scripts) and Announcer and Music (the audio pak plays those sounds)."""
import argparse
import fnmatch
import hashlib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SEVENZIP = shutil.which('7z') or shutil.which('7zz') or r'C:\Program Files\7-Zip\7z.exe'
MODS = 'SB/Content/Paks/~mods'
MEDIA = 'SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/SurvivalProtocol'  # SP's folder: the media's archive path.
OLD_MEDIA = 'SB/Binaries/Win64/ue4ss/Mods/RoguelikeMode'  # SP's own folder: a source may still hold the media there.
STAMP = f'{MEDIA}/sbo-assets.lua'
PAK = ('.pak', '.ucas', '.utoc')
# Each pak's three IO Store files.
# SP's game tables (arena waves, items, strings): 14 full SB tables that must not ship as they are. SBO adds SP's rows
# at run time. Never packed; tools/install.py --sp-tables copies a local copy for tests.
PENDING = f'{MODS}/RoguelikeMode_P'
PAKS = (
    f'{MODS}/SurvivalProtocolAudio/zSBO_SPAudio_P',           # voice, effects, run music (audio/player.lua)
    f'{MODS}/SurvivalProtocolMusic/SurvivalProtocolMusic_P',  # the camp jukebox's full tracks
    f'{MODS}/SurvivalProtocolOutfits/SurvivalProtocolOutfits_P',  # SP's reward outfits, every version
    f'{MODS}/SurvivalProtocolConditions/zSBO_SPConditions_P',  # SP's 39 condition assets (tools/sp/conditions/)
)
# (folder under the game folder, file name patterns): the files SBO loads. Each pattern must match a file.
MEDIA_FILES = (
    (f'{MEDIA}/Icons', (
        'sp_icon_*.png',                # tier icons: ui/menu_view.lua TIER_ICONS, legacy/main.lua ICON_FILES
        'reward_mystery.png', 'reward_mystery_sil.png',  # Omega and unknown rewards (menu_view.lua)
        'reward_outfit.png', 'reward_outfit_sil.png', 'reward_outfit_omega.png', 'reward_outfit_omega_sil.png',
        'reward_outfit_sig.png', 'reward_outfit_sig_sil.png', 'reward_outfit_sig_omega.png',
        'reward_outfit_sig_omega_sil.png', 'reward_jukebox.png', 'reward_jukebox_sil.png',
        'reward_music.png', 'reward_music_sil.png',  # menu_view.lua REWARD_ICONS and art_file, with their _sil
        'track_*.png',                  # each track and its _sil (menu_view.lua art_file)
        'mod_*.png',                    # the run's modifier icons (legacy/announcer.lua)
        'hzb_*.png', 'hazard_*.png',    # hazard plates, banner and screen overlays (legacy/hazards.lua)
        'menu_shade_bottom.png',        # the arena loading screen's shade (legacy/spmenu.lua M.loading)
    )),
    (f'{MEDIA}/Backgrounds', ('*/sp_menu_*_1280x720.png',)),  # one background per tier (menu_view.lua menu_bg_file)
)
# 7z: LZMA2 at level 9, a 256 MB dictionary, 273-byte words, one thread, one solid block, no file times (the same files
# give the same bytes). On 2026-12-05 the assets packed to 219.8 MB this way: 7z LZMA 220.1, zip LZMA 221.5, 7z LZMA2 on
# several threads 227.9, zip Deflate 277.0.
ARCHIVE = ('-t7z', '-mx=9', '-m0=LZMA2:d=256m:fb=273', '-mmt=1', '-ms=on', '-mtm=off', '-mtc=off', '-mta=off')


def source(game, rel):
    """The file or folder under game for the archive path rel. The media come from MEDIA when game has its Icons
    folder, else from OLD_MEDIA."""
    game = Path(game)
    if rel.startswith(MEDIA + '/') and not (game / MEDIA / 'Icons').is_dir(): rel = OLD_MEDIA + rel[len(MEDIA):]
    return game / rel


def collect(game):
    """The archive paths of PAKS and MEDIA_FILES, read under game (see source), as sorted forward-slash paths. Stops on
    a missing pak part, a missing folder or a pattern that matches no file."""
    game, found = Path(game), set()
    for rel in PAKS:
        for name in (rel + kind for kind in PAK):
            if not (game / name).is_file(): sys.exit(f'Missing file: {game / name}')
            found.add(name)
    for rel, patterns in MEDIA_FILES:
        folder = source(game, rel)
        if not folder.is_dir(): sys.exit(f'Missing folder: {folder}')
        files = [p.relative_to(folder).as_posix() for p in folder.rglob('*') if p.is_file()]
        for pattern in patterns:
            hits = [f for f in files if fnmatch.fnmatchcase(f, pattern)]
            if not hits: sys.exit(f'No file matches {pattern} in {folder}')
            found.update(f'{rel}/{f}' for f in hits)
    return sorted(found)


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''): h.update(block)
    return h.hexdigest()


def stamp(game, files, version):
    """sbo-assets.lua: the version and each file's size and sha256."""
    lines = [f'-- Survival Protocol assets for Stellar Blade Online, version {version}. Written by tools/sp/assets/pack.py.',
             '-- RoguelikeMode_P is not in this archive: SBO adds SP\'s rows at run time.',
             '-- Runs and raids still need SP\'s condition pak zSBO_SPConditions_P (SBO logs it at each start).',
             f'return {{version = {version!r}, files = {{']
    for rel in files:
        path = source(game, rel)
        lines.append(f'    [{rel!r}] = {{size = {path.stat().st_size}, sha256 = {sha256(path)!r}}},')
    return '\n'.join(lines + ['}}', ''])


def run(cmd, cwd=None):
    r = subprocess.run([str(c) for c in cmd], cwd=cwd, capture_output=True, text=True)
    if r.returncode: sys.exit(f'{Path(cmd[0]).name} failed ({r.returncode}):\n{r.stdout[-3000:]}{r.stderr[-3000:]}')
    return r.stdout


def listed(sevenzip, out, runner):
    """The file paths 7-Zip lists in the archive (folders left out), forward slashes."""
    names, path, folder = [], None, False
    for line in runner([sevenzip, 'l', '-slt', '-ba', out]).splitlines() + ['']:
        if line.startswith('Path = '): path = line[7:].replace('\\', '/')
        elif line.startswith('Folder = '): folder = line[9:].strip() == '+'
        elif not line.strip() and path is not None:
            if not folder: names.append(path)
            path, folder = None, False
    return sorted(names)


def pack(game, out, version, sevenzip=SEVENZIP, runner=run):
    files = collect(game)
    out = Path(out).resolve()
    if out.exists(): out.unlink()  # 7z a adds to an archive that exists.
    paks = [rel for rel in files if not rel.startswith(MEDIA + '/')]
    # The media and the stamp go in from work at their archive paths: the source may hold the media in OLD_MEDIA.
    media = [rel for rel in files if rel not in paks] + [STAMP]
    with tempfile.TemporaryDirectory() as work:
        for rel in media[:-1]:
            (Path(work) / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source(game, rel), Path(work) / rel)
        (Path(work) / STAMP).parent.mkdir(parents=True, exist_ok=True)
        (Path(work) / STAMP).write_text(stamp(game, files, version), encoding='utf-8', newline='\n')
        listfile = Path(work) / 'files.txt'
        for names, cwd in ((paks, game), (media, work)):
            listfile.write_text('\n'.join(names) + '\n', encoding='utf-8')
            runner([sevenzip, 'a', *ARCHIVE, out, f'@{listfile}'], cwd=cwd)
    runner([sevenzip, 't', out])
    want = sorted(files + [STAMP])
    got = listed(sevenzip, out, runner)
    if got != want: sys.exit(f'The archive does not list the expected files: {sorted(set(got) ^ set(want))[:10]}')
    digest = sha256(out)
    Path(f'{out}.sha256').write_text(f'{digest}  {out.name}\n', encoding='utf-8', newline='\n')
    return files, digest


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--version', required=True, help='the assets version written into sbo-assets.lua')
    parser.add_argument('--source', type=Path, required=True,
                        help='a folder with the game\'s paths (SB/...): assets/sp, another assets folder or a game folder')
    parser.add_argument('--out', type=Path, help='the archive to write (default: build/SBO-SP-Assets-<version>.7z)')
    parser.add_argument('--sevenzip', type=Path, default=SEVENZIP, help='7-Zip (default: %(default)s)')
    args = parser.parse_args(argv)
    if not args.source.is_dir():
        sys.exit(f'Missing source folder: {args.source}')
    args.out = args.out or ROOT / 'build' / f'SBO-SP-Assets-{args.version}.7z'
    args.out.parent.mkdir(parents=True, exist_ok=True)
    files, digest = pack(args.source, args.out, args.version, args.sevenzip)
    print(f'{args.out}: {len(files) + 1} files, {args.out.stat().st_size} bytes, sha256 {digest}')


if __name__ == '__main__':
    main()
