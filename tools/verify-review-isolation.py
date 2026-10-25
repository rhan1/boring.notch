#!/usr/bin/env python3
"""Run only the review executable; compare the live app and PID set read-only."""
import json
import pathlib
import subprocess
import sys

binary, destination, evidence = map(pathlib.Path, sys.argv[1:])
def live_state():
    result = subprocess.run(['pgrep', '-x', 'boringNotch'], text=True, capture_output=True)
    return {'pids': sorted(result.stdout.split()), 'mtime': pathlib.Path('/Applications/boringNotch.app').stat().st_mtime_ns}
before = live_state()
result = subprocess.run([str(binary), '--render-review', str(destination)], text=True, capture_output=True)
after = live_state()
evidence.parent.mkdir(parents=True, exist_ok=True)
evidence.write_text(json.dumps({'before': before, 'after': after, 'rc': result.returncode,
                               'stdout': result.stdout, 'stderr': result.stderr}, indent=2))
print(result.stdout, end='')
if result.stderr:
    print(result.stderr, file=sys.stderr, end='')
assert result.returncode == 0, result.returncode
assert before == after, (before, after)
assert 'windows_visible=0' in result.stdout, result.stdout
print(f"R1 NOLIVE boringNotch_pids_before={len(before['pids'])} after={len(after['pids'])} windows_visible=0 live_app_mtime_unchanged=1")
