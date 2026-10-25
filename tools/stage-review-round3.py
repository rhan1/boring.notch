#!/usr/bin/env python3
"""Stage a hash-auditable review handoff, without modifying the live app."""
import hashlib,json,pathlib,shutil,subprocess
h=pathlib.Path.home();work=h/'.claude/handoffs/notch-round3-work';stage=work/'staged';page=h/'.claude/plans/archie-notch-r3'
stage.mkdir(parents=True,exist_ok=True)
for marker in [stage/'BUNDLE.READY',work/'BUNDLE.READY',page/'BUNDLE.READY']:
    marker.unlink(missing_ok=True)
shutil.copytree(page,stage/'archie-notch-r3',dirs_exist_ok=True)
shutil.copytree(work/'raw',stage/'evidence',dirs_exist_ok=True)
shutil.copy2(h/'.claude/handoffs/notch-round3.report.md',stage/'notch-round3.report.md')
subprocess.run(['git','bundle','create',str(stage/'notch-round3.git.bundle'),'9c5ea38..HEAD'],check=True)
subprocess.run(['git','bundle','verify',str(stage/'notch-round3.git.bundle')],check=True)
entries=[]
for p in sorted(stage.rglob('*')):
    if p.is_file() and p.name not in ['BUNDLE.MANIFEST.json','BUNDLE.READY']:
        entries.append(dict(file=str(p.relative_to(stage)),sha=hashlib.sha256(p.read_bytes()).hexdigest(),bytes=p.stat().st_size))
m=stage/'BUNDLE.MANIFEST.json';m.write_text(json.dumps(entries,indent=2)+'\n')
assert all(hashlib.sha256((stage/e['file']).read_bytes()).hexdigest()==e['sha'] for e in entries)
ready=dict(status='READY',commit=subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip(),base='9c5ea38',files=len(entries),manifest_sha=hashlib.sha256(m.read_bytes()).hexdigest())
for marker in [stage/'BUNDLE.READY',work/'BUNDLE.READY',page/'BUNDLE.READY',stage/'archie-notch-r3/BUNDLE.READY']:
    marker.write_text(json.dumps(ready,indent=2)+'\n')
print(json.dumps(ready))
