# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
"""Builds zSBO_Title_P, the IO Store container with SBO's title music: one looping SoundWave,
/Game/Sound/SBO/Title/Music/Title_loop. online/entry/look/look.lua plays it on the title screen.

  python -I tools/title_audio.py --wav <loop.wav> --work <folder> --out <folder> [--ue <UE4Editor-Cmd.exe>]
      [--retoc <retoc.exe>]

The WAV must loop without a seam (its end runs into its start). The project, import, cook and pack steps are
tools/sp/audio/build.py's, run with this container's name and folder."""
import os
import shutil
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sp', 'audio'))
import build  # noqa: E402

build.NAME = 'zSBO_Title_P'
build.SUB = 'Sound/SBO/Title'
build.REL = os.path.join('SB', 'Content', *build.SUB.split('/'))
WAVE = 'Title_loop'  # build.step_import sets bLooping on a name that ends in _loop.


def main(a):
    def arg(k, default=None):
        if k in a: return os.path.abspath(a[a.index(k) + 1])
        if default is None: sys.exit('missing ' + k)
        return default
    wav, work, out = arg('--wav'), arg('--work'), arg('--out')
    if not os.path.isfile(wav): sys.exit('No WAV at ' + wav)
    for d in ('Voice', 'Sfx', 'Music'):
        os.makedirs(os.path.join(work, 'wav', d), exist_ok=True)
    shutil.copyfile(wav, os.path.join(work, 'wav', 'Music', WAVE + '.wav'))
    build.step_project(work)
    build.step_import(work, arg('--ue', build.UE))
    build.step_cook(work, arg('--ue', build.UE))
    build.step_pack(work, out, arg('--retoc', shutil.which('retoc')))


if __name__ == '__main__':
    main(sys.argv[1:])
