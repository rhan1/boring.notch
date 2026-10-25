# Review fixture provenance

- `wallpaper.png`: fixed, downsized PNG conversion of macOS `/System/Library/Desktop Pictures/Sonoma.heic`; `album-art.png` is an 800×800 crop of the same local image. These are review artwork, with fixed fictional track `Evening Light`, artist/album `Review Sessions · Sonoma`.
- `listening/f00.png` … `f07.png`, `speaking/f00.png` … `f07.png`: byte-for-byte copies of `~/.claude/plans/archie-v29-voice-visuals/{listening,speaking}/f00..f07.png`. The supplied frames were generated from Archie's production Core Animation path. No Archie source is touched.
- `app-*.png`: bundled fallbacks exported read-only from Music, Calendar, Notes, Calculator under `/System/Applications`. At render time those application bundles' real icon resources are preferred, with no launch or NSWorkspace request.
- Date is the specified fixed `Sat Oct 25` (intentionally no year / current calendar lookup). Weather is fixed Singapore 24° / feels 29° / Partly Cloudy. Indices are fixed, exactly as specified.
- Closed notch snapshot: 224×38 pt. Main display geometry at capture: 1800 pt wide, left/right auxiliary areas 790 pt each, safe top 38 pt. Existing sizing formula is `1800 - 790 - 790 + 4 = 224`. Two 90 pt wings produce a 404×38 pt view. These values are fixed for deterministic cold renders.
- Every open view is 900×200 pt, every ImageRenderer uses scale 2. Deck tile total is 800 pt + three 12 pt gaps + two 32 pt margins = 900 pt. Toolbar y=20…44, deck y=60…180, bottom margin=20.
