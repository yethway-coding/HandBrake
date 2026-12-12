"""Run from repository root after building the macOS app. Requires ffmpeg."""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--videotoolbox', action='store_true',
                    help='also require hardware HEVC, AAC passthrough and Myanmar SRT burn-in')
options = parser.parse_args()
root = Path.cwd()
cli = root / 'build/xroot/HandBrakeCLI'


def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)


def ffmpeg(*args):
    return subprocess.check_output(['ffmpeg', '-loglevel', 'error', *args])


def pixel(file, x, y, time=0):
    return tuple(ffmpeg('-ss', str(time), '-i', file, '-vf',
                        f'crop=8:8:{x}:{y},scale=1:1', '-frames:v', '1',
                        '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-'))


def compile_test(name, *extra):
    run('clang', '-fobjc-arc', '-fmodules', '-fmodules-cache-path=build/modcache',
        '-Fbuild/xroot', '-Imacosx', '-framework', 'Cocoa', '-framework', 'HandBrakeKit',
        f'-Wl,-rpath,{root}/build/xroot', f'test/watermark/{name}.m', *extra,
        '-o', tmp / name)


def encode(name, layers, fail=False, extra=(), source=None):
    preset['PresetList'][0]['PictureWatermarks'] = json.dumps(layers)
    config = tmp / (name + '.json')
    config.write_text(json.dumps(preset))
    output = tmp / (name + '.mp4')
    result = subprocess.run([cli, '--preset-import-file', config, '-Z', 'WM',
                             '-i', source or video, '-o', output, '--min-duration', '0',
                             '--crop', '0:0:0:0', '-E', 'copy:aac', *extra],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    assert result.returncode == (3 if fail else 0), result.stdout[-2000:]
    if 'vt_h265' in extra:
        for marker in (b'videoencoder.ave.hevc', b'AAC Passthru', b'0 decoder errors'):
            assert marker in result.stdout, result.stdout[-2000:]
    return output


with tempfile.TemporaryDirectory(dir=root / 'build') as folder:
    tmp = Path(folder)
    video = tmp / 'source.mp4'
    ffmpeg('-f', 'lavfi', '-i', 'testsrc2=size=1280x720:rate=24', '-f', 'lavfi',
           '-i', 'sine=frequency=440', '-t', '4', '-c:v', 'libx264',
           '-preset', 'ultrafast', '-c:a', 'aac', video)
    ffmpeg('-f', 'lavfi', '-i', 'color=red@0.5:s=120x60,format=rgba',
           '-frames:v', '1', tmp / 'red.png')
    ffmpeg('-f', 'lavfi', '-i', 'color=blue:s=80x80', '-frames:v', '1', tmp / 'blue.jpg')
    run(cli, '--preset-export', 'WM', '--preset-export-file', tmp / 'base.json',
        '-e', 'x264', '-q', '22', '--encoder-preset', 'fast', '-E', 'copy:aac',
        '--crop', '0:0:0:0')
    preset = json.loads((tmp / 'base.json').read_text())
    red = dict(path=str(tmp / 'red.png'), enabled=True, iw=120, ih=60,
               position=9, x=340, y=100, marginX=16, marginY=16,
               width=120, height=60, scale=100, lock=True, relative=False,
               opacity=100, entire=True, start=0, end=4, fadeIn=0, fadeOut=0)
    blue = dict(red, path=str(tmp / 'blue.jpg'), position=8, width=80,
                height=80, iw=80, ih=80)
    off = encode('off', [dict(red, enabled=False)])
    output = encode('layers', [red, blue])
    assert pixel(off, 345, 130)[0] < 25
    assert 85 < pixel(output, 345, 130)[0] < 170
    assert pixel(output, 1210, 650)[2] > 220
    assert pixel(output, 1210, 650)[1] < 30
    timed = encode('timed', [dict(blue, position=9, x=100, width=180, opacity=80,
                                  entire=False, start=.5, end=3.5, fadeIn=1, fadeOut=1)])
    samples = [pixel(timed, 145, 135, t)[2] for t in (.2, 1, 2, 3, 3.8)]
    assert samples[0] < samples[1] < samples[2] > samples[3] > samples[4], samples
    if options.videotoolbox:
        subtitle = tmp / 'sample.srt'
        subtitle.write_text('1\n00:00:00,200 --> 00:00:03,800\nမြန်မာစာ စမ်းသပ်ခြင်း\n',
                            encoding='utf-8')
        vt = ('-e', 'vt_h265', '--encoder-preset', 'speed', '--disable-hw-decoding')
        control = encode('no-subtitles', [red, blue], extra=vt)
        hardware = encode('hevc', [red, blue], extra=vt + (
            '--srt-file', subtitle, '--srt-codeset', 'UTF-8', '--srt-burn=1'))

        def subtitle_region(path):
            return ffmpeg('-ss', '2', '-i', path, '-vf', 'crop=800:160:240:560',
                          '-frames:v', '1', '-pix_fmt', 'gray', '-f', 'rawvideo', '-')

        # Check for visible burn-in independently of the two logo regions.
        pair = zip(subtitle_region(control), subtitle_region(hardware))
        changed = sum(abs(a - b) > 80 for a, b in pair)
        assert changed > 200, changed
        assert 85 < pixel(hardware, 345, 130, 2)[0] < 170
        assert pixel(hardware, 1210, 650, 2)[2] > 220

        def audio_hash(path):
            return ffmpeg('-i', path, '-map', '0:a:0', '-c', 'copy', '-f', 'hash', '-')

        assert audio_hash(off) == audio_hash(hardware)
        # Measure the displayed bounds on a black canvas so the video cannot
        # contribute any bright pixels to the logo or subtitle regions.
        black = tmp / 'black.mp4'
        ffmpeg('-f', 'lavfi', '-i', 'color=black:s=1920x1080:r=24:d=5',
               '-c:v', 'libx264', '-preset', 'ultrafast', black)
        ffmpeg('-f', 'lavfi', '-i', 'color=white:s=162x162',
               '-frames:v', '1', tmp / 'square.png')
        square = dict(red, position=1, path=str(tmp / 'square.png'),
                      iw=162, ih=162, width=162, height=162)
        for num, den in [(1, 1), (27, 20), (4, 5)]:
            movie = encode(f'par-{num}', [square], source=black, extra=(
                '-e', 'vt_h265_10bit', '--encoder-preset', 'speed', '-q', '70',
                '--custom-anamorphic', '--no-keep-display-aspect',
                '--pixel-aspect', f'{num}:{den}', '--srt-file', subtitle,
                '--srt-codeset', 'UTF-8', '--srt-burn=1'))
            frame = ffmpeg('-ss', '1', '-i', movie, '-frames:v', '1',
                           '-vf', 'scale=round(iw*sar):ih,setsar=1',
                           '-pix_fmt', 'gray', '-f', 'rawvideo', '-')
            width = 1920 * num // den
            assert len(frame) == width * 1080
            for index, region in enumerate((frame[:width*540], frame[width*540:])):
                ys, xs = zip(*(divmod(i, width) for i, value in enumerate(region)
                               if value > 100))
                bounds = (max(xs) - min(xs) + 1, max(ys) - min(ys) + 1)
                assert abs(min(xs) + max(xs) + 1 - width) <= 5, bounds
                if index == 0:
                    assert all(abs(v - 162) <= 2 for v in bounds), bounds
                elif num == 1:
                    reference = bounds
                else:
                    assert max(abs(a-b) for a, b in zip(bounds, reference)) <= 3, bounds
    encode('missing', [dict(red, path=str(tmp / 'missing.png'))], True)
    (tmp / 'invalid.png').write_bytes(b'invalid')
    encode('invalid', [dict(red, path=str(tmp / 'invalid.png'))], True)
    compile_test('model', 'macosx/HBWatermarkEditor.m')
    run(tmp / 'model', tmp / 'layers.json')
    compile_test('preview')
    if options.videotoolbox:
        wide = tmp / 'wide.png'
        run(tmp / 'preview', black, tmp / 'par-27.json', wide, 'anamorphic')
        pixels = ffmpeg('-i', wide, '-pix_fmt', 'gray', '-f', 'rawvideo', '-')
        ys, xs = zip(*(divmod(i, 2592) for i, value in enumerate(pixels) if value > 100))
        assert abs(max(xs) - min(xs) - 161) <= 2
        assert abs(max(ys) - min(ys) - 161) <= 2
    run(tmp / 'preview', video, tmp / 'layers.json', tmp / 'still.png')
    assert pixel(tmp / 'second.mp4', 345, 130)[0] < 25
    for x, y in [(345, 130), (1210, 650)]:
        a, b = pixel(tmp / 'still.png', x, y), pixel(tmp / 'preview-test.mp4', x, y)
        assert max(abs(i - j) for i, j in zip(a, b)) < 25, (a, b)
    print('Watermark regression passed')
