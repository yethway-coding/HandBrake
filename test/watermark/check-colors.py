"""Check interior RGB pixels after WIC scaling, compositing and encoding."""
import subprocess

for arch in ("x64", "arm64"):
    for ext in ("jpg", "png"):
        path = f"encode-{arch}/bars-{ext}.mp4"
        rgb = subprocess.check_output([
            "ffmpeg", "-v", "error", "-i", path, "-frames:v", "1",
            "-vf", "crop=80:80:0:0", "-pix_fmt", "rgb24", "-f", "rawvideo", "-"
        ])
        for channel, x in enumerate((12, 40, 68)):
            offset = (40 * 80 + x) * 3
            pixel = list(rgb[offset:offset + 3])
            print(path, x, pixel)
            expected = [255 if i == channel else 0 for i in range(3)]
            if len(pixel) != 3 or max(abs(a - b) for a, b in zip(expected, pixel)) > 35:
                raise ValueError(f"{path} at x={x} expected {expected}, got {pixel}")
