#!/usr/bin/env python3
"""Validate the full review render class: membership, exact 2x sizes, hashes, motion."""
import hashlib
import json
import pathlib
import struct
import sys
from PIL import Image, ImageChops

root = pathlib.Path(sys.argv[1])
manifest = json.loads((root / 'MANIFEST.json').read_text())
expected = {'d1.png', 'd3.png', 'd4.png'} | {f'{stem}-f{i}.png' for stem in ('d2', 'd2s', 'd5') for i in range(8)}
assert len(manifest) == len(expected), (len(manifest), len(expected))
assert {e['file'] for e in manifest} == expected
for e in manifest:
    data = (root / e['file']).read_bytes()
    assert data[:8] == b'\x89PNG\r\n\x1a\n', e['file']
    actual = struct.unpack('>II', data[16:24])
    points = (404, 38) if e['file'].startswith('d5-') else (900, 200)
    assert actual == tuple(n * 2 for n in points), (e['file'], actual)
    assert (e['widthPoints'], e['heightPoints']) == points
    assert e['scale'] == 2
    assert hashlib.sha256(data).hexdigest() == e['sha'], e['file']
for stem in ('d2', 'd2s', 'd5'):
    assert len({e['sha'] for e in manifest if e['file'].startswith(stem + '-')}) == 8, stem
print(f'R1 RENDER files={len(manifest)} expected={len(expected)} missing=0')
print('R1 DIMENSIONS open=1800x400 closed=808x76 scale=2 motion_unique=8/8,8/8,8/8')
# All animated deck frames must retain the static toolbar and first three tiles.
# This catches SwiftUI offscreen cache omissions that distinct full-frame hashes miss.
base = Image.open(root / 'd1.png').convert('RGBA')
regions = [(0, 0, 1800, 120), (0, 120, 1496, 400)]
for stem in ('d2', 'd2s'):
    for i in range(8):
        name = f'{stem}-f{i}.png'
        actual = Image.open(root / name).convert('RGBA')
        for region in regions:
            difference = ImageChops.difference(actual.crop(region), base.crop(region))
            assert max(high for low, high in difference.getextrema()) <= 1, (name, 'static region changed', region)
print('R1 STATIC_REGIONS toolbar_and_unchanged_tiles=PASS frames=16')
