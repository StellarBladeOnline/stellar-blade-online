#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/sp/conditions/build.py: sp_rows.h names 39 condition assets; a list with one more or one less is refused.
A fake retoc (build.run_retoc replaced) runs the whole build: it passes with the 39 assets, it stops when the
source lacks one, when the listing shows another path and when the new container gives back other bytes than the
stage. Nothing runs the real retoc.
Run: python3 tests/tools/sp_conditions_build_test.py"""
import json
import os
import sys
import tempfile
from pathlib import Path

TOOL = Path(__file__).resolve().parents[2] / 'tools' / 'sp' / 'conditions'
sys.path.insert(0, str(TOOL))
import build  # noqa: E402

text = (TOOL / 'build.py').read_text(encoding='utf-8')
assert 'C:\\Users\\' not in text and 'D:/' not in text, 'a personal path in build.py'


def refused(f, *args):
    try:
        f(*args)
    except SystemExit as e:
        return str(e)
    raise AssertionError('not refused')


# The names: exactly the 39 of sp_rows.h.
names = build.parse_names(Path(build.ROWS).read_text(encoding='utf-8'))
assert len(names) == 39, names
assert 'SP_TachyDown' in names and 'SP_MobAlive' in names and 'SP_Phase_c20' in names, names
rows = ''.join('"Condition/%s" ' % n for n in names)
assert 'SP_Extra' in refused(build.parse_names, rows + '"Condition/SP_Extra"')
assert '38 condition assets' in refused(build.parse_names, rows.replace('"Condition/SP_MobDead"', ''))


def listing(container, paths):
    lines = ['%-30s %s00000002 ExportBundleData     %s' % (container, 'ab' * 8, p) for p in paths]
    lines.append('%-30s %s0000000a ContainerHeader      -' % (container, 'cd' * 8))
    return '\n'.join(lines) + '\n'


good = [build.asset_path(n) for n in names]
assert build.bad_listing(listing(build.NAME, good), names) == []
bad = build.bad_listing(listing(build.NAME, good + ['../../../SB/Content/Art/Show/Condition/SP_Other.uasset']), names)
assert len(bad) == 1 and bad[0].startswith('extra ') and 'SP_Other' in bad[0], bad
bad = build.bad_listing(listing(build.NAME, good[1:]), names)
assert bad == ['missing ' + good[0]], bad


def fake(skip=None, extra_path=None, changed=None):
    """A retoc that writes what the real one would: skip leaves one asset out of to-legacy, extra_path adds a path to
    the output's listing, changed gives back other bytes for one asset when the new container is read back."""
    def run(retoc, cmd, *args):
        if cmd == 'info': return 'global\n  version: PartitionSize\n'
        if cmd == 'unpack-raw':
            os.makedirs(args[1])
            with open(os.path.join(args[1], 'manifest.json'), 'w') as f: json.dump({'version': 'DirectoryIndex'}, f)
            return ''
        if cmd == 'pack-raw':
            with open(os.path.join(args[0], 'manifest.json')) as f: assert json.load(f)['version'] == 'PartitionSize'
            return ''
        if cmd == 'to-legacy':
            assert args[:4] == ('--version', 'UE4_26', '--no-shaders', '--no-script-objects'), args
            wanted = [x.split('/')[-1][:-7] for x in args[5:-2:2]]
            assert sorted(wanted) == names, wanted
            d = os.path.join(args[-1], *build.REL.split('/')[:-1])
            os.makedirs(d)
            for n in wanted:
                if n == skip: continue
                back = 'readback' in args[-1] and n == changed
                for ext in ('.uasset', '.uexp'): Path(d, n + ext).write_bytes(n.encode() + (b'!' if back else b''))
            return 'info: : Extracted'
        if cmd == 'to-zen':
            assert args[:2] == ('--version', 'UE4_26'), args
            staged = sorted(p.name for p in Path(args[2]).rglob('*') if p.is_file())
            assert staged == sorted(n + e for n in names for e in ('.uasset', '.uexp')), staged
            for ext in ('utoc', 'ucas', 'pak'): Path(args[3][:-4] + ext).write_bytes(b'x')
            return ''
        if cmd == 'list':
            assert args[:1] == ('--path',), args
            return listing(build.NAME, good + ([extra_path] if extra_path else []))
        if cmd == 'verify': return 'verified'
        raise AssertionError(cmd)
    return run


with tempfile.TemporaryDirectory() as tmp:
    for f in ('global.utoc', 'global.ucas', 'src.utoc'): Path(tmp, f).write_bytes(b'')
    argv = ['--source', os.path.join(tmp, 'src.utoc'), '--global', os.path.join(tmp, 'global.utoc'),
            '--retoc', os.path.join(tmp, 'retoc.exe'), '--out', os.path.join(tmp, 'out'),
            '--work', os.path.join(tmp, 'work')]
    build.run_retoc = fake()
    build.main(argv)
    assert sorted(os.listdir(os.path.join(tmp, 'out'))) == [build.NAME + e for e in ('.pak', '.ucas', '.utoc')]
    assert not os.path.exists(os.path.join(tmp, 'work'))
    build.run_retoc = fake(skip='SP_MobDead')
    e = refused(build.main, argv)
    assert 'SP_MobDead.uasset' in e and 'SP_MobDead.uexp' in e, e
    build.run_retoc = fake(extra_path='../../../SB/Content/Art/Show/Condition/SP_Other.uasset')
    assert 'extra' in refused(build.main, argv)
    build.run_retoc = fake(changed='SP_Phase_c04')
    e = refused(build.main, argv)
    assert 'gives back other files' in e and 'SP_Phase_c04.uasset' in e and 'SP_Phase_c04.uexp' in e, e
    os.environ['PATH'] = tmp  # no retoc on it
    assert refused(build.main, argv[:4]) == 'missing --retoc'
print('sp_conditions_build_test ok')
