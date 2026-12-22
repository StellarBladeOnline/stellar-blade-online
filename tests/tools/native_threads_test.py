#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Every thread the DLL starts runs its work behind a fault guard: an access violation on a thread with none ends the
game. The function given to CreateThread must call one of its file that holds a __try. A text scan, first run on a
planted thread with no guard, then on native/src.
Run: python3 tests/tools/native_threads_test.py"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def unguarded(text):
    """(threads started, those with no guard) of one source file."""
    # Each top-level function: its name to its body, up to the first closing brace in column 1.
    bodies = dict(re.findall(r'^(?:\w[\w ]*?\s)(\w+)\([^;{}]*\)(?: try)? \{\n(.*?)^\}', text, re.M | re.S))
    guards = {name for name, body in bodies.items() if '__try' in body}
    started = [name.split('::')[-1] for name in re.findall(r'\bCreateThread\([^,]*,[^,]*,\s*([\w:]+)', text)]
    return started, [name for name in started if not guards & set(re.findall(r'\b(\w+)\(', bodies.get(name, '')))]


BARE = 'DWORD WINAPI work(void *) {\n  run();\n  return 0;\n}\n' \
       'void go() {\n  CreateThread(nullptr, 0, work, 0, 0, 0);\n}\n'
assert unguarded(BARE) == (['work'], ['work'])
assert unguarded('void run() {\n  __try {\n  } __except (1) {\n  }\n}\n' + BARE) == (['work'], [])
count = 0
for path in sorted((ROOT / 'native/src').rglob('*')):
    if path.is_file():
        started, bad = unguarded(path.read_text(encoding='utf-8'))
        count += len(started)
        assert not bad, f'{path.relative_to(ROOT)}: no fault guard around {bad}'
assert count >= 4, f'{count} threads found: the scan no longer reads CreateThread'
print('native_threads_test ok')
