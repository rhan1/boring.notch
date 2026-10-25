#!/usr/bin/env python3
"""Build the review document around native PNGs; no product surface is HTML/CSS."""
from pathlib import Path
import shutil

home = Path.home()
out = home / '.claude/plans/archie-notch-r2'
out.mkdir(parents=True, exist_ok=True)
(out/'img/ref').mkdir(parents=True, exist_ok=True)
shutil.copy2(home/'.claude/plans/facemac-notch/img/baseline-open.png', out/'img/baseline-open.png')
for i in (1,5,6):
    shutil.copy2(home/f'.claude/plans/archie-notch-2026-10-25/ref/notch-{i}.jpg', out/f'img/ref/notch-{i}.jpg')
for script in ('review-comments.js','review-anim.js'):
    shutil.copy2(home/'.claude/scripts'/script, out/script)

def still(file, alt, reason):
    return f'<figure><img src="img/{file}" alt="{alt}"><figcaption class="static-by-design">STATIC BY DESIGN · {reason}</figcaption></figure>'

def strip(stem, label, compact=False):
    imgs = '\n'.join(f'<img src="img/{stem}-f{i}.png" alt="{label} — frame {i+1} of 8">' for i in range(8))
    return f'<figure class="{"compact" if compact else "motion"}"><figcaption>ANIMATED · {label} · eight real frames</figcaption><div class="strip">{imgs}</div></figure>'

def option(ident, title, body, media, costs, recommendation=''):
    return f'''<section class="card opt" data-comment-id="notch/{ident}" aria-labelledby="{ident}">
<span class="chip proposal">PROPOSAL</span><h2 id="{ident}">{title}</h2>
<p>{body}</p>{media}<p class="cost"><strong>Costs:</strong> {costs}</p>{recommendation}</section>'''

references = ''.join(f'<figure><img src="img/ref/notch-{i}.jpg" alt="Launch Me reference {i}"><figcaption class="static-by-design">STATIC BY DESIGN · reference screenshot</figcaption></figure>' for i in (1,5,6))
page = '''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>A wider notch — round 2</title>
<style>
:root{color-scheme:dark;font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display",sans-serif;background:#0e0c1a;color:#e8e4f5;font-size:14px;line-height:1.6}
*{box-sizing:border-box}body{margin:0}main{max-width:1000px;margin:0 auto;padding:32px 18px 60px}
header{margin:0 0 28px}h1{font-size:32px;line-height:1.15;letter-spacing:-.8px;margin:10px 0 12px}h2{font-size:22px;line-height:1.3;color:#c5b4f6;margin:10px 0 12px}h3{font-size:17px;margin:12px 0}
p{margin:10px 0}header p,.cost,figcaption{color:#b4acc9}.eyebrow{font-size:11px;letter-spacing:.14em;text-transform:uppercase;color:#b9a7ff}
.card{background:#151226;border:1px solid #30283f;border-radius:14px;padding:22px;margin:0 0 22px;min-width:0}
.chip{display:inline-block;font-size:10px;font-weight:700;letter-spacing:.08em;padding:3px 9px;border-radius:20px;background:#262039;color:#c8c0d8}.proposal{background:#302144;color:#dcc6ff}
figure{margin:16px 0 18px;min-width:0}img{display:block;max-width:100%;width:100%;height:auto}figcaption{font-size:11px;line-height:1.5;margin:8px 0}
.references{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px}.references figure{margin:8px 0}
.rec{border-top:1px solid #4b3c62;margin-top:18px;padding-top:14px}.rec strong{display:block;color:#d6c2ff;font-size:12px}.rec p{margin-bottom:0}
.compact .ra-stage{max-width:404px;margin-left:auto;margin-right:auto}.compact .strip{max-width:404px;margin:auto}.compact .ra-controls{justify-content:center;flex-wrap:wrap}
.strip img{max-width:100%}.cost{margin-top:16px}.baseline-label{margin-top:24px}.ra-controls{flex-wrap:wrap}
@media(max-width:600px){main{padding:20px 12px 40px}.card{padding:16px}h1{font-size:27px}.references{grid-template-columns:1fr}.rc-status-msg{white-space:normal!important}}
</style></head><body><main>
<header><div class="eyebrow">Notch · round 2</div><h1>A wider notch. A proper deck.</h1><p>The Launch Me direction, with Archie and market numbers alongside music and the calendar. Click the proposals you like, then Send. The deck, Archie and indices can go together.</p></header>
<section class="card" aria-labelledby="baseline"><span class="chip">REFERENCE</span><h2 id="baseline">§0 BASELINE — today’s open notch</h2><p>This is the notch you run today.</p>'''
page += still('baseline-open.png', 'Today’s real open Boring Notch, with AirDrop and file drop areas', 'a screenshot of today’s open notch')
page += f'''<p class="cost"><strong>Costs:</strong> Keeps today’s smaller layout and separate areas.</p>
<div class="baseline-label"><span class="chip">Reference · launchmeapp.com</span><h3>The look the user pointed at</h3><p>One wide slab, small round buttons, and a deck of large tiles.</p></div><div class="references">{references}</div><p class="cost"><strong>Costs:</strong> These show another app’s design; the proposals below adapt it to your notch.</p></section>'''
page += option('deck','D1 — The deck','One black slab, about 60 % of the screen, with music, the date, weather and four apps. Face ID stays in the top row.',still('d1.png','Native SwiftUI deck: music, Sat Oct 25, Singapore weather, and four app icons','the open layout stays still while you compare it'),'Uses more screen space while open; the calendar and music tiles make the notch taller.')
rec = '<div class="rec"><strong>Recommended — ignore freely</strong><p>D1 + D2 together: the deck is the Launch Me look, and the Archie tile puts her where music and the calendar already are instead of glowing around the notch. D4’s glass background is a taste call.</p></div>'
page += option('archie-tile','D2 — Archie in the deck','Replace the four-app tile with Archie. Her real listening and speaking visuals sit inside the tile, with a clear label below.',strip('d2','Archie listening')+strip('d2s','Archie speaking'),'Replaces the four app shortcuts while Archie is shown.',rec)
page += option('indices-tile','D3 — Market numbers in the deck','Replace weather with three clear index rows. Proposed behaviour: live numbers, refreshed once a minute while open. The preview shows fixed example numbers.',still('d3.png','Native SwiftUI index tile with S&amp;P 500, NASDAQ and DOW values','fixed example numbers let you judge the layout'),'Trades the weather tile for market numbers; prices may be up to a minute old.')
page += option('glass','D4 — Glass behind the deck','The same deck over a softly blurred wallpaper crop, darkened to keep the tiles readable.',still('d4.png','Native SwiftUI glass deck with blurred wallpaper and black overlay','a fixed wallpaper makes the background easy to compare'),'Text contrast depends on the wallpaper.')
page += option('closed-listening','D5 — Listening with the notch closed','Keep the deck closed. A small wing on the left shows Archie’s listening visual; the right wing says Listening.',strip('d5','Archie listening beside the closed notch',True),'The wings cover 180 pt of menu bar while she listens.')
page += '<section class="card" aria-labelledby="keep"><span class="chip">REFERENCE</span><h2 id="keep">Keep today’s notch</h2><p>An explicit reject option: keep the notch exactly as it is and reject this round’s proposals.</p>'
page += still('baseline-open.png','Keep today’s open notch unchanged','the current notch, shown again for comparison')
page += '<p class="cost"><strong>Costs:</strong> No wider deck, market tile or Archie tile.</p></section>\n</main><script src="review-anim.js"></script><script src="review-comments.js"></script></body></html>\n'
(out/'page.html').write_text(page)
(out/'page.md').write_text('''# Notch round 2 — constants and provenance

Review page: `page.html`. No installation or running-app changes. All proposal surfaces are the fork target’s real SwiftUI views rendered by its `--render-review` launch branch with ImageRenderer at scale 2. HTML/CSS style the review document only.

## Baseline and reference
- Real current open screenshot: `~/.claude/plans/facemac-notch/img/baseline-open.png`, copied unchanged, 1520×480 px.
- Supplied Launch Me shots 1, 5, 6 are copied unchanged under `img/ref/`, only shown in §0. All 8 supplied shots were inspected before implementation.
- Today’s open constants: 640×190 pt; top radius 19 pt, bottom radius 24 pt.
- Page column max-width 1000 px, centered; background #0e0c1a, text #e8e4f5, cards #151226, border #30283f, violet headings #c5b4f6. Main horizontal padding 18 px, card padding 22 px. At 600 px viewport or less: main 12 px, cards 16 px, references stack.

## Exact proposal constants
- D1 open slab 900×200 pt. Page says “about 60 % of the screen”, following the spec’s 1512 pt comparison screen: 900/1512 = 59.52 %. The measured current main display uses 1800 pt logical width; this round keeps the explicitly specified 900 pt constant.
- Black background #000000. Existing production NotchShape reused with top radius 19 pt and bottom radius 24 pt.
- Toolbar: 24 pt circles #2c2c2e, 11 pt semibold white SF Symbols. Left house, tray.and.arrow.down, doc.on.clipboard, timer; right faceid, gearshape. Button gap 8 pt. Toolbar y=20..44 pt; horizontal slab margins 32 pt. Gap below toolbar 16 pt.
- Tile deck y=60..180 pt, tile gaps 12 pt, tile radius 16 pt, tile fill #1c1c1e. Slab bottom margin 20 pt.
- Music 300×120 pt, fixed art image fills background, black overlay 32 %. Fixed title Evening Light (17 pt bold); artist/album Review Sessions · Sonoma (12 pt semibold). Thumbnail 24×24 pt, radius 4 pt; heart.fill 12 pt white. Content padding 10 pt, vertical gap 3 pt. Scrub 3 pt, foreground white 70 %, progress 164 pt, track white 25 %. Fixed times 1:24 / −2:18, 8 pt semibold. Controls backward.fill, pause.fill, forward.fill: 28 pt circles, white 20 %, symbol 11 pt bold, gaps 12 pt.
- Calendar 120×120 pt. Fixed Sat Oct 25; Sat 20 pt bold #ff453a, Oct 20 pt bold white, day 25 at 56 pt bold white; weekday/month gap 4 pt.
- Weather 260×120 pt; fixed sentence “24° now in Singapore feels 29° Partly Cloudy”, 22 pt bold. 24°, Singapore, 29° white; connective words/conditions #8e8e93. cloud.sun 22 pt bold white; text/symbol gap 6 pt; lines gap 2 pt; inner text width 232 pt.
- Apps 120×120 pt. Music, Calendar, Notes, Calculator in a 2×2 grid, icons 44 pt, gap 8 pt. Actual /System/Applications app icon resources read at render time; real exported icons bundled as fallbacks.
- D1 STATIC BY DESIGN: layout comparison, fixed data and artwork.
- D2 replaces Apps with Archie 120×120 pt. Actual supplied production-frame images fit 96×48 pt (96 pt maximum width), image/label gap 10 pt. Label 12 pt bold: Listening #b9a7ff / Speaking #38bdf8. Eight unmodified original source frames each, copied from ~/.claude/plans/archie-v29-voice-visuals/{listening,speaking}/f00..f07.png. Render output d2-f0..f7.png and d2s-f0..f7.png. ANIMATED: the original waveform is inside SwiftUI’s tile.
- D3 replaces Weather with Indices 260×120 pt, horizontal padding 12 pt, row gaps 8 pt. Row names 12 pt bold #8e8e93, name column 55 pt; values 20 pt bold white monospaced digits; changes 12 pt bold, #30d158 up / #ff453a down; row column gaps 6 pt.
  - S&P 500  5,815.20  ▲ 0.42 %
  - NASDAQ  18,518.61  ▼ 0.31 %
  - DOW  42,114.40  ▲ 0.15 %
  - STATIC BY DESIGN for fixed preview. Proposed live behaviour: refresh once a minute while open. No market service is implemented or accessed in this review.
- D4 same D1 view, fixture wallpaper crop scaled to fill 900×200 pt, blurred 24 pt and overlaid black at 60 %. STATIC BY DESIGN. Costs: text contrast depends on the wallpaper.
- D5 closed snapshot 224×38 pt plus 90 pt wings on each side => 404×38 pt. Main display width 1800, auxiliary regions 790+790, production formula 1800−790−790+4=224; safe top=38, default height mode matchRealNotchSize. Existing preferred display UUID matched this display. Closed top radius 6 pt, bottom 14 pt. Left waveform fits 76×30 pt within 90 pt wing; center space 224 pt; right wing label Listening, 12 pt bold #b9a7ff. Eight d5-f0..f7.png images, ANIMATED. Menu bar cost 180 pt while listening.
- Keep today’s notch: REFERENCE, baseline repeated, explicit reject option, no comment hook.
- Recommendation inside D2: D1 + D2 together, with D4 a taste call. Hooks only on the five proposal cards: notch/deck, notch/archie-tile, notch/indices-tile, notch/glass, notch/closed-listening.

## Animation and evidence
- Native frames rendered 2×: open 1800×400 px; closed 808×76 px. img/MANIFEST.json records file, native view, variant, frame (null for static), fixture provenance, SHA-256, point size and scale.
- Three eight-frame strips. Copied, unmodified review-anim.js provides playback at its default 8 fps (one-second preview loop), pause, speed and frames controls. No bespoke animation code or CSS.
- Copied unmodified review-comments.js provides proposal selection and comment collection when the architect serves/docks the page. No browser or local server is opened by this worker beyond the specifically requested headless review-qa command.
- Fixtures: local macOS Sonoma image, cropped for fictional album artwork; exact original Archie frames; fixed strings/date/weather/indices. No network, MediaRemote, calendar or weather access in render mode. No production service or live view model is constructed.
- Report and raw QA: ~/.claude/handoffs/notch-round2.report.md and ~/.claude/handoffs/notch-round2-work/raw/.
- Rebuild document with `python3 tools/build-review-page.py`. Native complete-set check: `python3 tools/check-review-renders.py <img-directory>`.
''')
print(out/'page.html')
