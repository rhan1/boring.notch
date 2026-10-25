# notch-round2 report
STATUS: STAGED

## Dated log
- 2026-10-25 21:38 +0800: R1, R2 and cold V suite DONE. Staged review copied byte-identically; Git bundle verified; BUNDLE.READY present. Final report written only after all checks and readiness exist.
- 2026-10-25 21:06 +08: resumed; report and git log read first. No prior DONE lanes. Branch wt/notch-round2, merge base 50dc8c1. Inspected all eight supplied Launch Me images and real baseline/Archie frame. Loaded visual-review-pages skill. No delegation or visible browser.
- R1 in progress: true pre-App entry dispatch; fixture-backed SwiftUI deck and compact views. Three numbered deliverables are R1, R2, V.

## R1
DONE
R1 BUILD SUCCEEDED
R1 RENDER files=27 expected=27 missing=0
R1 NOLIVE boringNotch_pids_before=1 after=1 windows_created=0 live_app_mtime_unchanged=1
R1 CONTROL missing_fixture=exit_nonzero
R1 CONTROL blank_toolbar=fail
R1 DIMENSIONS open=1800x400 closed=808x76 scale=2 motion_unique=8/8,8/8,8/8
R1 STATIC_REGIONS toolbar_and_unchanged_tiles=PASS frames=16
- 2026-10-25 21:24 +08: final incremental xcodebuild succeeded; no review-source compiler errors. The fork has no unit-test target; native render gates are this round’s suite.
- Real SwiftUI views: boringNotch/Review/{ReviewRenderer,ReviewFixtures,ReviewDeckView}.swift; existing NotchShape reused. Entry dispatch at boringNotchApp.swift:17 precedes constructing DynamicNotchApp and all delegate/property wrappers. Flag absent calls original DynamicNotchApp.main(); merge-base diff confirms its init/body/delegate are unchanged.
- Source fixtures bundled with provenance README. All 16 Archie PNG copies verified byte-identical to the specified source frames. Album fixture is a local Sonoma wallpaper crop with fixed fictional track; no round-1 illustrations reused. Preferred display UUID matches measured main screen: 1800 wide, auxiliary areas 790 each, safe top 38; production formula gives fixed 224×38 closed snapshot, wings produce 404×38.
- Exact deck arithmetic: 300+120+260+120+3×12+2×32=900; height=20+24+16+120+20=200. ImageRenderer scale 2; exact PNG dimensions verified with PNG headers and metadata. Frame null explicitly encoded for static renders. All 27 SHA-256 values match their files.
- Isolation: NSWindow initializer audit installed only in render mode; created=0. Live PID set unchanged (82843), installed app mtime unchanged (1792513788). No production managers, network, MediaRemote, calendar, weather or XPC access occurs in render mode. No live process signals or application writes.
- RED missing-fixture control: album-art.png renamed inside isolated Debug app only, rc=1, output_files=0; restored in finally. GREEN: complete render rc=0, 27 files. Additional RED blank-toolbar copy retains valid manifest hashes but fails static-region comparison; GREEN all 16 animated deck frames preserve toolbar/unchanged tiles within 1/255 antialias tolerance.
- Visual inspection: six representative native images viewed. Initial image-tool display appeared to omit repeated toolbar patches; full-resolution pixels proved every toolbar present. This was a viewer artifact; report corrected. Per-frame SwiftUI root identity retained for isolated frame graphs.
- Evidence: raw/r1-build.log, r1-render.log, r1-isolation.json, r1-control.json, r1-static-red.log. Source/harness commits through 386db46; document generator 35c6bd6.

## R2
DONE
R2 QA pass=true warnings=0
R2 CONTROL broken_copy=fail
- Page and twin: ~/.claude/plans/archie-notch-r2/{page.html,page.md}; native output img/MANIFEST.json; reference/baseline image copies; unmodified review-comments.js and review-anim.js. Reproducible document generator committed in tools/build-review-page.py.
- Required headless review-qa.mjs completed at 1078 px: pass=true, failures=[], warnings=[]; fullpage-1x.png and mandatory zoom3x.png present. No visible browser, review-open.sh or server was opened. RED raw/qa-red/page.html is a full isolated copy with the D5 strip’s eight image files removed; pass=false with missing-image/render-fit failures, original untouched.
- Eyeballed raw/qa/fullpage-1x.png and seven full-width card crops, plus native representative PNGs. Card observations:
  - §0: actual open-notch baseline followed by three Launch Me screenshots; reference chips, cost lines and static labels fit the column.
  - D1: black slab, all six toolbar buttons, large music/date/weather tiles and four real system icons; no clipping.
  - D2: both listening and speaking players visible, proper labels and eight-frame controls; recommendation is inside this card below a hairline.
  - D3: three aligned index rows, white values, green/red changes; example-number and refresh behaviour wording is explicit.
  - D4: softly blurred wallpaper colours behind the same solid dark tiles; contrast cost is stated directly.
  - D5: 404 pt compact render centered at natural size; real waveform left, Listening right, 180 pt menu bar cost.
  - Keep: unchanged baseline repeated, REFERENCE chip, explicit reject copy; no approval hook.
- Five authored data-comment-id attributes, all on whole PROPOSAL cards, none on baseline/references/keep. Every rendered image has ANIMATED or STATIC BY DESIGN labelling. Three div.strip groups × eight source images. Only the supplied player animates the page; no HTML/CSS notch imitation.
- Exact proposal constants and all additional implementation constants documented in page.md. Market refresh is proposed behaviour only; current preview is explicitly fixed data.
- SKIP-VERIFY: worker page build — architect runs the browser

## V
DONE
VERIFY git_status_lines=0
VERIFY cold_BUILD_SUCCEEDED_count=1
VERIFY cold_render_rc=0
VERIFY renders_identical PASS n= 27
VERIFY CONTROL altered_hash=fail
VERIFY QA pass=true warnings=0
VERIFY live_pids_before=1 after=1 installed_app_mtime_unchanged=1
- 2026-10-25 21:35 +08: independent cold build succeeded in /tmp/notch-r2-cold with the required scheme/configuration/signing arguments. Directory birth time is after the V baseline snapshot (raw/v-directory.json), confirming fresh derived data. Build success count=1; cold executable exit=0, windows_created=0.
- Required SHA-256 comparison passed for all 27 native renders against the review page’s manifest. Additional complete-set dimensions/motion/static-region verifier also passed on cold output.
- GREEN literal: d1.png sha=500849aa4f3972c860718cb30eaec6dcb342263ec008549a05acba7aba38e591 => no mismatches. RED literal: d1.png sha=0000000000000000000000000000000000000000000000000000000000000000 => exactly [d1.png] mismatched. No good output was changed.
- Required cold review-qa run: pass=true, failures=[], warnings=[]; fullpage and 3x capture saved under raw/v-cold-qa. Original cold manifest preserved as raw/v-cold-manifest.json; raw/v-hashes.json and v-verification.log record the comparison/control.
- Live PID set still exactly [82843], equal to pre-R1 and pre-V snapshots. /Applications/boringNotch.app folder mtime remains 1792513788. No live app/process/Archie state touched. Source scope audit: only review files, fixtures, early launch dispatch, Xcode membership and review tooling/evidence. faceid remains 50dc8c1.
- Version cleanup: removed both generated derived-data directories (/tmp/notch-r2-cold and handoffs/notch-round2-work/dd) after copying evidence. No additional worktrees created; delivery worktree intentionally retained. git worktree list recorded in raw/cleanup-worktrees.txt; cleanup assertions in raw/cleanup.json. Broken-copy QA artifacts and native contact sheets are retained as evidence, not intermediate builds.
- Source tree was clean before V and after the cold suite. No unit-test target exists; the specified render/hash gate is the complete suite for this round.

## Delivery and cleanup
- Review: ~/.claude/plans/archie-notch-r2/page.html; constants/provenance twin page.md; img/MANIFEST.json with 27 native entries; img/baseline-open.png and img/ref/notch-{1,5,6}.jpg; copied review scripts.
- Staged bundle: ~/.claude/handoffs/notch-round2-work/staged/ contains archie-notch-r2/, evidence/, notch-round2.git.bundle, notch-round2.report.md, BUNDLE.MANIFEST.json, BUNDLE.READY. Bundle’s prerequisite is faceid base 50dc8c1; exact final branch commit recorded in BUNDLE.READY. Authoritative report is this file; a matching committed snapshot lives in review-evidence/notch-round2.md.
- All native images, copied references and scripts are identical between delivery and staging. Bundle manifest hashes every staged file except readiness markers and itself; readiness records its SHA-256. Marker copies also live at archie-notch-r2/BUNDLE.READY and handoffs/notch-round2-work/BUNDLE.READY for the supervisor/architect.
- Mechanical cleanup: our original derived-data directories were both removed and verified absent; /tmp/notch-r2-cold was subsequently recreated by a separate active architect verification (details below); git worktree list contains only existing faceid checkout and authorized wt/notch-round2 delivery worktree; no extra worktrees. Review folder approximately 16 MB, raw evidence approximately 39 MB, staged copy approximately 58 MB. Source tree clean after final evidence commit.
- No visible browser, docking, audio, network service calls, live app deployment/restart, Archie writes or protected configuration/memory edits. Only the explicitly requested headless review-qa script used browser internals. Architect owns interactive browser review/docking.
- SKIP-VERIFY: worker page build — architect runs the browser

- Cleanup follow-up, 2026-10-25 21:39 +08: the final absence assertion caught a NEW /tmp/notch-r2-cold born at 21:38:38, after our successful cleanup record. Read-only process inspection showed separate xcodebuild PID 89080, parent shell running the architect’s repeated cold suite. It was left untouched; no process was signalled and no files from that run were deleted. Historical removal of our own build remains proven in raw/cleanup.json; reuse timing is recorded in raw/external-cold-reuse.json. This independent architect repeat is outside this worker’s completed V run.

FINAL: R1 DONE; R2 DONE; V DONE
