#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
"""tools/sp/audio/build.py names no folder of one person's PC: retoc comes from --retoc or the PATH, and the pack step
without either stops with 'missing --retoc' before it reads anything. Nothing runs retoc.
Run: python3 tests/tools/sp_audio_build_test.py"""
import os
import sys
import tempfile
from pathlib import Path

TOOL = Path(__file__).resolve().parents[2] / 'tools' / 'sp' / 'audio'
sys.path.insert(0, str(TOOL))
import build  # noqa: E402

text = (TOOL / 'build.py').read_text(encoding='utf-8')
assert 'C:\\Users\\' not in text and 'RETOC' not in text, 'a personal path in build.py'

with tempfile.TemporaryDirectory() as tmp:
    os.environ['PATH'] = tmp  # no retoc on it
    try:
        build.main(['--work', os.path.join(tmp, 'work'), '--out', os.path.join(tmp, 'out'), '--steps', 'pack'])
    except SystemExit as e:
        assert str(e) == 'missing --retoc', e
    else:
        raise AssertionError('the pack step ran without retoc')
print('sp_audio_build_test ok')
