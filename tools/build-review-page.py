#!/usr/bin/env python3
"""Round 3 review: native rendered PNGs only, document CSS never draws product UI."""
from pathlib import Path
import hashlib,json,shutil
home=Path.home(); out=home/'.claude/plans/archie-notch-r3'; img=out/'img'
img.mkdir(parents=True,exist_ok=True)
for src,dst in [('d1.png','r2-deck.png'),('d5-f0.png','r2-closed-listening-f0.png')]:
    shutil.copy2(home/'.claude/plans/archie-notch-r2/img'/src,img/dst)
for name in ('review-comments.js','review-anim.js'):
    shutil.copy2(home/'.claude/scripts'/name,out/name)
manifest=json.loads((img/'MANIFEST.json').read_text())
manifest=[e for e in manifest if e['view']!='copied']
for file,w,h in [('r2-deck.png',900,200),('r2-closed-listening-f0.png',404,38)]:
    manifest.append(dict(file=file,view='copied',variant='reference-round2',frame=None,
        fixture='archie-notch-r2/img/'+('d1.png' if w==900 else 'd5-f0.png'),
        sha=hashlib.sha256((img/file).read_bytes()).hexdigest(),widthPoints=w,heightPoints=h,scale=2))
(img/'MANIFEST.json').write_text(json.dumps(manifest,indent=2,sort_keys=True)+'\n')
def still(file,alt,reason,kind='wide'):
    return f'<figure class="{kind}"><img src="img/{file}" alt="{alt}"><figcaption class="static-by-design">STATIC BY DESIGN · {reason}</figcaption></figure>'
def strip(stem,label,width):
    frames='\n'.join(f'<img src="img/{stem}-f{i}.png" alt="{label} — frame {i+1} of 8">' for i in range(8))
    return f'<figure class="motion" style="--native-width:{width}px"><figcaption>ANIMATED · {label} · eight real frames</figcaption><div class="strip">{frames}</div></figure>'
def rec(text):
    return f'<div class="rec"><strong>Recommended — ignore freely</strong><p>{text}</p></div>'
def card(ident,title,text,media,cost,recommendation=''):
    return f'<section class="card opt" data-comment-id="notch/{ident}"><span class="chip proposal">PROPOSAL</span><h2>{title}</h2><p>{text}</p>{media}<p class="cost"><strong>Costs:</strong> {cost}</p>{recommendation}</section>'
page='''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Your notch — round 3</title><style>
:root{color-scheme:dark;font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display",sans-serif;background:#0e0c1a;color:#e8e4f5;font-size:14px;line-height:1.6}
*{box-sizing:border-box}body{margin:0}main{max-width:1000px;margin:auto;padding:32px 18px 60px}
header{margin:0 0 28px}h1{font-size:32px;line-height:1.15;letter-spacing:-.8px;margin:10px 0 12px}h2{font-size:22px;line-height:1.3;color:#c5b4f6;margin:10px 0 12px}h3{font-size:17px;margin:24px 0 10px}
p{margin:10px 0}header p,.cost,figcaption{color:#b4acc9}.eyebrow{font-size:11px;letter-spacing:.14em;text-transform:uppercase;color:#b9a7ff}
.card{background:#151226;border:1px solid #30283f;border-radius:14px;padding:22px;margin:0 0 22px;min-width:0}
.chip{display:inline-block;font-size:10px;font-weight:700;letter-spacing:.06em;padding:3px 9px;border-radius:20px;background:#262039;color:#c8c0d8}.proposal{background:#302144;color:#dcc6ff}
figure{margin:16px 0 18px;min-width:0}img{display:block;max-width:100%;width:100%;height:auto}figcaption{font-size:11px;line-height:1.5;margin:8px 0}
.rec{border-top:1px solid #4b3c62;margin-top:18px;padding-top:14px}.rec strong{display:block;color:#d6c2ff;font-size:12px}.rec p{margin-bottom:0}
.tile img{max-width:280px;margin:auto}.closed img{max-width:404px;margin:auto}.timeline img{max-width:640px;margin:auto}.deck img,.wide img{max-width:924px;margin:auto}
.motion .ra-stage,.motion .strip,.motion .ra-frames-view{max-width:var(--native-width);margin-left:auto;margin-right:auto}.motion .ra-controls{justify-content:center;flex-wrap:wrap}.strip img{max-width:100%}.cost{margin-top:16px}
@media(max-width:600px){main{padding:20px 12px 40px}.card{padding:16px}h1{font-size:27px}.rc-status-msg{white-space:normal!important}}
</style></head><body><main>
<header><div class="eyebrow">Notch · round 3</div><h1>The deck without filler. Archie when it’s closed.</h1><p>Music stays wide. Events replace the date tile. Market charts get sparklines. Click the proposals you want, then Send.</p></header>
<section class="card"><h2>§0 BASELINE</h2>
<span class="chip">Reference · last round</span><h3>The deck you asked to simplify</h3><p>Drop the apps, weather and date tile. Keep the wide music tile.</p>'''
page+=still('r2-deck.png','Last round’s deck with music, date, weather and apps','last round’s unchanged deck','deck')
page+='''<p class="cost"><strong>Costs:</strong> Space goes to apps, weather and a date you already have in the menu bar.</p>
<span class="chip">Reference · today's event timeline</span><h3>Your current event timeline</h3><p>The event timeline Boring Notch shows today; the proposals reuse this exact view inside the deck.</p>'''
page+=still('today-events.png','Current Boring Notch event list: Design review, Archie hardware session and Call with Sergey','the current event list with three example events today','timeline')
page+='''<p class="cost"><strong>Costs:</strong> Longer event lists need scrolling.</p>
<span class="chip">Reference · selected last round</span><h3>The closed listening look you selected</h3>'''
page+=still('r2-closed-listening-f0.png','Selected closed notch with listening wings','one reference frame; its moving version is in E2 below','closed')
page+='<p class="cost"><strong>Costs:</strong> Covers 180 pt of menu bar while Archie is active.</p></section>'
page+=card('deck-v2','E1 — The deck, no filler','Just music, today’s event timeline and the indices. Face ID stays in the top row. This preview uses E3b’s mini-cards for the indices.',still('e1.png','Native deck with wide music, the existing event list and three index mini-cards','a still layout comparison','deck'),'924 pt wide while open, nothing else.')
page+=card('indices-rows','E3a — Indices, rows with sparklines','Three rows, with a small chart beside each name and the value on the right. The preview uses example numbers.',still('e3a.png','Three index rows with green and red sparklines','fixed numbers and chart history for comparing layouts','tile'),'Dense; the sparkline is small.')
page+=card('indices-cards','E3b — Indices, three mini-cards','A small card for each index, with its chart underneath. The preview uses the same example numbers and chart history as E3a.',still('e3b.png','S&amp;P 500, NASDAQ and DOW mini-cards with sparklines','fixed numbers and chart history for comparing layouts','tile'),'Values are a size smaller than E3a.',rec('It reads like the Stocks widget you already know. The chart carries the colour, and nothing is a text table.'))
page+=card('closed-states','E2 — Archie owns the closed notch','The notch is hers while she listens, thinks or speaks; nothing opens, nothing to hover. Listening keeps the look you selected.', ''.join(strip('e2'+s,label,404) for s,label in [('l','Listening'),('s','Speaking'),('t','Thinking')]),'180 pt of menu bar covered while she is active.')
page+=card('closed-tall','E2b — Taller wings','The same states, with taller wings and a larger waveform so it reads from across the room. Listening is shown here.',strip('e2b','Listening · taller wings',404),'Covers the top 14 pt of whatever window sits under the notch while she is active.')
page+=card('closed-glow','E4 — Glow around the closed notch','A soft glow follows her real visual’s energy. Purple for listening and dictation, blue for speaking, softer purple for thinking. The notch itself cannot light up, so the glow lives on the screen around it.', ''.join(strip('e4'+s,label,248) for s,label in [('l','Listening / Dictation · glow'),('s','Speaking · glow'),('t','Thinking · glow')]),'A glow on a dark wallpaper is subtle; it shows state, not the waveform.')
page+=card('closed-glow-wings','E4b — Glow plus wings','Listening wings and the glow together. This can go with the deck and either index style.',strip('e4w','Listening · glow plus wings',428),'The busiest of the closed looks.',rec('Glow for state at a glance plus wings for the waveform, if you want both.'))
page+='''<section class="decided"><h2>§Decided</h2><p>No Archie tile. No glass. Apps, weather and the date tile are out of the deck.</p><p>If a notch visual ships, Archie’s floating strip must not play the same visualisation at the same time. One surface owns her state: the notch when Boring Notch is running, the strip otherwise.</p></section>
</main><script src="review-anim.js"></script><script src="review-comments.js"></script></body></html>
'''
(out/'page.html').write_text(page)
shutil.copy2(Path(__file__).with_name('review-round3-constants.md'),out/'page.md')
print(out/'page.html')
