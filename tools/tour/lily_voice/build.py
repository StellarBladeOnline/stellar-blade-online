# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
# online.tour's copy of tools/classes/aria_voice/build.py (Lieutenant Aria's voice) for Lily's lines.
# build.py - builds zSBO_LilyVoice_P, the IO Store container with Lily's voiced lines as cooked SoundWaves under
# /Game/Sound/SBO/Lily/. online/tour/voice/voice.lua (the guide) and world/areas/voice.lua (the closed-area lines) play
# them; each names its keys (Voice.keys) and a key's wave is SBO_Lily_<key>_VO.
#
#   python -I build.py --media <folder of the 25 wavs> --work <folder> --out <folder> [--steps wav,mouth,project,import,cook,pack]
#       [--rate <Hz>] [--quality <1-100>] [--lua <tour lengths.lua>] [--areas-lua <areas lengths.lua>] [--mouths <mouths.lua>] [--ue <UE4Editor-Cmd.exe>] [--retoc <retoc.exe>] [--ffmpeg <ffmpeg.exe>]
# --media: the wavs after trim_tail.py (the end breaths cut) and Applio RVC with Schizo's Lily model. Sizes like SP's (Bridge ASSET_SIZE_PLAN.md:
# voice mono, 24 kHz): RATE and QUALITY (the SoundWave's CompressionQuality, the cook's Ogg Vorbis quality) below.
#
# Steps (each one reads only what the step before it wrote under --work):
#   wav      ffmpeg writes every SBO_Lily_*_VO.wav of --media as 16-bit PCM, mono, --rate Hz under <work>/wav, its
#            leading silence (under -50 dB) cut to LEAD s, its level set to LUFS integrated loudness (EBU R128, ffmpeg
#            ebur128) with its true peak kept under PEAK dBTP. It writes each wave's length in seconds to
#            online/tour/voice/lengths.lua (--lua) and world/areas/lengths.lua (--areas-lua), each its module's keys. It stops when a wave the talk names is missing.
#   mouth    how wide her mouth is open through each wave of <work>/wav the guide speaks, for
#            online/tour/voice/mouth.lua: one digit, 0 (shut) to 9 (wide), for each 1/30 s, from the loudness. Written to
#            online/tour/voice/mouths.lua (--mouths).
#   project  a cook-only UE 4.26 project under <work>/project (ProjectName=SB, so the cook writes SB/Content).
#   import   UE4Editor-Cmd runs ue_import.py, which imports every WAV, sets its CompressionQuality and saves it.
#   cook     UE4Editor-Cmd -run=cook for WindowsNoEditor into <work>/cooked. The log must say 0 errors.
#   pack     retoc to-zen --version UE4_26 of only SB/Content/Sound/SBO/Lily into <out>. retoc must list no other path.
#            Each asset must keep its own package id (retoc 0.1.2 gave them all one). retoc verify must pass.
# No step writes in the game folder: the master Test-all session installs.
import array, json, os, re, shutil, subprocess, sys, tempfile, time, wave

NAME = 'zSBO_LilyVoice_P'
SUB = 'Sound/SBO/Lily'                      # under /Game and under SB/Content
REL = os.path.join('SB', 'Content', *SUB.split('/'))
RATE = 24000                                # voice stays crisp at 22-24 kHz (SP's announcer: 24 kHz)
QUALITY = 25                                # Ogg Vorbis ~40 kbps at 24 kHz: Schizo's A/B heard no change from 40
LEAD = 0.05                                 # seconds of silence kept before the first word
LUFS = -22.0                                # as Aria's: SB's Roxanne talk lines (Seq_Subtitle_NPC_Roxane_*): median -21.9 LUFS
PEAK = -1.0                                 # dBTP ceiling after the gain
UE = r'C:\Program Files\Epic Games\UE_4.26\Engine\Binaries\Win64\UE4Editor-Cmd.exe'
HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.join(HERE, '..', '..', '..', 'mod', 'StellarBladeOnline', 'Scripts')
LUA = os.path.join(SCRIPTS, 'online', 'tour', 'voice', 'lengths.lua')
MOUTHS_LUA = os.path.join(SCRIPTS, 'online', 'tour', 'voice', 'mouths.lua')
MOUTH_RATE = 30                             # digits a second: mouth.lua's RATE
MOUTH_QUIET = 0.08                          # of the line's loud level: below it her mouth is shut
AREAS_LUA = os.path.join(SCRIPTS, 'world', 'areas', 'lengths.lua')


def names():
    """Every wave each module speaks: {'tour': [...], 'areas': [...]}, read from their voice.lua's keys() with lua."""
    lua = shutil.which('lua5.4') or shutil.which('lua') or 'lua5.4'
    code = ("package.path='%s/?.lua;'..package.path "
            "local T=require('online.tour.voice.voice') for _,k in ipairs(T.keys(require('ui.text').en)) do "
            "print('tour', T.wave(k)) end "
            "local A=require('world.areas.voice') for _,k in ipairs(A.keys()) do print('areas', A.wave(k)) end"
            % os.path.abspath(SCRIPTS).replace('\\', '/'))
    out = {'tour': [], 'areas': []}
    for line in run([lua, '-e', code]).splitlines():
        if line.strip(): mod, n = line.split(); out[mod].append(n)
    return out


def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    if r.returncode: sys.exit('%s failed (%d):\n%s%s' % (os.path.basename(cmd[0]), r.returncode, r.stdout[-4000:], r.stderr[-4000:]))
    return r.stdout + r.stderr


def loudness(ffmpeg, path):
    """Integrated loudness (LUFS) and true peak (dBTP) of path, from ffmpeg's ebur128 summary."""
    r = subprocess.run([ffmpeg, '-hide_banner', '-nostats', '-i', path, '-af', 'ebur128=peak=true', '-f', 'null', '-'],
                       capture_output=True, text=True)
    s = r.stderr[r.stderr.rfind('Summary'):]
    i, p = re.search(r'I:\s+(-?[\d.]+)', s), re.search(r'Peak:\s+(-?[\d.]+)', s)
    if r.returncode or not (i and p): sys.exit('ebur128 failed on ' + path)
    return float(i.group(1)), float(p.group(1))


def gain(lufs, peak):
    """dB that brings a line to LUFS, less when its true peak would pass PEAK."""
    return min(LUFS - lufs, PEAK - peak)


def lengths_lua(lengths):
    rows = ['%s=%.3f,' % (n, s) for n, s in sorted(lengths.items())]
    return '\n'.join([
        '-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors',
        '-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later',
        '-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); '
        'NOTICE adds a permission.',
        '-- Written by tools/tour/lily_voice/build.py: the length in seconds of each wave of zSBO_LilyVoice_P.',
        'return {', *rows, '}', ''])


def step_wav(media, work, ffmpeg, rate, lua, areas_lua):
    out = os.path.join(work, 'wav')
    if os.path.isdir(out): shutil.rmtree(out)
    os.makedirs(out)
    by = names()
    want = sorted(by['tour'] + by['areas'])
    missing = [n for n in want if not os.path.isfile(os.path.join(media, n + '.wav'))]
    if missing: sys.exit('missing in %s: %s' % (media, ', '.join(missing)))
    before, after = [], []
    for n in want:
        trim = os.path.join(out, n + '.trim.wav')
        run([ffmpeg, '-v', 'error', '-y', '-i', os.path.join(media, n + '.wav'),
             '-af', 'silenceremove=start_periods=1:start_threshold=-50dB:start_silence=%.2f' % LEAD,
             '-ac', '1', '-ar', str(rate), '-c:a', 'pcm_s16le', trim])
        lufs, peak = loudness(ffmpeg, trim)
        dst = os.path.join(out, n + '.wav')
        run([ffmpeg, '-v', 'error', '-y', '-i', trim, '-af', 'volume=%.2fdB' % gain(lufs, peak), '-c:a', 'pcm_s16le', dst])
        os.remove(trim)
        before.append((n, lufs)); after.append((n, *loudness(ffmpeg, dst)))
    lengths = {}
    for n in want:
        with wave.open(os.path.join(out, n + '.wav')) as w: lengths[n] = w.getnframes() / w.getframerate()
    for mod, path in (('tour', lua), ('areas', areas_lua)):
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write(lengths_lua({n: lengths[n] for n in by[mod]}))
    b, a = [l for _, l in before], [(l, p) for _, l, p in after]
    print('lily: %d lines, mean %.1f LUFS before, %.1f after, peak max %.1f dBTP' % (
        len(b), sum(b) / len(b), sum(l for l, _ in a) / len(a), max(p for _, p in a)))
    print('wav: %d files at %d Hz, %.1f MB' % (len(want), rate, sum(os.path.getsize(os.path.join(out, n + '.wav'))
                                                                    for n in want) / 1e6))


def mouth(path):
    """The digits of a 16-bit mono wav: each 1/MOUTH_RATE s its RMS against the line's 95th percentile."""
    with wave.open(path) as w:
        rate, s = w.getframerate(), array.array('h', w.readframes(w.getnframes()))
    n = rate // MOUTH_RATE
    rms = [(sum(x * x for x in s[i:i + n]) / len(s[i:i + n])) ** 0.5 for i in range(0, len(s), n)]
    loud = sorted(rms)[int(0.95 * (len(rms) - 1))]
    parts = [min(1.0, v / loud) if loud else 0.0 for v in rms]
    return ''.join('%d' % round(9 * p ** 0.8) if p >= MOUTH_QUIET else '0' for p in parts)


def step_mouth(work, lua):
    rows = ["%s='%s'," % (n, mouth(os.path.join(work, 'wav', n + '.wav'))) for n in sorted(names()['tour'])]
    with open(lua, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join([*lengths_lua({}).split('\n')[:3],
                           '-- Written by tools/tour/lily_voice/build.py: how wide her mouth is open through each wave, '
                           'as mouth.lua reads it.',
                           'return {', *rows, '}', '']))
    print('mouth: %d lines' % len(rows))


def step_project(work):
    proj = os.path.join(work, 'project')
    if os.path.isdir(proj): shutil.rmtree(proj)
    os.makedirs(os.path.join(proj, 'Config')); os.makedirs(os.path.join(proj, 'Content'))
    with open(os.path.join(proj, 'SB.uproject'), 'w', newline='\n') as f:
        json.dump({'FileVersion': 3, 'EngineAssociation': '4.26', 'Category': '',
                   'Description': "Lily's voice for SBO (cook only)",
                   'Plugins': [{'Name': 'PythonScriptPlugin', 'Enabled': True},
                               {'Name': 'EditorScriptingUtilities', 'Enabled': True}]}, f, indent=1)
    with open(os.path.join(proj, 'Config', 'DefaultGame.ini'), 'w', newline='\n') as f:
        f.write('[/Script/EngineSettings.GeneralProjectSettings]\nProjectName=SB\n\n'
                '[/Script/UnrealEd.ProjectPackagingSettings]\nbShareMaterialShaderCode=False\n'
                'bSharedMaterialNativeLibraries=False\nbUseIoStore=False\nUsePakFile=False\nbCookAll=True\n')
    with open(os.path.join(proj, 'Config', 'DefaultEngine.ini'), 'w', newline='\n') as f:
        f.write('[/Script/WindowsTargetPlatform.WindowsTargetSettings]\nDefaultGraphicsRHI=DefaultGraphicsRHI_DX11\n'
                '-TargetedRHIs=PCD3D_SM5\n+TargetedRHIs=PCD3D_SM5\n')
    print('project:', proj)


def step_import(work, ue, quality):
    proj = os.path.join(work, 'project', 'SB.uproject')
    wav = os.path.join(work, 'wav')
    logf = os.path.join(work, 'import_log.txt')
    if os.path.exists(logf): os.remove(logf)
    manifest = os.path.join(work, 'import.json')
    tasks = [{'file': os.path.join(wav, x), 'dest': '/Game/' + SUB, 'name': x[:-4], 'loop': False, 'quality': quality}
             for x in sorted(os.listdir(wav))]
    with open(manifest, 'w') as f: json.dump({'tasks': tasks, 'log': logf}, f)
    script = os.path.join(HERE, 'ue_import.py').replace('\\', '/')
    env = dict(os.environ, SBO_SP_AUDIO_MANIFEST=manifest)
    # -script= is split at spaces by UE, so the path goes through exec(open(...)).
    run([ue, proj, '-run=pythonscript', "-script=exec(open('%s').read())" % script, '-unattended', '-nopause',
         '-nosplash', '-stdout', '-AllowStdOutLogVerbosity'], env=env)
    text = open(logf, encoding='utf-8').read() if os.path.exists(logf) else ''
    if 'DONE' not in text: sys.exit('import did not finish: see ' + logf)
    if 'imported %d of %d' % (len(tasks), len(tasks)) not in text: sys.exit('import incomplete: see ' + logf)
    print('import: %d waves' % len(tasks))


def step_cook(work, ue):
    proj = os.path.join(work, 'project', 'SB.uproject')
    cooked = os.path.join(work, 'cooked')
    if os.path.isdir(cooked): shutil.rmtree(cooked)
    out = run([ue, proj, '-run=cook', '-targetplatform=WindowsNoEditor', '-unversioned', '-unattended', '-nopause',
               '-stdout', '-CookAll', '-OutputDir=' + cooked])
    with open(os.path.join(work, 'cook_log.txt'), 'w', encoding='utf-8') as f: f.write(out)
    m = re.search(r'Success - (\d+) error\(s\)', out)
    if not m or m.group(1) != '0': sys.exit('cook did not succeed: see ' + os.path.join(work, 'cook_log.txt'))
    print('cook: ok')


def find_cooked(work):
    for root, dirs, _ in os.walk(os.path.join(work, 'cooked')):
        if root.replace('\\', '/').endswith('/' + REL.replace(os.sep, '/')): return root
    sys.exit('nothing cooked at */' + REL)


def step_pack(work, out, retoc):
    src = find_cooked(work)
    os.makedirs(out, exist_ok=True)
    for ext in ('utoc', 'ucas', 'pak'):
        if os.path.exists(p := os.path.join(out, NAME + '.' + ext)): os.remove(p)
    stage = tempfile.mkdtemp(prefix='stage-', dir=work)
    shutil.copytree(src, os.path.join(stage, REL))
    utoc = os.path.join(out, NAME + '.utoc')
    def retoc_run(*args): return run([retoc, *args], cwd=os.path.dirname(retoc))
    retoc_run('to-zen', '--version', 'UE4_26', stage, utoc)
    for ext in ('utoc', 'ucas', 'pak'):
        p = os.path.join(out, NAME + '.' + ext)
        if not os.path.exists(p): sys.exit('retoc wrote no ' + p)
        print(p, os.path.getsize(p))
    listing = retoc_run('list', '--path', utoc)
    paths = [w for line in listing.splitlines() for w in line.split() if '/' in w]
    want = REL.replace(os.sep, '/') + '/'
    outside = [p for p in paths if not p.replace('../', '').lstrip('./').startswith(want)]
    if not paths or outside: sys.exit('paths outside %s: %s' % (want, outside or 'none listed'))
    # retoc 0.1.2 gave every package of this pak one package id, so the game found none of the waves (game test of
    # 2026-12-16). Each cooked .uasset must keep its own id and path.
    assets = len([f for f in os.listdir(src) if f.endswith('.uasset')])
    bundles = [line.split() for line in listing.splitlines() if 'ExportBundleData' in line]
    ids, names = {b[1] for b in bundles}, {b[-1] for b in bundles}
    if not (len(ids) == len(names) == len(bundles) == assets):
        sys.exit('retoc packed %d assets as %d package ids and %d paths: use retoc 0.1.5 or later'
                 % (assets, len(ids), len(names)))
    print('pack: %d paths under %s' % (len(paths), want))
    retoc_run('verify', utoc)
    shutil.rmtree(stage)
    print('PACK OK', utoc)


def main(a):
    def arg(k, default=None):
        if k in a: return os.path.abspath(a[a.index(k) + 1])
        if default is None: sys.exit('missing ' + k)
        return default
    def number(k, default): return int(a[a.index(k) + 1]) if k in a else default
    work, out = arg('--work'), arg('--out')
    steps = (a[a.index('--steps') + 1] if '--steps' in a else 'wav,mouth,project,import,cook,pack').split(',')
    os.makedirs(work, exist_ok=True)
    t0 = time.time()
    for s in steps:
        if s == 'wav': step_wav(arg('--media'), work, arg('--ffmpeg', shutil.which('ffmpeg') or 'ffmpeg'), number('--rate', RATE), arg('--lua', LUA),
                                 arg('--areas-lua', AREAS_LUA))
        elif s == 'mouth': step_mouth(work, arg('--mouths', MOUTHS_LUA))
        elif s == 'project': step_project(work)
        elif s == 'import': step_import(work, arg('--ue', UE), number('--quality', QUALITY))
        elif s == 'cook': step_cook(work, arg('--ue', UE))
        elif s == 'pack': step_pack(work, out, arg('--retoc', shutil.which('retoc')))
        else: sys.exit('unknown step ' + s)
    print('done in %.0f s' % (time.time() - t0))


if __name__ == '__main__':
    main(sys.argv[1:])
