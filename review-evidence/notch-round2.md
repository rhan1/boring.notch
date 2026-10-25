# notch-round2 report
STATUS: RUNNING lane V

## Dated log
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
IN PROGRESS
- Cold build will use fresh /tmp/notch-r2-cold; R1/R2 preserved DONE.
