# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# build.py - builds zSBO_SPConditions_P, the IO Store container with Survival Protocol's condition assets (the Show
# assets under /Game/Art/Show/Condition/ that SP's EffectTable rows name in ActiveShowPath). The names come from
# native/src/online/modes/sp/sp_rows.h: every "Condition/<name>" string in it, 39 of them.
#
#   python -I build.py --source <RoguelikeMode_P.utoc> --global <global.utoc> [--retoc <retoc.exe>]
#       [--out <folder>] [--work <folder>]
#
# --source is SP's condition-only RoguelikeMode_P or SP's full one (with its 14 tables): only the 39 condition
# assets are taken out of it. --global is a copy of the game's global container (global.utoc, its .ucas beside it):
# retoc to-legacy needs its script objects to name the imports. No path of the game folder is read or written.
# Steps, all under --work (default build/sp-conditions-work):
#   1. retoc unpack-raw and pack-raw copy the source's chunks into a container of the global container's version,
#      beside a copy of the global container.
#   2. retoc to-legacy --version UE4_26 of the 39 condition assets only. Each one must come out.
#   3. retoc to-zen --version UE4_26 of only those files as <out>/zSBO_SPConditions_P.utoc (.ucas, .pak), default
#      out build/sp-conditions.
#   4. retoc list must show exactly the 39 asset paths. retoc verify must pass. Steps 1 and 2 on the new container
#      must give back the stage's files byte for byte. Each output file's size and sha256 are printed.
# 37 of the 39 new chunks are not byte for byte SP's (SP_TachyDown and SP_TachyUp are): retoc counts their legacy
# header 4 bytes longer than SP's cook did, so CookedHeaderSize and each export's CookedSerialOffset are 4 more.
# The offsets relative to the header stay the same. No other byte differs.
import hashlib, json, os, re, shutil, subprocess, sys

NAME = 'zSBO_SPConditions_P'
COUNT = 39
REL = 'SB/Content/Art/Show/Condition/'
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..', '..'))
ROWS = os.path.join(ROOT, 'native', 'src', 'online', 'modes', 'sp', 'sp_rows.h')


def run_retoc(retoc, *args):
    """retoc's output. retoc runs from its own folder: it loads the game's Oodle from there."""
    r = subprocess.run([retoc, *args], cwd=os.path.dirname(retoc), capture_output=True, text=True)
    if r.returncode:
        sys.exit('retoc %s failed (%d):\n%s%s' % (args[0], r.returncode, r.stdout[-4000:], r.stderr[-4000:]))
    return r.stdout + r.stderr


def parse_names(text):
    """The condition asset names sp_rows.h refers to, sorted. Exits unless there are exactly COUNT."""
    names = sorted(set(re.findall(r'"Condition/([A-Za-z0-9_]+)"', text)))
    if len(names) != COUNT:
        sys.exit('sp_rows.h names %d condition assets, %d expected: %s' % (len(names), COUNT, ', '.join(names)))
    return names


def asset_path(name):
    """The path retoc lists for a condition asset."""
    return '../../../' + REL + name + '.uasset'


def stage_files(legacy, names, stage):
    """Copies each name's .uasset and .uexp from the legacy folder to the stage. Exits naming the missing ones."""
    missing = [n + ext for n in names for ext in ('.uasset', '.uexp')
               if not os.path.isfile(os.path.join(legacy, REL, n + ext))]
    if missing: sys.exit('the source has no ' + ', '.join(missing))
    os.makedirs(os.path.join(stage, REL))
    for n in names:
        for ext in ('.uasset', '.uexp'):
            shutil.copyfile(os.path.join(legacy, REL, n + ext), os.path.join(stage, REL, n + ext))


def bad_listing(listing, names):
    """The problems of retoc list --path of the output: a chunk that is neither a condition asset nor the container
    header, or a condition asset missing."""
    want = {asset_path(n) for n in names}
    lines = [line.split() for line in listing.splitlines() if line.split()]
    bad = [' '.join(w) for w in lines if w[-1] not in want and w[-2:] != ['ContainerHeader', '-']]
    return ['extra ' + b for b in bad] + ['missing ' + p for p in sorted(want - {w[-1] for w in lines})]


def differ(a, b):
    """The files, relative to folders a and b, that are in one only or differ in bytes."""
    def files(d): return {os.path.relpath(os.path.join(r, f), d) for r, _, fs in os.walk(d) for f in fs}
    fa, fb = files(a), files(b)
    def same(f):
        with open(os.path.join(a, f), 'rb') as x, open(os.path.join(b, f), 'rb') as y: return x.read() == y.read()
    return sorted((fa ^ fb) | {f for f in fa & fb if not same(f)})


def sha256(path):
    with open(path, 'rb') as f: return hashlib.sha256(f.read()).hexdigest()


def main(a):
    def arg(k, default=None):
        if k in a: return os.path.abspath(a[a.index(k) + 1])
        if default is None: sys.exit('missing ' + k)
        return default
    source, glob = arg('--source'), arg('--global')
    retoc = arg('--retoc', shutil.which('retoc') or '')  # --retoc, else retoc on the PATH
    if not retoc: sys.exit('missing --retoc')
    out = arg('--out', os.path.join(ROOT, 'build', 'sp-conditions'))
    work = arg('--work', os.path.join(ROOT, 'build', 'sp-conditions-work'))
    with open(ROWS, encoding='utf-8') as f: names = parse_names(f.read())
    for p in (source, glob):
        if not p.endswith('.utoc') or not os.path.isfile(p): sys.exit('no .utoc at ' + p)
    if os.path.isdir(work): shutil.rmtree(work)
    m = re.search(r'version: (\w+)', run_retoc(retoc, 'info', glob))
    if not m: sys.exit('retoc info gave no version for ' + glob)
    filters = [x for n in names for x in ('-f', 'Art/Show/Condition/%s.uasset' % n)]

    def to_legacy(utoc, tag):
        """The condition assets of utoc as legacy files under <work>/<tag>/legacy. Its chunks first go into a
        container of the global container's version, beside a copy of the global container."""
        vpaks, raw, legacy = (os.path.join(work, tag, d) for d in ('vpaks', 'raw', 'legacy'))
        os.makedirs(vpaks)
        for ext in ('.utoc', '.ucas'): shutil.copyfile(glob[:-5] + ext, os.path.join(vpaks, 'global' + ext))
        run_retoc(retoc, 'unpack-raw', utoc, raw)
        manifest = os.path.join(raw, 'manifest.json')
        with open(manifest) as f: man = json.load(f)
        man['version'] = m.group(1)
        with open(manifest, 'w') as f: json.dump(man, f)
        run_retoc(retoc, 'pack-raw', raw, os.path.join(vpaks, tag + '_P.utoc'))
        print(run_retoc(retoc, 'to-legacy', '--version', 'UE4_26', '--no-shaders', '--no-script-objects', *filters,
                        vpaks, legacy).strip())
        return legacy
    # 1-2. The condition assets as legacy files, then only those on the stage.
    stage = os.path.join(work, 'stage')
    stage_files(to_legacy(source, 'source'), names, stage)
    print('staged %d assets under %s' % (len(names), REL))
    # 3. The container.
    os.makedirs(out, exist_ok=True)
    files = [os.path.join(out, NAME + '.' + ext) for ext in ('utoc', 'ucas', 'pak')]
    for p in files:
        if os.path.exists(p): os.remove(p)
    run_retoc(retoc, 'to-zen', '--version', 'UE4_26', stage, files[0])
    if missing := [p for p in files if not os.path.isfile(p)]: sys.exit('retoc wrote no ' + ', '.join(missing))
    # 4. Read back: the listing, retoc verify, then the container back to legacy files, byte for byte the stage.
    if bad := bad_listing(run_retoc(retoc, 'list', '--path', files[0]), names):
        sys.exit('%s lists:\n%s' % (NAME, '\n'.join(bad)))
    run_retoc(retoc, 'verify', files[0])
    if bad := differ(stage, to_legacy(files[0], 'readback')):
        sys.exit('%s gives back other files than the stage:\n%s' % (NAME, '\n'.join(bad)))
    print('%s lists the %d condition assets only, passes retoc verify and gives them back byte for byte'
          % (NAME, len(names)))
    for p in files: print('%s %d %s' % (p, os.path.getsize(p), sha256(p)))
    shutil.rmtree(work)


if __name__ == '__main__':
    main(sys.argv[1:])
