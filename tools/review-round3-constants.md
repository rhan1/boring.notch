# Notch round 3 — constants and provenance

Every notch picture is a PNG from the fork’s native SwiftUI views through --render-review. CSS styles the document only. No deployment, live app changes, network, EventKit access, MediaRemote or Archie repository access. Eight real frames per animated strip from ~/.claude/plans/archie-v29-voice-visuals/{listening,speaking,thinking}/f00..f07.png, bundled unchanged. ImageRenderer scale 2. Manifest fields: file, view, variant, frame (null static), fixture, sha, widthPoints, heightPoints, scale. 68 native renders + 2 copied references.

## Baseline
- r2-deck.png copies round 2 img/d1.png unchanged (900×200 pt); r2-closed-listening-f0.png copies img/d5-f0.png unchanged (404×38 pt). Both view=copied, hashes verified.
- today-events.png uses EventListView(events:) in the actual BoringCalendar.swift, at today’s 640×190 pt open size, 20 pt padding on black, native NotchShape top=19 bottom=24.
- Three fixture EventModels use the existing memberwise initializer, today's local date: 10:00 Design review, 13:30 Archie hardware session, 16:00 Call with Sergey. Each lasts 30 minutes, attendance accepted, no all-day events, location, participants, reminders or recurrence. Calendar colour sRGB (0.73,0.65,1); no EKEvent or EKEventStore is required. Windowless snapshot adapter inside EventListView replaces only AppKit List’s unsupported container with a native VStack showing the visible static slice; the actual eventRow, filtering, fonts, colours, title limits and timeline are reused. Snapshot row insets horizontal10 / vertical5, leading−5 as production, separator0.5 pt grey20%; no automatic scroll during capture. No copied row UI exists in the review views. EventListView’s reminder service resolves lazily only in the reminder action, avoiding eager CalendarManager construction for supplied event data. Normal CalendarView remains unchanged.

## E1 — notch/deck-v2
- Slab 924×200 pt; black #000000, top radius 19, bottom radius 24, margins 20 on every side. Toolbar y=20…44; gap 16; tiles y=60…180. Tile gaps 12; 300+280+280+24+40=924. Tile radius 16, fill #1c1c1e.
- Buttons: 24 pt circles #2c2c2e, SF Symbols white 11 pt semibold, gaps 8. Left: house, tray.and.arrow.down, doc.on.clipboard. Right: faceid, gearshape. No timer.
- Music unchanged from round 2: 300×120 pt, album-art.png fills; black overlay 32%; fictional Evening Light title 17 pt bold, Review Sessions · Sonoma artist 12 pt semibold. Art thumb 24×24 radius4, heart.fill12. Padding10, vertical gap3. Scrub3 pt: progress white70% width164, track white25%. Times 1:24 and −2:18, 8 pt semibold. Controls backward.fill/pause.fill/forward.fill: 28 pt circles white20%, 11 pt bold, gaps12.
- Events tile 280×120 pt, padding12; Today title12 pt bold #8e8e93, title/list gap4; actual EventListView, its real scrolling behaviour and rows, clipped to tile bounds.
- Indices tile 280×120 pt uses E3b exactly; one E1 render.
- STATIC BY DESIGN; Costs: 924 pt wide while open, nothing else.

## E3 — indices
- Shared 280×120 pt fill #1c1c1e radius16. Names S&P 500 / NASDAQ / DOW. Values 5,815.20 / 18,518.61 / 42,114.40. Changes ▲ 0.42 % / ▼ 0.31 % / ▲ 0.15 %. Green #30d158 up, red #ff453a down; grey #8e8e93; white values.
- 40 points each. t=i/39, ripple=sin(7πt)*0.035+sin(19πt)*0.014. Up=0.28+0.40t+ripple. Down=0.72−0.36t+ripple. Flat-with-dip=0.56−0.25*exp(−((t−0.52)/0.17)^2)+0.035t+0.45*ripple. Shared normalised plotting domain0…1 preserves gentle slopes. SparklineShape uses native connected line segments with round joins/caps; stroke1.5 pt, fill linear gradient25% colour at top to0% at bottom.
- E3a notch/indices-rows: 3 rows36 pt, row gaps0, horizontal padding8. Name12 pt bold width60, sparkline72×18, column gap4, flexible spacer, value17 pt bold right-aligned monospaced digits, change11 pt bold below with gap1. STATIC BY DESIGN; Costs: dense; the sparkline is small.
- E3b notch/indices-cards: 3 mini-cards84×104 pt, gaps8 (total268 centred); radius12 fill #242426. Inner padding8, vertical spacing5; ticker11 pt bold, value16 pt bold, change11 pt bold, chart68×28 at bottom. Values fixed-size to retain exact16 pt font. STATIC BY DESIGN; Costs: values are a size smaller than E3a. Recommended — ignore freely: Stocks-like cards, colour carried by charts.
- Preview data only; no market calls. Later proposed live behaviour remains refresh once a minute while open, as in round2.

## E2 — Archie closed states
- notch/closed-states: D5 geometry unchanged, 224×38 pt closed notch plus90 pt wings left/right =>404×38 pt. Black; top radius6, bottom14. Real frame fits76×30 pt in left wing. Label12 pt bold in right wing: Listening #b9a7ff, Speaking #38bdf8, Thinking #b9a7ff. e2l/e2s/e2t-f0..7. ANIMATED; Costs: 180 pt menu bar while active.
- notch/closed-tall E2b: same90 pt wings, height52 (14 pt below38 menu bar), bottom radius14. Source frame scaled to120×36 pt, centred in90 pt wing and clipped to its bounds so nothing draws on hardware. Source canvas includes transparent padding. Label unchanged. e2b-f0..7 listening only. ANIMATED; Costs: top14 pt of window below notch.

## E4 — glow
- notch/closed-glow: closed notch224×38 pt, no wings. Outer glow band12 pt with a radial feather to transparent (24 concentric native strokes at0.5 pt intervals, quadratic falloff (1−distance/12)^2), hugging native NotchShape top6/bottom14. Fixed dark wallpaper context #121019; output248×62 pt includes12 pt outer margins for comparing the glow, with hardware at(12,12). No picture draws content inside the black hardware.
- Listening/Dictation #b9a7ff, Speaking #38bdf8, Thinking #b9a7ff at60%. e4l/e4s/e4t-f0..7. ANIMATED. Costs: subtle on dark wallpaper; state only, no waveform.
- Mean source luminance over all234×78 pixels, Rec.709 weights0.2126R+0.7152G+0.0722B in sRGB, alpha over black. Each state's min/max across its8 real frames maps linearly to opacity0.35…0.85. Thinking has an additional0.60 strength. No invented envelope.
- notch/closed-glow-wings E4b combines standard E2 listening wings plus the same E4 glow. Output428×62 pt (404×38 plus12 margin). e4w-f0..7. ANIMATED; Costs: busiest closed look. Recommended — ignore freely: glow for state at a glance plus wings for waveform, if he wants both.
- Hardware notch is black glass; inside animation cannot be visible. Glow lives on screen around it.

## Decided / later build requirement
No glass card, Archie tile card, apps/weather/date filler or timer. Selected listening is E2, not a separate proposal.
If a notch visual ships, Archie's floating strip must NOT play the same visualisation at the same time. One surface owns her state: notch when Boring Notch runs, strip otherwise, matching NotchPanelController’s existing yield-to-Boring-Notch rule. Later build requirement only, not implemented in Archie here.

## Document and interaction
- Single column max-width1000 px, background #0e0c1a, text #e8e4f5, cards #151226, border #30283f, violet headings #c5b4f6. Font system SF Pro, body14 px line-height1.6. Main padding32px 18px 60px; cards padding22 radius14 margin-bottom22. At600 px or narrower: main20px 12px 40px, card padding16, heading27 instead of32.
- Seven proposal hooks only: notch/deck-v2, indices-rows, indices-cards, closed-states, closed-tall, closed-glow, closed-glow-wings. References and §Decided have no hooks. Recommendations inside E3b and E4b cards.
- Eight strips,8 images each, div.strip. Supplied review-anim.js unmodified, default8 fps, pause/speed/frames controls; no custom animation JS/CSS. Every still/strip explicitly labelled. review-comments.js unmodified for whole-card approval.
- Reproduce with tools/build-review-page.py; exact constants maintained in tools/review-round3-constants.md. Complete-set validator tools/check-review-renders.py. Evidence in ~/.claude/handoffs/notch-round3-work/raw.
