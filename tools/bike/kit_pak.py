# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
# kit_pak.py - builds the bike kit pak zSBO_BikeKit_P (.utoc, .ucas and the small .pak) from the Eve On Wheels 2.5.0
# archive by dCharisma1 (Nexus mod 4165), used with his permission: the 16 BC_* sounds and the four get-on and get-off
# animations of EVE (Eve_BikeGetOn, Eve_BikeGetOff and their Flip versions). Nothing else of the archive goes in: no
# Batcycle model, texture or material (C_BatCycle_*, SM_*, M_*, T_*, V_HR_*), no Eve_BatcyclePose, no Label_Batcycle,
# no Lua, no CPS plugin.
#
#   python3 -I tools/bike/kit_pak.py --zip <Eve On Wheels zip> --retoc <retoc binary> --work <folder> --out build
#       [--paks <Stellar Blade's SB/Content/Paks>]
#
# Run retoc from its own folder (it loads the game's Oodle from there). The archive is read, never run: only the two
# containers of ~mods/EveOnWheels_P are taken out of it, under a new folder in --work that is removed at the end.
# retoc to-legacy needs the game's global container and paks to name the imports; it only reads them through
# symlinks. The mod's containers carry an older table-of-contents version than the game's, so retoc unpack-raw and
# pack-raw first copy their chunks into containers of the game's version.
# The 20 packages move from /Game/Mods/Batcycle/ to /Game/Mods/SBO_Bike/: each asset imports only engine classes and
# EVE's skeleton (checked below), so it works from any folder. Both folder names have 8 letters, so the rename replaces
# the bytes in place and no offset of the package header moves; the name hashes stored beside them are not read by
# UE 4.26's loader, and retoc to-zen computes its own. retoc to-zen then packs the stage. The script checks that
# retoc lists only the 20 packages, under SB/Content/Mods/SBO_Bike/, with no Batcycle name, and that retoc verify
# passes. This writes nothing in the game folder.
import json, os, re, shutil, subprocess, sys, tempfile, zipfile

NAME = 'zSBO_BikeKit_P'
OLD, NEW = b'/Game/Mods/Batcycle/', b'/Game/Mods/SBO_Bike/'
OLD_REL, NEW_REL = 'SB/Content/Mods/Batcycle/', 'SB/Content/Mods/SBO_Bike/'
SOUNDS = ['BC_Boost', 'BC_Crash1', 'BC_Crash2', 'BC_Crash3', 'BC_Eng0', 'BC_Eng1', 'BC_Eng2', 'BC_Eng3', 'BC_Eng4',
          'BC_Eng5', 'BC_Hit', 'BC_Land', 'BC_Scrape', 'BC_Skid', 'BC_Start', 'BC_Wind']
ANIMS = ['Eve_BikeGetOn', 'Eve_BikeGetOff', 'Eve_BikeGetOnFlip', 'Eve_BikeGetOffFlip']
# Each kept package's path relative to the Batcycle folder, without extension.
KEEP = ['Sound/' + s for s in SOUNDS] + ANIMS
# What a kept package may import besides itself (read in the legacy headers of 2.5.0).
IMPORTS = {'/Script/CoreUObject', '/Script/Engine', '/Engine/Animation/DefaultAnimBoneCompressionSettings',
           '/Engine/Animation/DefaultAnimCurveCompressionSettings',
           '/Game/Art/Character/PC/CH_P_EVE_01/CH_P_EVE_01_Skeleton'}
# The archive's two containers, as zip members.
MEMBERS = ['SB/Content/Paks/~mods/EveOnWheels_P/%s.%s' % (n, e)
           for n in ('EveOnWheels_P', 'EveOnWheels_Flips_P') for e in ('utoc', 'ucas', 'pak')]
GAME_PAKS = '/mnt/Jeux/SteamLibrary/steamapps/common/StellarBlade/SB/Content/Paks'
EXTS = ('.uasset', '.uexp')
PATH = re.compile(rb'/(?:Game|Engine|Script)/[A-Za-z0-9_/]+')


def wanted(rel):
    """A legacy file's new path relative to the stage (rel: its path under the legacy folder, '/' separated), or
    None when it stays out."""
    if not rel.startswith(OLD_REL): return None
    name, ext = os.path.splitext(rel[len(OLD_REL):])
    return NEW_REL + name + ext if name in KEEP and ext in EXTS else None


def rename(data):
    """data with the Batcycle folder renamed (same length) and how many times it was found."""
    return data.replace(OLD, NEW), data.count(OLD)


def bad_imports(own, data):
    """The paths a renamed .uasset names that are neither itself (own: its package path) nor in IMPORTS."""
    return sorted({p.decode() for p in PATH.findall(data)} - IMPORTS - {own})


def bad_listing(text):
    """The lines of retoc list --path that name anything but a kept package under SBO_Bike, or a Batcycle name."""
    allowed = {'../../../' + NEW_REL + k + '.uasset' for k in KEEP}
    bad, seen = [], set()
    for line in text.splitlines():
        if 'batcycle' in line.lower(): bad.append(line); continue
        paths = [w for w in line.split() if '/' in w]
        if not paths: continue
        if any(p not in allowed for p in paths): bad.append(line)
        seen.update(paths)
    bad += ['missing ' + p for p in sorted(allowed - seen)]
    return bad


def main(a):
    def arg(k, default=None):
        if k not in a:
            if default: return default
            sys.exit('missing ' + k)
        return os.path.abspath(os.path.expanduser(a[a.index(k) + 1]))
    src, retoc, work, out, paks = arg('--zip'), arg('--retoc'), arg('--work'), arg('--out'), arg('--paks', GAME_PAKS)
    os.makedirs(work, exist_ok=True); os.makedirs(out, exist_ok=True)
    for ext in ('utoc', 'ucas', 'pak'):
        if os.path.exists(p := os.path.join(out, NAME + '.' + ext)): os.remove(p)
    tmp = tempfile.mkdtemp(prefix='bikekit-', dir=work)

    def retoc_run(*args):
        r = subprocess.run([retoc, *args], cwd=os.path.dirname(retoc), capture_output=True, text=True)
        if r.returncode: sys.exit('retoc %s failed:\n%s%s' % (args[0], r.stdout, r.stderr))
        return r.stdout + r.stderr
    # 1. The two containers out of the archive, each under a fixed name (no member path is used as a file path).
    mod = os.path.join(tmp, 'mod'); os.makedirs(mod)
    with zipfile.ZipFile(src) as z:
        names = set(z.namelist())
        for m in MEMBERS:
            if m not in names: sys.exit('the archive has no ' + m)
            with z.open(m) as f, open(os.path.join(mod, os.path.basename(m)), 'wb') as g: shutil.copyfileobj(f, g)
    # 2. Their chunks in containers of the game's version, beside symlinks to the game's containers.
    version = re.search(r'version: (\w+)', retoc_run('info', os.path.join(paks, 'global.utoc'))).group(1)
    vpaks = os.path.join(tmp, 'vpaks'); os.makedirs(vpaks)
    for n in ('EveOnWheels_P', 'EveOnWheels_Flips_P'):
        raw = os.path.join(tmp, 'raw-' + n)
        retoc_run('unpack-raw', os.path.join(mod, n + '.utoc'), raw)
        manifest = os.path.join(raw, 'manifest.json')
        with open(manifest) as f: m = json.load(f)
        m['version'] = version
        with open(manifest, 'w') as f: json.dump(m, f)
        retoc_run('pack-raw', raw, os.path.join(vpaks, n + '.utoc'))
    for f in sorted(os.listdir(paks)):
        if f.startswith('global.') or re.fullmatch(r'pakchunk\d+-WindowsNoEditor\.(utoc|ucas)', f):
            os.symlink(os.path.join(paks, f), os.path.join(vpaks, f))
    # 3. The kept packages as legacy files.
    legacy = os.path.join(tmp, 'legacy')
    filters = [x for k in KEEP for x in ('-f', 'Mods/Batcycle/' + k + '.uasset')]
    print(retoc_run('to-legacy', '--version', 'UE4_26', '--no-shaders', '--no-script-objects', *filters, vpaks, legacy))
    # 4. The stage: each kept file renamed into SBO_Bike, its imports checked.
    stage = os.path.join(tmp, 'stage')
    staged = []
    for root, _, files in os.walk(legacy):
        for f in files:
            rel = os.path.relpath(os.path.join(root, f), legacy).replace(os.sep, '/')
            dest = wanted(rel)
            if not dest: continue
            with open(os.path.join(root, f), 'rb') as g: data, n = rename(g.read())
            if f.endswith('.uasset'):
                own = '/Game/Mods/SBO_Bike/' + dest[len(NEW_REL):-len('.uasset')]
                if n == 0: sys.exit(rel + ' does not name its folder')
                if bad := bad_imports(own, data): sys.exit('%s imports %s' % (rel, ', '.join(bad)))
            if OLD in data or b'Batcycle' in data: sys.exit(rel + ' still names Batcycle')
            os.makedirs(os.path.dirname(os.path.join(stage, dest)), exist_ok=True)
            with open(os.path.join(stage, dest), 'wb') as g: g.write(data)
            staged.append(dest)
    if len(staged) != 2 * len(KEEP): sys.exit('staged %d files, %d expected' % (len(staged), 2 * len(KEEP)))
    print('staged', len(staged), 'files under', NEW_REL)
    # 5. The pak, read back.
    utoc = os.path.join(out, NAME + '.utoc')
    retoc_run('to-zen', '--version', 'UE4_26', stage, utoc)
    for ext in ('utoc', 'ucas', 'pak'):
        p = os.path.join(out, NAME + '.' + ext)
        if not os.path.exists(p): sys.exit('retoc wrote no ' + p)
        print(p, os.path.getsize(p))
    listing = retoc_run('list', '--path', '--size', '--package', utoc)
    print(listing)
    if bad := bad_listing(listing): sys.exit('the pak holds more or less than the kit:\n' + '\n'.join(bad))
    print(retoc_run('verify', utoc))
    shutil.rmtree(tmp)
    print('PACK OK', utoc)


if __name__ == '__main__':
    main(sys.argv[1:])
