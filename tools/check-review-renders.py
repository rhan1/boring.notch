#!/usr/bin/env python3
"""Round 3 complete set, exact native dimensions, hashes, real motion and content controls."""
import hashlib, json, pathlib, struct, sys
from PIL import Image, ImageChops
root = pathlib.Path(sys.argv[1])
manifest = json.loads((root/'MANIFEST.json').read_text())
native = [e for e in manifest if e['view'] != 'copied']
stems = ('e2l','e2s','e2t','e2b','e4l','e4s','e4t','e4w')
expected = {'today-events.png','e1.png','e3a.png','e3b.png'} | {f'{stem}-f{i}.png' for stem in stems for i in range(8)}
assert len(native) == 68 and {e['file'] for e in native} == expected
for e in manifest:
    data = (root/e['file']).read_bytes()
    assert hashlib.sha256(data).hexdigest() == e['sha'], e['file']
    if e['view'] == 'copied': continue
    name = e['file']
    points = ((640,190) if name == 'today-events.png' else (924,200) if name == 'e1.png' else
              (280,120) if name.startswith('e3') else (404,52) if name.startswith('e2b') else
              (404,38) if name.startswith('e2') else (428,62) if name.startswith('e4w') else (248,62))
    assert struct.unpack('>II', data[16:24]) == tuple(n*2 for n in points), name
    assert (e['widthPoints'],e['heightPoints'],e['scale']) == (*points,2), name
for stem in stems:
    assert len({e['sha'] for e in native if e['file'].startswith(stem+'-')}) == 8, stem
# Positive content counters: a blank list/toolbar/chart cannot pass on dimensions alone.
def nonblack(file, box):
    im=Image.open(root/file).convert('RGB').crop(box)
    return sum(max(p)>55 for p in im.get_flattened_data())
assert nonblack('today-events.png',(40,40,1240,340)) > 1500, 'blank EventListView'
assert nonblack('e1.png',(40,40,1808,88)) > 350, 'blank toolbar'
for name in ('e3a.png','e3b.png'):
    im=Image.open(root/name).convert('RGB')
    colored=sum((g>r*1.3 and g>b*1.1) or (r>g*1.4 and r>b*1.4) for r,g,b in im.get_flattened_data())
    assert colored>350, (name,'missing sparkline color')
print('R1 RENDER files=68 expected=68 missing=0')
print('R1 MOTION unique_frames=8/8 ×8 strips')
# The approved music tile is preserved pixel-for-pixel (allow a one-level AA difference).
r2 = pathlib.Path.home()/'.claude/plans/archie-notch-r2/img/d1.png'
old = Image.open(r2).convert('RGBA').crop((64,120,664,360))
new = Image.open(root/'e1.png').convert('RGBA').crop((40,120,640,360))
assert max(high for low,high in ImageChops.difference(old,new).getextrema()) <= 1, 'music tile changed'
print('R1 CONTENT events_toolbar_sparklines=PASS music_unchanged=1')
