#!/usr/bin/env python3
"""Offline CIE76 dominant-color and exact glow-boundary controls."""
import math
import sys
from collections import Counter
from pathlib import Path
from PIL import Image, ImageCms


def srgb_image(path):
    image = Image.open(path)
    if image.info.get('icc_profile'):
        import io
        image = ImageCms.profileToProfile(image, ImageCms.ImageCmsProfile(io.BytesIO(image.info['icc_profile'])), ImageCms.createProfile('sRGB'), outputMode='RGBA')
    return image.convert('RGBA')


def dominant(image):
    # Quantize visible saturated pixels to 8/255 bins; ignore black and the
    # wallpaper. The mode is the dominant non-black color, not the brightest.
    pixels = [p for p in image.get_flattened_data() if p[3] > 100 and max(p[:3]) > 100 and max(p[:3]) - min(p[:3]) > 35]
    assert pixels, 'blank waveform'
    bins = Counter(tuple(min(255, round(c / 8) * 8) for c in p[:3]) for p in pixels)
    return bins.most_common(1)[0][0]


def lab(rgb):
    c = [v / 255 for v in rgb]
    c = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c]
    x = (c[0]*.4124564 + c[1]*.3575761 + c[2]*.1804375) / .95047
    y = c[0]*.2126729 + c[1]*.7151522 + c[2]*.0721750
    z = (c[0]*.0193339 + c[1]*.1191920 + c[2]*.9503041) / 1.08883
    def f(t): return t ** (1/3) if t > (6/29)**3 else t / (3*(6/29)**2) + 4/29
    return (116*f(y)-16, 500*(f(x)-f(y)), 200*(f(y)-f(z)))


def delta(a, b): return math.sqrt(sum((x-y)**2 for x,y in zip(lab(a), lab(b))))


def glow(image):
    w, h = image.size
    bg = image.getpixel((0, 0))
    top = all(image.getpixel((x,y)) == bg for y in range(24) for x in range(w))
    left = any(image.getpixel((x,y)) != bg for x in range(24,48) for y in range(24,100))
    right = any(image.getpixel((x,y)) != bg for x in range(w-48,w-24) for y in range(24,100))
    bottom = any(image.getpixel((x,y)) != bg for x in range(48,w-48) for y in range(100,h))
    return top, left and right, bottom


def main():
    out = Path(sys.argv[1])
    refs = Path.home()/'.claude/plans/archie-v29-voice-visuals'
    for state in ('listening','speaking','thinking'):
        port, ref = dominant(srgb_image(out/f'wing-{state}.png')), dominant(srgb_image(refs/state/'f03.png'))
        distance = delta(port, ref)
        print(f'B2 PORT {state} dE={distance:.3f}', f'port={port} reference={ref}')
        assert distance <= 10, (state,distance)
        assert delta((255,0,0),ref) > 10
    print('B2 PORT CONTROL red_palette=rejected')
    for state in ('listening','speaking','thinking','dictating'):
        image = srgb_image(out/f'closed-{state}.png')
        assert glow(image) == (True,True,True), (state,glow(image))
        image.putpixel((10,10),(255,0,0,255))
        assert not glow(image)[0]
    print('B2 GLOW top_rows_background=1 sides=1 bottom=1')
    print('B2 GLOW CONTROL top_pixel=rejected')

if __name__ == '__main__': main()
