# Notch round 3 — constants and provenance

Every notch picture is a PNG from the fork’s native SwiftUI views through --render-review. CSS styles the document only. No deployment, live app changes, network, EventKit access, MediaRemote or Archie repository access. Render isolation requires zero visible windows; the two deferred event-only hosting windows are never ordered and are closed before output. All other views use ImageRenderer. Eight real frames per animated strip from ~/.claude/plans/archie-v29-voice-visuals/{listening,speaking,thinking}/f00..f07.png, bundled unchanged. ImageRenderer scale 2. Manifest fields: file, view, variant, frame (null static), fixture, sha, widthPoints, heightPoints, scale. 68 native renders + 2 copied references.

## Baseline
- r2-deck.png copies round 2 img/d1.png unchanged (900×200 pt); r2-closed-listening-f0.png copies img/d5-f0.png unchanged (404×38 pt). Both view=copied, hashes verified.
- today-events.png uses EventListView(events:) in the actual BoringCalendar.swift, at today’s 640×190 pt open size, 20 pt padding on black, native NotchShape top=19 bottom=24.
- Three fixture EventModels use the existing memberwise initializer, today's local date: 10:00 Design review, 13:30 Archie hardware session, 16:00 Call with Sergey. Each lasts 30 minutes, attendance accepted, no all-day events, location, participants, reminders or recurrence. Calendar colour sRGB (0.73,0.65,1); no EKEvent or EKEventStore is required. The original EventListView List, filtering, row UI, typography, separators and auto-scroll are unchanged. CalendarManager is resolved lazily only in a reminder action, so rendering the supplied events never constructs live calendar services. NSHostingView on a borderless NSWindow (defer: true; never ordered; isVisible=false) captures the current event surface640×190 and event viewport256×78 at scale2 with cacheDisplay. Run loop settles for0.2 seconds after layout; bitmap uses8 bits/channel RGBA deviceRGB, then stores point size before caching. Both windows close before any output. The compact viewport follows the native auto-scroll to the final events (all3 supplied, last2 visible); baseline fits all3. No row-container workaround remains, and no fallback is used. E1 composes this native viewport bitmap beneath the native SwiftUI Today title. No EventKit store or access request is needed.

## E1 — notch/deck-v2
- Slab 924×200 pt; black #000000, top radius 19, bottom radius 24, margins 20 on every side. Toolbar y=20…44; gap 16; tiles y=60…180. Tile gaps 12; 300+280+280+24+40=924. Tile radius 16, fill #1c1c1e.
- Buttons: 24 pt circles #2c2c2e, SF Symbols white 11 pt semibold, gaps 8. Left: house, tray.and.arrow.down, doc.on.clipboard. Right: faceid, gearshape. No timer.
- Music unchanged from round 2: 300×120 pt, album-art.png fills; black overlay 32%; fictional Evening Light title 17 pt bold, Review Sessions · Sonoma artist 12 pt semibold. Art thumb 24×24 radius4, heart.fill12. Padding10, vertical gap3. Scrub3 pt: progress white70% width164, track white25%. Times 1:24 and −2:18, 8 pt semibold. Controls backward.fill/pause.fill/forward.fill: 28 pt circles white20%, 11 pt bold, gaps12.
- Events tile 280×120 pt, padding12; Today title12 pt bold #8e8e93, title height14 pt, title/list gap4; list viewport256×78 pt; actual EventListView, its real scrolling behaviour and rows, clipped to tile bounds.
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
- Single column max-width1000 px centered (`main { max-width: 1000px; margin: auto; padding: 32px 18px 60px }`).
- Dark ground house style: `color-scheme: dark; font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif; background: #0e0c1a; color: #e8e4f5; font-size: 14px; line-height: 1.6`. Card background `#151226`, border `1px solid #30283f`, border-radius `14px`, padding `22px`, margin `0 0 22px`, `min-width: 0`.
- Typography & hierarchy: `h1` 32px line-height 1.15 letter-spacing −0.8px margin 10px 0 12px; `h2` 22px line-height 1.3 color `#c5b4f6` margin 10px 0 12px; `h3` 17px margin 24px 0 10px; `p` margin 10px 0; muted text (`header p`, `.cost`, `figcaption`) color `#b4acc9`. Eyebrow 11px letter-spacing 0.14em uppercase color `#b9a7ff`.
- Chips: 10px bold letter-spacing 0.06em padding 3px 9px radius 20px. Reference chip background `#262039`, text `#c8c0d8`; proposal chip background `#302144`, text `#dcc6ff`.
- Baseline section: heading `§0 BASELINE`, three reference options with chips (`Reference · last round`, `Reference · today's event timeline`, `Reference · selected last round`), no comment hooks.
- Baseline closed f0 static reference `r2-closed-listening-f0.png` labelled `STATIC BY DESIGN · one reference frame; its moving version is in E2 below`, displayed at 404 pt width (`.closed img { max-width: 404px; margin: auto }`), pointing to E2 animation.
- Point widths for all stills & deck: open deck 924 pt (`.deck img, .wide img { max-width: 924px; margin: auto }`); current event timeline 640 pt (`.timeline img { max-width: 640px; margin: auto }`); closed notch baseline 404 pt (`.closed img { max-width: 404px; margin: auto }`); E3 index tiles 280 pt (`.tile img { max-width: 280px; margin: auto }`). Source snapshots are 2x.
- Animation display widths (`--native-width` on `.motion .ra-stage, .motion .strip, .motion .ra-frames-view { max-width: var(--native-width); margin-left: auto; margin-right: auto }`): standard wings 404 px (`e2l`, `e2s`, `e2t`, `e2b`); glow 248 px (`e4l`, `e4s`, `e4t`); both glow + wings 428 px (`e4w`). Controls centered and wrapped (`.motion .ra-controls { justify-content: center; flex-wrap: wrap }`).
- Seven proposal hooks only: `notch/deck-v2`, `notch/indices-rows`, `notch/indices-cards`, `notch/closed-states`, `notch/closed-tall`, `notch/closed-glow`, `notch/closed-glow-wings` (all on whole `.card.opt` visual containers). Baseline and §Decided have no comment hooks.
- Decided section: heading `§Decided`, no hooks, standing note that one surface owns state: the notch when Boring Notch runs, the strip otherwise.
- Recommendations inside E3b AND E4b only: hairline-separated block at bottom of card (`border-top: 1px solid #4b3c62; margin-top: 18px; padding-top: 14px`), exact heading `Recommended — ignore freely` (`color: #d6c2ff; font-size: 12px; display: block`), one-to-two sentence reasoning. No routing table or arbitrary new recommendations.
- Plain English page: no internal/QA vocabulary on page (no gates, lanes, goldens, literals, specs, worktrees, fixtures); no CSS imitation of native surfaces; no own animations.
- Animation player: eight strips, 8 images each, wrapped in `<div class="strip">`. Supplied `review-anim.js` unmodified (default 8 fps, pause, 0.5x/1x/2x speed, frames toggle); no custom animation JS/CSS.
- Approval harness: supplied `review-comments.js` unmodified for click-to-approve on whole proposal cards.
- Mobile responsive breakpoint: at 600px or narrower (`@media(max-width:600px)`), main padding 20px 12px 40px, card padding 16px, h1 font-size 27px, `.rc-status-msg { white-space: normal !important }`.
- Generator output path: `~/.claude/plans/archie-notch-r3`, manifest preserves 68 native entries plus 2 copied references (total 70 entries).
- Reproduce with tools/build-review-page.py; exact constants maintained in tools/review-round3-constants.md. Complete-set validator tools/check-review-renders.py. Evidence in ~/.claude/handoffs/notch-round3-work/raw.
