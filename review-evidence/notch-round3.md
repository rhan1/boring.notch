# notch-round3 report
STATUS: RUNNING lane R2

## Dated log
- 2026-10-25 21:49 +08: read report and git log first; base 9c5ea38, clean wt/notch-round3. Three deliverables: R1, R2, V. Read round-2 spec and visual-review-pages skill. No visible browser or live service checks. Attempt 2 explicitly requires mechanical dispatches.

- 2026-10-25 22:18 +08: resumed, read report/git log first. Remaining R1 native capture/controls, R2 document, V cold suite/staging. Mechanical page generator/constants → Antigravity log `~/.claude/logs/gemini-20261025T141707Z.log`; mechanical verifier adaptation → Antigravity log `~/.claude/logs/gemini-20261025T141724Z.log`. Requested ~/.Codex wrapper path absent; existing wrapper found at ~/.claude/scripts/gemini-dispatch.sh. Manager retains native fidelity, all gates and visual review. No model pins.

## R1
DONE
- 2026-10-25 22:21 +08: addendum offscreen-window probe succeeded (raw/list-offscreen.png; offscreen_visible false windows_visible 0). Removed earlier reviewSnapshot/VStack workaround and restored actual EventListView List, row layout and scrolling unchanged. EventListView resolves CalendarManager lazily only for reminder actions, avoiding live service creation for supplied data. Actual row method remains unchanged.
- Render mode captures the current 640×190 event surface and the 256×78 event viewport in two deferred borderless NSWindows, never ordered front, always isVisible=false, cached at scale2, closed before writing. E1 embeds the resulting native list bitmap below its SwiftUI Today title, within 12 pt padding. Normal auto-scroll shows the final two events in the compact viewport, while baseline shows all three. All other captures use ImageRenderer; full NSWindow audit rejects any windows beyond these two. End-of-render visible count must be0. Local build and native renders passed; complete controls pending. Music identical geometry/content; maximum edge AA delta2/255 (2 pixels at delta2; >99.7% exact), selected listening delta1/255.
- EventModel existing memberwise initializer supplies three local-today timed events; no EKEvent/EKEventStore or access request needed.

R1 BUILD SUCCEEDED
R1 RENDER files=68 expected=68 missing=0
R1 EVENTS real_view=EventListView fixture_events=3
R1 NOLIVE boringNotch_pids_before=1 after=1 windows_visible=0 live_app_mtime_unchanged=1
R1 MOTION unique_frames=8/8 ×8 strips
R1 GLOW opacity_min=0.35 opacity_max=0.85 from_frame_luminance=1

R1 CONTROL missing_fixture=exit_nonzero
R1 CONTROL altered_hash=fail blank_events_valid_hash=fail
R1 CONTROL missing_entry=fail wrong_size=fail repeated_motion=fail
- Full controls passed (raw/r1-verification.log); all24 source frames match originals byte for byte. Build exit0, render exit0. No offscreen fallback needed.

## R2
RUNNING — mechanical document review dispatched; manager QA pending.

## V
NOT STARTED
