#!/usr/bin/env python3
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""tools/arrival_audio.py up to the engine: the lengths it reads from music.lua, the cut with the loop's first 0.25 s
behind it, the loop as it is, an old wave in the work folder gone, a WAV of the wrong length or kind refused before
anything is written. The paths music.lua plays are the ones it cooks. The project, import, cook and pack steps are
faked: nothing starts Unreal or retoc.
Run: python3 tests/tools/arrival_audio_test.py"""
import sys
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import arrival_audio as tool  # noqa: E402

RATE = 1000
LENGTH, FILM = tool.seconds('LENGTH'), tool.seconds('FILM')
lua = Path(tool.LUA).read_text(encoding='utf-8')
for name in ('Arrival_movie', 'Arrival_loop'):
    assert f"'/Game/{tool.build.SUB}/Music/{name}.{name}'" in lua, name
steps = []
for step in ('project', 'import', 'cook', 'pack'):
    setattr(tool.build, 'step_' + step, lambda *a, step=step: steps.append((step, *a)))


def frames(seconds, first):
    return b''.join(((first + i) % 30000).to_bytes(2, 'little') * 2 for i in range(round(seconds * RATE)))


def write(path, data, rate=RATE):
    with wave.open(str(path), 'wb') as w:
        w.setparams((2, 2, rate, 0, 'NONE', 'not compressed'))
        w.writeframes(data)
    return str(path)


def read(path):
    with wave.open(str(path), 'rb') as w: return w.getparams()[:3], w.readframes(w.getnframes())


with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    cut, loop = frames(LENGTH, 0), frames(LENGTH - FILM, 7)
    movie, body = write(tmp / 'cut.wav', cut), write(tmp / 'loop.wav', loop)
    music = tmp / 'work' / 'wav' / 'Music'

    def run(movie, body):
        tool.main(['--movie', movie, '--loop', body, '--work', str(tmp / 'work'), '--out', str(tmp / 'out'),
                   '--ue', 'ue', '--retoc', 'retoc'])

    def refused(movie, body, why):
        try: run(movie, body)
        except SystemExit as e: assert why in str(e), e
        else: raise AssertionError('not refused: ' + why)
        assert not music.exists() and not steps, why

    refused(body, body, 'music.lua needs %.4f s' % LENGTH)
    refused(movie, movie, 'music.lua needs %.4f s' % (LENGTH - FILM))
    refused(movie, write(tmp / 'fast.wav', frames((LENGTH - FILM) * 2, 7), RATE * 2), 'differ in channels')
    refused(str(tmp / 'none.wav'), body, 'No WAV at')
    music.mkdir(parents=True)
    (music / 'Title_loop.wav').write_bytes(b'old')
    run(movie, body)
    assert sorted(p.name for p in music.iterdir()) == ['Arrival_loop.wav', 'Arrival_movie.wav']
    assert read(music / 'Arrival_loop.wav') == ((2, 2, RATE), loop)
    assert read(music / 'Arrival_movie.wav') == ((2, 2, RATE), cut + loop[:RATE // 4 * 4])
    assert [s[0] for s in steps] == ['project', 'import', 'cook', 'pack']
print('arrival_audio_test ok')
