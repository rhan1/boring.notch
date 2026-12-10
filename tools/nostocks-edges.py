# Usage: python3 -I edges.py <png> <inset_pt>  — 2x renders. Background = alpha 0 or pure black.
# Prints the non-background bbox and whether the side bands (inset minus 2 pt) are all background.
import sys, zlib, struct
def load(path):
    d = open(path, 'rb').read(); assert d[:8] == b'\x89PNG\r\n\x1a\n'
    i = 8; idat = b''; w = h = 0
    while i < len(d):
        n, t = struct.unpack('>I4s', d[i:i+8]); body = d[i+8:i+8+n]; i += 12 + n
        if t == b'IHDR': w, h, bd, ct = struct.unpack('>IIBB', body[:10]); assert bd == 8 and ct == 6, (bd, ct)
        elif t == b'IDAT': idat += body
    raw = zlib.decompress(idat); bpp = 4; stride = w * bpp; rows = []; prev = bytearray(stride); p = 0
    for _ in range(h):
        f = raw[p]; line = bytearray(raw[p+1:p+1+stride]); p += 1 + stride
        for x in range(stride):
            a = line[x-bpp] if x >= bpp else 0; b = prev[x]; c = prev[x-bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(line)); prev = line
    return w, h, rows
path, inset = sys.argv[1], float(sys.argv[2])
w, h, rows = load(path)
bg = lambda r, x: r[4*x+3] == 0 or (r[4*x] < 8 and r[4*x+1] < 8 and r[4*x+2] < 8)
cols = [x for x in range(w) if any(not bg(r, x) for r in rows)]
band = int((inset - 2) * 2)
left_ok = all(bg(r, x) for r in rows for x in range(band)); right_ok = all(bg(r, x) for r in rows for x in range(w - band, w))
edge_ok = all(bg(r, 0) and bg(r, w - 1) for r in rows)
print(f"{path.split('/')[-1]}: {w}x{h}px = {w/2:g}x{h/2:g}pt content_x={cols[0]/2:g}..{(cols[-1]+1)/2:g}pt margins L={cols[0]/2:g} R={(w-cols[-1]-1)/2:g}pt edge_columns_background={edge_ok} side_bands_{band//2}pt_background={left_ok and right_ok}")
