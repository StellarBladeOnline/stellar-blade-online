# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Builds zSBO_Arrival_P, the IO Store container with the music of the arrival's movie: two SoundWaves under
/Game/Sound/SBO/Arrival/Music, Arrival_movie and Arrival_loop. online/arrival/movie/music.lua plays them.

  python -I tools/arrival_audio.py --movie <cut.wav> --loop <loop.wav> --work <folder> --out <folder>
      [--ue <UE4Editor-Cmd.exe>] [--retoc <retoc.exe>]

The cut is the film's part and the loop's first round, LENGTH seconds of music.lua. The loop is one round, LENGTH minus
FILM seconds. It must loop without a seam (its end runs into its start). Both have the same rate, channels and sample
size. This script adds the loop's first 0.25 s to the end of the cut, so the switch has sound under it. The wav folder
under --work is made anew. The project, import, cook and pack steps are tools/sp/audio/build.py's, run with this
container's name and folder."""
import os
import re
import shutil
import sys
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'sp', 'audio'))
import build  # noqa: E402

build.NAME = 'zSBO_Arrival_P'
build.SUB = 'Sound/SBO/Arrival'
build.REL = os.path.join('SB', 'Content', *build.SUB.split('/'))
LUA = os.path.join(HERE, '..', 'mod', 'StellarBladeOnline', 'Scripts', 'online', 'arrival', 'movie', 'music.lua')


def seconds(name):
    with open(LUA, encoding='utf-8') as f:
        return float(re.search(r'^    %s=([\d.]+),' % name, f.read(), re.M).group(1))


def read(path, length):
    if not os.path.isfile(path): sys.exit('No WAV at ' + path)
    with wave.open(path, 'rb') as w:
        p = w.getparams()
        if p.nframes != round(length * p.framerate):
            sys.exit('%s is %.4f s long, music.lua needs %.4f s' % (path, p.nframes / p.framerate, length))
        return p, w.readframes(p.nframes)


def step_wav(movie, loop, work):
    length = seconds('LENGTH')
    cut, film = read(movie, length)
    kind, body = read(loop, length - seconds('FILM'))
    if cut[:3] != kind[:3]: sys.exit('the two WAVs differ in channels, sample size or rate')
    tail = round(build.TAIL * kind.framerate) * kind.nchannels * kind.sampwidth
    out = os.path.join(work, 'wav')
    if os.path.isdir(out): shutil.rmtree(out)
    for d in ('Voice', 'Sfx', 'Music'): os.makedirs(os.path.join(out, d))
    # build.step_import sets bLooping on a name that ends in _loop.
    for name, data in (('Arrival_movie', film + body[:tail]), ('Arrival_loop', body)):
        with wave.open(os.path.join(out, 'Music', name + '.wav'), 'wb') as w:
            w.setparams(kind[:3] + (0, 'NONE', 'not compressed'))
            w.writeframes(data)


def main(a):
    def arg(k, default=None):
        if k in a: return os.path.abspath(a[a.index(k) + 1])
        if default is None: sys.exit('missing ' + k)
        return default
    work, out = arg('--work'), arg('--out')
    step_wav(arg('--movie'), arg('--loop'), work)
    build.step_project(work)
    build.step_import(work, arg('--ue', build.UE))
    build.step_cook(work, arg('--ue', build.UE))
    build.step_pack(work, out, arg('--retoc', shutil.which('retoc')))


if __name__ == '__main__':
    main(sys.argv[1:])
