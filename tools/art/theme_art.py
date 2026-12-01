# Theme decoration textures for the PetSkillScout window (own art, generated).
# Usage: python -I tools/art/theme_art.py PetSkillScout/Textures/Theme [preview_dir]
# Every theme gets its own details, not only colours:
#   journal   - Hunter's Journal: green leather with map contour lines, gold
#               corners with a vine and arrowheads, gold double trim.
#   moonglade - Moonglade: night sky with stars and nebula, silver crescent
#               corners, a starry trim.
#   classic   - "WoW": dark wood planks, bronze brackets with rivets.
#   blizzard  - "Classic": stone (existing), gold corners with a ruby.
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

SS = 4  # supersampling for clean edges


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


# --- helpers -----------------------------------------------------------------
def tile_noise(n, scale, seed, octaves=4):
    """Tileable value noise in [0,1], n x n, smooth (wrap-around blur)."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((n, n))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        cells = max(2, int(n / scale * (2 ** o)))
        g = rng.random((cells, cells))
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
        # make it tile: blend with rolled copy at the seams by blurring a 3x3 tiled field
        big = np.tile(np.array(img, dtype=float), (3, 3))
        bimg = Image.fromarray(big.astype(np.uint8)).filter(ImageFilter.GaussianBlur(n / cells / 2.5))
        a = np.array(bimg, dtype=float)[n:2 * n, n:2 * n] / 255
        acc += a * amp
        tot += amp
        amp *= 0.5
    acc /= tot
    acc = (acc - acc.min()) / (acc.max() - acc.min() + 1e-9)
    return acc


def wrap_blur(arr, r):
    n0, n1 = arr.shape[:2]
    big = np.tile(arr, (3, 3) if arr.ndim == 2 else (3, 3, 1))
    im = Image.fromarray(np.clip(big, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))
    return np.array(im, dtype=float)[n0:2 * n0, n1:2 * n1]


def metal(mask, top, bottom, light=0.9, emboss=2.2, shadow=0.55, glow=None, noise=0.0, seed=1):
    """Mask (L, final size) -> RGBA metal with bevel and drop shadow."""
    w, h = mask.size
    m = np.array(mask, dtype=float) / 255
    b = np.array(mask.filter(ImageFilter.GaussianBlur(emboss)), dtype=float) / 255
    gy, gx = np.gradient(b)
    shade = -(gx + gy) * 6.0  # light from the top left
    t = np.linspace(0, 1, h)[:, None]
    top, bottom = np.array(top, float), np.array(bottom, float)
    base = top[None, None, :] * (1 - t[..., None]) + bottom[None, None, :] * t[..., None]
    base = np.broadcast_to(base, (h, w, 3)).copy()
    if noise:
        rng = np.random.default_rng(seed)
        base *= (1 + (rng.random((h, w, 1)) - 0.5) * noise)
    rgb = base * (1 + np.clip(shade, -1, 1)[..., None] * light)
    # thin bright rim on the top-left edges
    edge = np.clip(m - np.roll(np.roll(m, 1, 0), 1, 1), 0, 1)
    rgb += edge[..., None] * 70
    rgb = np.clip(rgb, 0, 255)
    out = np.zeros((h, w, 4))
    # drop shadow / glow under it
    sh = np.array(mask.filter(ImageFilter.GaussianBlur(2.5)), dtype=float) / 255
    sh = np.roll(np.roll(sh, 2, 0), 2, 1) * shadow
    if glow is not None:
        gl = np.array(mask.filter(ImageFilter.GaussianBlur(5)), dtype=float) / 255
        gl = np.clip(gl * 1.6, 0, 1) * glow[3]
        out[..., :3] = np.array(glow[:3], float)
        out[..., 3] = gl
    else:
        out[..., 3] = sh
    a = m
    out[..., :3] = rgb * a[..., None] + out[..., :3] * (1 - a[..., None])
    out[..., 3] = a + out[..., 3] * (1 - a)
    return Image.fromarray(np.clip(np.dstack([out[..., :3], out[..., 3:] * 255]), 0, 255).astype(np.uint8), "RGBA")


def down(img, size):
    return img.resize((size, size) if isinstance(size, int) else size, Image.LANCZOS)


def bezier(p0, p1, p2, p3, n=60):
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0] + 3 * (1 - t) * t * t * p2[0] + t ** 3 * p3[0]
        y = (1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1] + 3 * (1 - t) * t * t * p2[1] + t ** 3 * p3[1]
        pts.append((x, y))
    return pts


def stroke(d, pts, w0, w1=None):
    """Polyline with width tapering from w0 to w1."""
    w1 = w0 if w1 is None else w1
    n = len(pts)
    for i in range(n - 1):
        w = w0 + (w1 - w0) * i / max(1, n - 2)
        d.line([pts[i], pts[i + 1]], fill=255, width=max(1, int(w)))
        r = w / 2
        d.ellipse([pts[i][0] - r, pts[i][1] - r, pts[i][0] + r, pts[i][1] + r], fill=255)


def leaf(d, cx, cy, ang, ln, wd):
    pts = []
    for i in range(24):
        t = i / 23 * math.pi
        x = math.cos(t) * ln / 2
        y = math.sin(t) * wd / 2 * (1 if i < 24 else -1)
        pts.append((x, y))
    for i in range(24):
        t = math.pi + i / 23 * math.pi
        pts.append((math.cos(t) * ln / 2, math.sin(t) * wd / 2))
    ca, sa = math.cos(ang), math.sin(ang)
    poly = [(cx + (x + ln / 2) * ca - y * sa, cy + (x + ln / 2) * sa + y * ca) for x, y in pts]
    d.polygon(poly, fill=255)


def star4(d, cx, cy, r, fill=255, thin=0.22):
    pts = []
    for i in range(8):
        a = i * math.pi / 4 - math.pi / 2
        rr = r if i % 2 == 0 else r * thin
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    d.polygon(pts, fill=fill)


def diamond(d, cx, cy, r, fill=255):
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=fill)


# --- palettes ---------------------------------------------------------------
GOLD = ((255, 228, 150), (150, 100, 38))
SILVER = ((240, 246, 255), (110, 128, 190))
BRONZE = ((214, 158, 92), (96, 58, 24))
OLDGOLD = ((255, 214, 120), (130, 84, 26))


# --- window corners (128 px) ------------------------------------------------
def corner_journal(top=False):
    S = 128 * SS
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    # double rule along both edges, arrowhead ends
    for off, w in ((16, 16), (44, 7)):
        d.line([(off, off), (S - 56, off)], fill=255, width=w)
        d.line([(off, off), (off, S - 56)], fill=255, width=w)
    for (x, y, dx, dy) in ((S - 56, 16, 1, 0), (16, S - 56, 0, 1)):
        tip = (x + dx * 48, y + dy * 48)
        side = 22
        d.polygon([tip, (x - dy * side, y - dx * side), (x + dy * side, y + dx * side)], fill=255)
        # fletching notch behind the head
        d.polygon([(x - dx * 30 - dy * 14, y - dy * 30 - dx * 14), (x - dx * 10, y - dy * 10),
                   (x - dx * 30 + dy * 14, y - dy * 30 + dx * 14)], fill=255)
    # knot at the corner: diamond ring with a dot
    diamond(d, 36, 36, 62)
    diamond(d, 36, 36, 38, fill=0)
    diamond(d, 36, 36, 20)
    if top:
        return metal(down(m, 128), *GOLD, shadow=0.75)
    # vine curling inward with leaves
    p = bezier((70, 70), (200, 100), (130, 250), (250, 270), 90)
    stroke(d, p, 16, 7)
    q = bezier((250, 270), (320, 285), (335, 215), (285, 205), 50)
    stroke(d, q, 7, 5)
    for t, side in ((0.22, 1), (0.42, -1), (0.62, 1), (0.82, -1)):
        i = int(t * (len(p) - 1))
        (x0, y0), (x1, y1) = p[i], p[min(i + 1, len(p) - 1)]
        ang = math.atan2(y1 - y0, x1 - x0) + side * 0.95
        leaf(d, x0, y0, ang, 84, 34)
    # second sprig along the top edge
    r = bezier((90, 44), (170, 90), (240, 50), (320, 76), 50)
    stroke(d, r, 8, 4)
    leaf(d, 190, 72, -0.7, 60, 22)
    leaf(d, 275, 66, 0.55, 54, 20)
    r2 = bezier((44, 90), (90, 170), (50, 240), (76, 320), 50)
    stroke(d, r2, 8, 4)
    leaf(d, 72, 190, 2.3, 60, 22)
    leaf(d, 66, 275, 1.0, 54, 20)
    m = down(m, 128)
    return metal(m, *GOLD, shadow=0.75)


def corner_moonglade(top=False):
    S = 128 * SS
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    # thin rules along the edges, tapering
    d.polygon([(14, 14), (S - 30, 18), (14, 22)], fill=255)
    d.polygon([(14, 14), (18, S - 30), (22, 14)], fill=255)
    # quarter arcs (the top corners keep clear of the header buttons)
    for rad, w in (() if top else ((300, 7), (338, 3))):
        d.arc([-rad, -rad, rad, rad], 0, 90, fill=255, width=w)
    # crescent moon at the corner
    moon = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(moon)
    md.ellipse([24, 24, 164, 164], fill=255)
    md.ellipse([62, 46, 190, 174], fill=0)
    m = ImageChops.lighter(m, moon)
    # stars on the arc
    for ang, r in (() if top else ((18, 34), (45, 46), (72, 34))):
        a = math.radians(ang)
        star4(d, math.cos(a) * 300, math.sin(a) * 300, r)
    if not top:
        star4(d, 150, 120, 22)
    for x, y, r in ((230, 60, 14), (60, 230, 14), (380, 40, 10), (40, 380, 10)):
        star4(d, x, y, r)
    m = down(m, 128)
    return metal(m, *SILVER, light=0.7, glow=(140, 170, 255, 0.55))


def corner_classic():
    S = 128 * SS
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    W = 64
    d.polygon([(0, 0), (S - 60, 0), (S - 60 - W, W), (W, W), (W, S - 60 - W), (0, S - 60)], fill=255)
    m = down(m, 128)
    plate = metal(m, *BRONZE, light=0.6, noise=0.25, shadow=0.75)
    # rivets
    r = Image.new("L", (S, S), 0)
    rd = ImageDraw.Draw(r)
    for x, y in ((32, 32), (190, 32), (330, 32), (32, 190), (32, 330)):
        rd.ellipse([x - 15, y - 15, x + 15, y + 15], fill=255)
    rv = metal(down(r, 128), (255, 220, 170), (90, 55, 25), light=1.4, emboss=1.2, shadow=0.0)
    return Image.alpha_composite(plate, rv)


def corner_blizzard():
    S = 128 * SS
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    W = 40
    d.polygon([(0, 0), (S - 20, 0), (S - 50, W), (W, W), (W, S - 50), (0, S - 20)], fill=255)
    d.line([(W + 18, W + 18), (S - 110, W + 18)], fill=255, width=8)
    d.line([(W + 18, W + 18), (W + 18, S - 110)], fill=255, width=8)
    d.ellipse([0, 0, 150, 150], fill=255)
    m = down(m, 128)
    img = metal(m, *OLDGOLD, light=0.8, shadow=0.75)
    # ruby in the socket
    g = Image.new("L", (S, S), 0)
    gd = ImageDraw.Draw(g)
    gd.ellipse([30, 30, 120, 120], fill=255)
    gem = metal(down(g, 128), (255, 120, 110), (110, 0, 10), light=1.2, emboss=3, shadow=0.0)
    gem_arr = np.array(gem, dtype=float)
    # specular dot
    yy, xx = np.mgrid[0:128, 0:128]
    spec = np.clip(1 - np.hypot(xx - 14, yy - 14) / 5, 0, 1)
    gem_arr[..., :3] += spec[..., None] * 200
    gem = Image.fromarray(np.clip(gem_arr, 0, 255).astype(np.uint8), "RGBA")
    return Image.alpha_composite(img, gem)


# --- small panel corners (32 px) ---------------------------------------------
def pcorner(theme):
    S = 32 * SS
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    if theme == "journal":
        d.line([(6, 6), (S - 18, 6)], fill=255, width=7)
        d.line([(6, 6), (6, S - 18)], fill=255, width=7)
        diamond(d, 12, 12, 14)
        leaf(d, 22, 22, 0.78, 46, 16)
        return metal(down(m, 32), *GOLD, emboss=0.8, shadow=0.6)
    if theme == "moonglade":
        d.polygon([(8, 8), (S - 30, 10), (8, 13)], fill=255)
        d.polygon([(8, 8), (10, S - 30), (13, 8)], fill=255)
        star4(d, 14, 14, 26, thin=0.18)
        return metal(down(m, 32), *SILVER, emboss=0.8, glow=(140, 170, 255, 0.6))
    if theme == "classic":
        d.polygon([(0, 0), (S - 30, 0), (S - 50, 20), (20, 20), (20, S - 50), (0, S - 30)], fill=255)
        img = metal(down(m, 32), *BRONZE, emboss=0.8, noise=0.2, shadow=0.7)
        r = Image.new("L", (S, S), 0)
        ImageDraw.Draw(r).ellipse([4, 4, 26, 26], fill=255)
        return Image.alpha_composite(img, metal(down(r, 32), (255, 220, 170), (90, 55, 25), light=1.4, emboss=0.7, shadow=0))
    d.polygon([(0, 0), (S - 20, 0), (S - 36, 16), (16, 16), (16, S - 36), (0, S - 20)], fill=255)
    d.ellipse([0, 0, 36, 36], fill=255)
    return metal(down(m, 32), *OLDGOLD, emboss=0.8, shadow=0.7)


# --- header trims (256 x 16, tile horizontally) -------------------------------
def trim(theme):
    W, H = 256 * SS, 16 * SS
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    if theme == "journal":
        d.line([(0, 18), (W, 18)], fill=255, width=7)
        d.line([(0, 42), (W, 42)], fill=255, width=4)
        for x in range(0, W + 1, 64 * SS // 2):
            diamond(d, x + 64, 30, 14)
        img = metal(down(m, (256, 16)), *GOLD, emboss=0.8, shadow=0.6)
    elif theme == "moonglade":
        d.line([(0, 32), (W, 32)], fill=255, width=3)
        for x in (64, 192, 320, 448, 576, 704, 832, 960):
            star4(d, x, 32, 22 if x % 256 == 64 else 12)
        img = metal(down(m, (256, 16)), *SILVER, emboss=0.6, glow=(140, 170, 255, 0.6))
    elif theme == "classic":
        d.rectangle([0, 14, W, 50], fill=255)
        img = metal(down(m, (256, 16)), *BRONZE, emboss=1, noise=0.25, shadow=0.6)
        r = Image.new("L", (W, H), 0)
        rd = ImageDraw.Draw(r)
        for x in range(0, W, 128 * SS // 2):
            rd.ellipse([x + 120, 18, x + 148, 46], fill=255)
        img = Image.alpha_composite(img, metal(down(r, (256, 16)), (255, 220, 170), (90, 55, 25), light=1.4, emboss=0.6, shadow=0))
    else:
        d.rectangle([0, 10, W, 54], fill=255)
        for x in range(0, W, 32):
            d.polygon([(x, 22), (x + 16, 32), (x, 42)], fill=0)
        img = metal(down(m, (256, 16)), *OLDGOLD, emboss=0.8, shadow=0.6)
    return img


# --- backgrounds (512, tile) -------------------------------------------------
def bg_journal():
    n = 512
    base = np.array([13, 24, 19], float)
    grain = tile_noise(n, 6, 11, 3)
    big = tile_noise(n, 140, 12, 3)
    rgb = base[None, None, :] * (0.82 + grain[..., None] * 0.3 + big[..., None] * 0.25)
    # map contour lines from a smooth field
    field = tile_noise(n, 180, 13, 2) * 9.0
    gy, gx = np.gradient(field)
    gm = np.hypot(gx, gy) + 1e-6
    dist = np.abs((field + 0.5) % 1.0 - 0.5) / gm  # distance to the nearest isoline, in px
    line = np.clip(1.2 - dist, 0, 1)
    rgb += line[..., None] * np.array([30, 34, 20], float)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def bg_moonglade():
    n = 512
    base = np.array([11, 12, 27], float)
    neb1 = tile_noise(n, 160, 21, 4)
    neb2 = tile_noise(n, 110, 22, 4)
    rgb = base[None, None, :] * (0.85 + tile_noise(n, 8, 23, 2)[..., None] * 0.15)
    rgb += (np.clip(neb1 - 0.45, 0, 1) ** 1.5)[..., None] * np.array([70, 40, 120], float)
    rgb += (np.clip(neb2 - 0.5, 0, 1) ** 1.5)[..., None] * np.array([30, 70, 120], float)
    rng = random.Random(24)
    stars = np.zeros((n, n))
    for _ in range(260):
        x, y = rng.randrange(n), rng.randrange(n)
        b = rng.random() ** 3
        stars[y, x] = max(stars[y, x], 0.35 + b * 0.65)
    glow = wrap_blur(stars * 255, 1.2) / 255
    rgb += (stars[..., None] * np.array([230, 235, 255]) + glow[..., None] * np.array([160, 180, 255]) * 2.2)
    for _ in range(9):  # a few bright sparkles
        x, y = rng.randrange(8, n - 8), rng.randrange(8, n - 8)
        for k in range(-6, 7):
            f = (1 - abs(k) / 7) ** 2
            rgb[y, x + k] += np.array([200, 210, 255]) * f
            rgb[y + k, x] += np.array([200, 210, 255]) * f
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def bg_classic():
    n = 512
    base = np.array([26, 19, 12], float)
    rng = np.random.default_rng(31)
    # stretched noise along x = wood grain; planks every 128 px
    g = rng.random((n // 2, 16))
    grain = np.array(Image.fromarray((g * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC), dtype=float)
    grain = wrap_blur(grain, 1.5) / 255
    fine = tile_noise(n, 3, 32, 2)
    rings = (np.sin(np.linspace(0, 40 * math.pi, n))[:, None] * 0.5 + 0.5) * 0
    rgb = base[None, None, :] * (0.75 + grain[..., None] * 0.45 + fine[..., None] * 0.15 + rings)
    for y in range(0, n, 128):
        rgb[y:y + 2] *= 0.45
        rgb[y + 2:y + 3] *= 1.35
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


# --- shared ------------------------------------------------------------------
def gradient():
    a = np.linspace(255, 0, 128)[:, None].repeat(16, 1)
    img = np.zeros((128, 16, 4))
    img[..., :3] = 255
    img[..., 3] = a
    return Image.fromarray(img.astype(np.uint8), "RGBA")


def vignette():
    n = 256
    yy, xx = np.mgrid[0:n, 0:n]
    r = np.hypot((xx - n / 2) / (n / 2), (yy - n / 2) / (n / 2))
    a = np.clip((r - 0.55) / 0.9, 0, 1) ** 1.6 * 255
    img = np.zeros((n, n, 4))
    img[..., 3] = a
    return Image.fromarray(img.astype(np.uint8), "RGBA")


def tabglow():
    w, h = 128, 32
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.hypot((xx - w / 2) / (w / 2), (yy - h) / (h * 0.9))
    a = np.clip(1 - r, 0, 1) ** 1.8 * 255
    img = np.zeros((h, w, 4))
    img[..., :3] = 255
    img[..., 3] = a
    return Image.fromarray(img.astype(np.uint8), "RGBA")


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    save(corner_journal(), out, "JournalCorner")
    save(corner_journal(top=True), out, "JournalCornerTop")
    save(corner_moonglade(), out, "MoongladeCorner")
    save(corner_moonglade(top=True), out, "MoongladeCornerTop")
    save(corner_classic(), out, "ClassicCorner")
    save(corner_blizzard(), out, "BlizzardCorner")
    for t, n in (("journal", "Journal"), ("moonglade", "Moonglade"), ("classic", "Classic"), ("blizzard", "Blizzard")):
        save(pcorner(t), out, n + "PanelCorner")
        save(trim(t), out, n + "Trim")
    save(bg_journal(), out, "JournalBg")
    save(bg_moonglade(), out, "MoongladeBg")
    save(bg_classic(), out, "ClassicBg")
    save(gradient(), out, "Gradient")
    save(vignette(), out, "Vignette")
    save(tabglow(), out, "TabGlow")
    print("ok", len(os.listdir(out)))


if __name__ == "__main__":
    main()
