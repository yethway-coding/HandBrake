"""Run from repository root after building the macOS app. Requires ffmpeg."""
import json
import subprocess
import tempfile
from pathlib import Path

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


def encode(name, layers, fail=False):
    preset['PresetList'][0]['PictureWatermarks'] = json.dumps(layers)
    config = tmp / (name + '.json')
    config.write_text(json.dumps(preset))
    output = tmp / (name + '.mp4')
    result = subprocess.run([cli, '--preset-import-file', config, '-Z', 'WM',
                             '-i', video, '-o', output, '--min-duration', '0',
                             '--crop', '0:0:0:0', '-E', 'copy:aac'],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    assert result.returncode == (3 if fail else 0), result.stdout[-2000:]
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
    encode('missing', [dict(red, path=str(tmp / 'missing.png'))], True)
    (tmp / 'invalid.png').write_bytes(b'invalid')
    encode('invalid', [dict(red, path=str(tmp / 'invalid.png'))], True)
    compile_test('model', 'macosx/HBWatermarkEditor.m')
    run(tmp / 'model', tmp / 'layers.json')
    compile_test('preview')
    run(tmp / 'preview', video, tmp / 'layers.json', tmp / 'still.png')
    assert pixel(tmp / 'second.mp4', 345, 130)[0] < 25
    for x, y in [(345, 130), (1210, 650)]:
        a, b = pixel(tmp / 'still.png', x, y), pixel(tmp / 'preview-test.mp4', x, y)
        assert max(abs(i - j) for i, j in zip(a, b)) < 25, (a, b)
    print('Watermark regression passed')
