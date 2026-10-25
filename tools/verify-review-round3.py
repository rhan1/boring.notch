#!/usr/bin/env python3
"""Render-suite controls and isolation. Never launch the normal app or touch its bundle."""
import hashlib,json,pathlib,shutil,subprocess,sys
h=pathlib.Path.home();work=h/'.claude/handoffs/notch-round3-work';raw=work/'raw';out=h/'.claude/plans/archie-notch-r3/img'
exe=work/'dd/Build/Products/Debug/boringNotch.app/Contents/MacOS/boringNotch'
def run(args):
    return subprocess.run([str(x) for x in args],capture_output=True,text=True)
def live():
    p=run(['pgrep','-x','boringNotch'])
    return dict(pids=p.stdout.splitlines(),mtime=pathlib.Path('/Applications/boringNotch.app').stat().st_mtime_ns)
before=live(); baseline=json.loads((raw/'baseline.json').read_text())
assert before['pids']==baseline['pids'] and before['mtime']==baseline['mtime']
fixture=exe.parent.parent/'Resources/ReviewFixtures/album-art.png';missing=fixture.with_suffix('.control-missing'); red=raw/'missing-fixture-output'
if missing.exists() and not fixture.exists():
    missing.rename(fixture)
if red.is_dir() and not red.is_symlink():
    shutil.rmtree(red)
elif red.exists() or red.is_symlink():
    red.unlink()
assert not missing.exists() and not red.exists()
try:
    fixture.rename(missing)
    control=run([exe,'--render-review',red])
    assert control.returncode!=0 and not red.exists(), (control.returncode,control.stdout,control.stderr)
finally:
    if missing.exists():
        missing.rename(fixture)
(raw/'r1-missing-fixture.json').write_text(json.dumps(dict(rc=control.returncode,stdout=control.stdout,stderr=control.stderr,output_files=0),indent=2))
print('R1 CONTROL missing_fixture=exit_nonzero')
green=run([exe,'--render-review',out]);(raw/'r1-render.log').write_text(green.stdout+green.stderr)
assert green.returncode==0, green.stderr
assert 'windows_visible=0' in green.stdout
check=run([sys.executable,'tools/check-review-renders.py',out]);assert check.returncode==0,check.stderr
print(check.stdout.strip())
# Altered manifest control, and blank content with a valid hash, must both fail.
redroot=raw/'render-red'
if redroot.is_dir() and not redroot.is_symlink():
    shutil.rmtree(redroot)
elif redroot.exists() or redroot.is_symlink():
    redroot.unlink()
shutil.copytree(out,redroot)
manifest=json.loads((redroot/'MANIFEST.json').read_text());manifest[0]['sha']='0'*64
(redroot/'MANIFEST.json').write_text(json.dumps(manifest))
invalid=run([sys.executable,'tools/check-review-renders.py',redroot]);assert invalid.returncode!=0
(raw/'r1-altered-hash.log').write_text(invalid.stdout+invalid.stderr)
shutil.copy2(out/'MANIFEST.json',redroot/'MANIFEST.json')
from PIL import Image
Image.new('RGBA',(1280,380),(0,0,0,255)).save(redroot/'today-events.png')
manifest=json.loads((redroot/'MANIFEST.json').read_text())
for e in manifest:
    if e['file']=='today-events.png':e['sha']=hashlib.sha256((redroot/e['file']).read_bytes()).hexdigest()
(redroot/'MANIFEST.json').write_text(json.dumps(manifest))
blank=run([sys.executable,'tools/check-review-renders.py',redroot]);assert blank.returncode!=0 and 'blank EventListView' in blank.stderr
(raw/'r1-blank-events.log').write_text(blank.stdout+blank.stderr)
print('R1 CONTROL altered_hash=fail blank_events_valid_hash=fail')
# A missing output, a wrong pixel size, and repeated motion must also fail.
for kind in ('membership','dimensions','motion'):
    if redroot.is_dir() and not redroot.is_symlink():
        shutil.rmtree(redroot)
    elif redroot.exists() or redroot.is_symlink():
        redroot.unlink()
    shutil.copytree(out,redroot)
    manifest=json.loads((redroot/'MANIFEST.json').read_text())
    if kind=='membership':
        manifest=[e for e in manifest if e['file']!='e3a.png']
    elif kind=='dimensions':
        p=redroot/'e3a.png'; Image.open(p).crop((0,0,558,240)).save(p)
        for e in manifest:
            if e['file']=='e3a.png':e['sha']=hashlib.sha256(p.read_bytes()).hexdigest()
    else:
        shutil.copy2(redroot/'e2l-f0.png',redroot/'e2l-f1.png')
        for e in manifest:
            if e['file']=='e2l-f1.png':e['sha']=hashlib.sha256((redroot/e['file']).read_bytes()).hexdigest()
    (redroot/'MANIFEST.json').write_text(json.dumps(manifest))
    bad=run([sys.executable,'tools/check-review-renders.py',redroot]);assert bad.returncode!=0,kind
    (raw/f'r1-{kind}-red.log').write_text(bad.stdout+bad.stderr)
print('R1 CONTROL missing_entry=fail wrong_size=fail repeated_motion=fail')

for state in ('listening','speaking','thinking'):
    for i in range(8):
        path=f'{state}/f{i:02}.png'
        assert (pathlib.Path('boringNotch/ReviewFixtures')/path).read_bytes()==(h/'.claude/plans/archie-v29-voice-visuals'/path).read_bytes()
after=live();assert before==after
(raw/'r1-isolation.json').write_text(json.dumps(dict(before=before,after=after,windows_visible=0,source_frames_identical=24),indent=2))
print(f"R1 NOLIVE boringNotch_pids_before={len(before['pids'])} after={len(after['pids'])} windows_visible=0 live_app_mtime_unchanged=1")
print('R1 EVENTS real_view=EventListView fixture_events=3')
for line in green.stdout.splitlines():
    if line.startswith('GLOW '):print('R1 '+line)
