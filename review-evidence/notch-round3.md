# notch-round3 report
STATUS: STAGED

## Dated log
- 2026-10-25 21:49 +08: read report and git log first; base 9c5ea38, clean wt/notch-round3. Three deliverables: R1, R2, V. Read round-2 spec and visual-review-pages skill. No visible browser or live service checks. Attempt 2 explicitly requires mechanical dispatches.

- 2026-10-25 22:18 +08: resumed, read report/git log first. Remaining R1 native capture/controls, R2 document, V cold suite/staging. Mechanical page generator/constants → Antigravity log `~/.claude/logs/gemini-20261025T141707Z.log`; mechanical verifier adaptation → Antigravity log `~/.claude/logs/gemini-20261025T141724Z.log`. Requested ~/.Codex wrapper path absent; existing wrapper found at ~/.claude/scripts/gemini-dispatch.sh. Manager retains native fidelity, all gates and visual review. No model pins.

## R1
DONE
- 2026-10-25 22:21 +08: addendum offscreen-window probe succeeded (raw/list-offscreen.png; offscreen_visible false windows_visible 0). Removed earlier reviewSnapshot/VStack workaround and restored actual EventListView List, row layout and scrolling unchanged. EventListView resolves CalendarManager lazily only for reminder actions, avoiding live service creation for supplied data. Actual row method remains unchanged.
- Render mode captures the current 640×190 event surface and the 256×78 event viewport in two deferred borderless NSWindows, never ordered front, always isVisible=false, cached at scale2, closed before writing. E1 embeds the resulting native list bitmap below its SwiftUI Today title, within 12 pt padding. Normal auto-scroll shows the final two events in the compact viewport, while baseline shows all three. All other captures use ImageRenderer; full NSWindow audit rejects any windows beyond these two. End-of-render visible count must be0. Local build, native renders and all controls passed. Music identical geometry/content; maximum edge AA delta2/255 (2 pixels at delta2; >99.7% exact), selected listening delta1/255.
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
DONE
R2 QA pass=true warnings=0
R2 CONTROL broken_copy=fail
R2 STRUCTURE cards=8 chipped_costed=8 proposals=7 strips=8 frames_per_strip=8 recommendations_inside=2 manifest=70 scripts_unchanged=2
- Both1078px pane and620px width passed: failures=[], warnings=[]. Mandatory fullpage and3x screenshots in raw/qa and raw/qa-620; final fullpage and3x crop inspected. Broken copy removes8 listening PNGs, returns pass=false (missing images/render fit), raw/qa-red and raw/r2-qa-red.log. Only the specified headless QA script used browser internals; no interactive browser or review-open.sh.
- Antigravity page task returned actual generator/constants files; syntax and diff checked, no fabrication. Manager corrected obsolete capture prose to match the successful unchanged native List capture and reran generator/QA. Source harness scripts copied byte-for-byte. Repeated native renders have identical hashes (all68).
- Eyeball baseline deck: prior apps/weather/date and the retained wide music are clearly visible, reference chip and cost present.
- Eyeball baseline events: all3 real native event rows and times, with the current open-notch shape; reference chip and scrolling cost present.
- Eyeball baseline closed: selected listening frame labelled as static reference and linked in prose to E2 motion.
- Eyeball E1: Today header uncut, padded native list shows final2 rows after normal auto-scroll, music unchanged, E3b charts readable.
- Eyeball E3a: three dense but readable rows, small green/red sparklines and full right-aligned values.
- Eyeball E3b: three separated mini-cards, full values and clean sparklines; recommendation inside this card.
- Eyeball E2: Listening, Speaking and Thinking each labelled with8-frame playback, original wing geometry preserved.
- Eyeball E2b: visibly taller wings and larger real listening waveform, 14pt cost stated.
- Eyeball E4: purple/blue/subdued-purple feathered glow hugging black hardware, state/energy visible; hardware limitation stated.
- Eyeball E4b: listening wings plus halo, recommendation inside this card and busiest-look cost explicit.
- Eyeball §Decided: plain information section, no hook, no glass or Archie tile; one visual owner stated.
- Exact geometry, palette, fonts, data formulas,0.2s offscreen layout settling, scale2 bitmap capture, dimensions and motion controls documented in page.md. Three existing EventModel memberwise initializers, no EventKit objects/store/access.
SKIP-VERIFY: worker page build — architect runs the browser

## V
DONE
VERIFY git_status_lines=0
VERIFY cold_BUILD_SUCCEEDED_count=1
VERIFY cold_render_rc=0
VERIFY renders_identical PASS n= 68
VERIFY CONTROL altered_hash=fail
VERIFY QA pass=true warnings=0
VERIFY live_pids_before=1 after=1 installed_app_mtime_unchanged=1
VERIFY windows_visible=0
- Independent cold build succeeded in fresh /tmp/notch-r3-cold (birthtime recorded after the baseline). Only dependency sources/artifacts were seeded locally; no app Build products or compiler caches reused. Added -disableAutomaticPackageResolution -skipPackageUpdates to prevent network updates. Cold build success count1, executable exit0; both invisible event hosting windows closed, final visible count0.
- All68 SHA-256 hashes match the review manifest byte for byte. In-memory altered expected hash produces exactly one mismatch (today-events.png); good output unchanged. Complete-set dimensions, real motion, content and preserved-music checks also passed on cold output. Evidence: raw/v-hashes.json, v-cold-manifest.json, v-cold-render.json, v-cold-build.log, v-verification.log.
- Repeated specified QA at1078px with pass=true, failures=[], warnings=[]; fullpage and3x capture retained in raw/v-cold-qa. Live PID still82843; /Applications/boringNotch.app mtime1792513788716958000 ns unchanged from pre-R1 and pre-V. Only current task branch committed; faceid50dc8c1 and round2 9c5ea38 unchanged.
- No unit-test target exists. This round's suite is R1's complete68-render/content/motion controls plus identical cold hashes and page QA; no swift test expected or run.
- Removed only this task's two derived-data directories after preserving evidence. No active cold build owned by another process; birthtime verified before deletion. raw/cleanup.json records sizes/removal; raw/cleanup-worktrees.txt retains exactly existing faceid, round2 and authorized round3 worktrees. Delivery worktree retained. Staged bundle and readiness markers created and hash-verified before final report closure.

## Delivery
- Review page: ~/.claude/plans/archie-notch-r3/page.html; page.md contains exact constants/provenance, img/MANIFEST.json lists68 native renders and2 copied references, both harness scripts copied unchanged.
- Staged handoff: ~/.claude/handoffs/notch-round3-work/staged/{archie-notch-r3/,evidence/,notch-round3.git.bundle,notch-round3.report.md,BUNDLE.MANIFEST.json,BUNDLE.READY}. Bundle prerequisite is9c5ea38; readiness records the final commit and manifest SHA. Marker copies also live at work/BUNDLE.READY and page/BUNDLE.READY. Source report snapshot committed in review-evidence/notch-round3.md.
- Every staged manifest entry hash verified and review files matched byte for byte, including native image manifest and scripts. Bundle verified with git bundle verify. Clean source tree before/after cold suite and after report commits. All work committed only on wt/notch-round3.
- No live application deployment/restart, interactive browser/docking, EventKit request, network service calls, MediaRemote calls, audio, launchd, Archie repository edit or rounds1–2 page edit. Architect owns interactive review/docking. Build requirement for later: one surface owns Archie's state; notch while Boring Notch runs, floating strip otherwise.

FINAL: R1 DONE; R2 DONE; V DONE
