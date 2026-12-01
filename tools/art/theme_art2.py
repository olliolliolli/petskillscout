# Theme art, second generation: whole-window backgrounds (one picture for the
# window, no tiling), panel edges, sprites for the animated details.
# Usage: python -I tools/art/theme_art2.py PetSkillScout/Textures/Theme
#   journal   - tooled green leather of a field journal: lantern light in the
#               middle, a blind-embossed border with corner fleurons, a compass
#               rose and a trail of paw prints pressed into the leather; a red
#               silk bookmark ribbon; stitched panel edges.
#   moonglade - night over Moonglade: sky gradient, aurora, stars, the moon
#               with its halo, a forest on the horizon; twinkling stars and a
#               shooting star (sprites, animated in the game); glass panels.
#   classic   - dark oak planks with grain, knots and iron nails, a warm
#               light; bronze double-line panel edges.
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1024, 672


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


def blur(a, r):
    if a.ndim == 2:
        im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
        return np.array(im.filter(ImageFilter.GaussianBlur(r)), dtype=float) / 255
    return np.dstack([blur(a[..., i], r) for i in range(a.shape[2])])


def fblur(a, r):
    """Float-precision blur (no 8-bit banding)."""
    from scipy.ndimage import gaussian_filter
    return gaussian_filter(a.astype(float), r, mode="reflect")


def noise(h, w, r, seed):
    rng = np.random.default_rng(seed)
    n = fblur(rng.random((h, w)), r)
    n = (n - n.mean()) / (n.std() + 1e-9)
    return n


def mask_draw(scale=2):
    m = Image.new("L", (W * scale, H * scale), 0)
    return m, ImageDraw.Draw(m)


def mask_arr(m):
    return np.array(m.resize((W, H), Image.LANCZOS), dtype=float) / 255


def emboss(rgb, mask, depth=1.0, light=26.0, soft=1.2):
    """Press a mask into the surface: lit on the lower-right inner edge,
    shadow on the upper-left (a debossed line), like tooled leather."""
    b = fblur(mask, soft)
    gy, gx = np.gradient(b)
    shade = (gx + gy) * light * depth * 8
    out = rgb + shade[..., None]
    # pressed areas are a touch darker
    out *= (1 - mask[..., None] * 0.10 * depth)
    return out


def radial(cx, cy, rx, ry):
    yy, xx = np.mgrid[0:H, 0:W]
    return np.hypot((xx - cx) / rx, (yy - cy) / ry)


def diamond(d, cx, cy, r, fill=255):
    d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=fill)


def paw(d, cx, cy, s, ang):
    """A paw print: pad and four toes, rotated."""
    ca, sa = math.cos(ang), math.sin(ang)
    def p(x, y):
        return cx + (x * ca - y * sa) * s, cy + (x * sa + y * ca) * s
    def ell(x, y, rx, ry):
        pts = [p(x + math.cos(t) * rx, y + math.sin(t) * ry) for t in np.linspace(0, 2 * math.pi, 28)]
        d.polygon(pts, fill=255)
    ell(0, 0.35, 0.62, 0.5)
    for x, y in ((-0.72, -0.35), (-0.26, -0.78), (0.26, -0.78), (0.72, -0.35)):
        ell(x, y, 0.22, 0.3)


# --- Hunter's Journal ---------------------------------------------------------
def bg_journal():
    rgb = np.zeros((H, W, 3)) + np.array([14, 28, 21], float)
    grain = noise(H, W, 0.7, 1) * 0.045 + noise(H, W, 2.5, 2) * 0.05 + noise(H, W, 14, 3) * 0.07
    rgb *= (1 + grain)[..., None]
    # lantern light in the middle, darker toward the edges
    r = radial(W * 0.5, H * 0.42, W * 0.62, H * 0.75)
    glow = np.clip(1 - r, 0, 1) ** 1.6
    rgb += glow[..., None] * np.array([16, 22, 10], float)
    rgb *= (1 - np.clip(r - 0.75, 0, 1) * 0.55)[..., None]
    # blind-embossed border with fleurons
    S = 2
    m, d = mask_draw(S)
    for inset, w in ((20, 3), (28, 1)):
        x0, y0, x1, y1 = inset * S, inset * S, (W - inset) * S, (H - inset) * S
        d.rectangle([x0, y0, x1, y1], outline=255, width=w * S)
    for cx, cy in ((24, 24), (W - 24, 24), (24, H - 24), (W - 24, H - 24)):
        diamond(d, cx * S, cy * S, 14 * S)
        diamond(d, cx * S, cy * S, 8 * S, fill=0)
        diamond(d, cx * S, cy * S, 4 * S)
    for cx in (W // 2,):
        for cy in (24, H - 24):
            diamond(d, cx * S, cy * S, 10 * S)
            diamond(d, cx * S, cy * S, 5 * S, fill=0)
            d.line([((cx - 60) * S, cy * S), ((cx - 14) * S, cy * S)], fill=255, width=2 * S)
            d.line([((cx + 14) * S, cy * S), ((cx + 60) * S, cy * S)], fill=255, width=2 * S)
    # compass rose, bottom right
    cx, cy, R = (W - 150) * S, (H - 140) * S, 92 * S
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=255, width=3 * S)
    d.ellipse([cx - R + 12 * S, cy - R + 12 * S, cx + R - 12 * S, cy + R - 12 * S], outline=255, width=1 * S)
    for k in range(8):
        a = k * math.pi / 4 - math.pi / 2
        ln = R * (1.18 if k % 2 == 0 else 0.7)
        wd = R * (0.16 if k % 2 == 0 else 0.11)
        tip = (cx + math.cos(a) * ln, cy + math.sin(a) * ln)
        l = (cx + math.cos(a + math.pi / 2) * wd, cy + math.sin(a + math.pi / 2) * wd)
        rr = (cx + math.cos(a - math.pi / 2) * wd, cy + math.sin(a - math.pi / 2) * wd)
        d.polygon([tip, l, (cx, cy), rr], fill=255)
    for k in range(32):
        a = k * math.pi / 16
        r0, r1 = R - 6 * S, R - (16 if k % 4 == 0 else 10) * S
        d.line([(cx + math.cos(a) * r0, cy + math.sin(a) * r0), (cx + math.cos(a) * r1, cy + math.sin(a) * r1)], fill=255, width=S)
    # a trail of paw prints across the lower left, toes pointing the way
    rng = random.Random(7)
    def path(t):
        return 60 + t * 540, H - 60 - math.sin(t * math.pi * 1.1) * 110 - t * 70
    for i in range(10):
        t = i / 9
        x, y = path(t)
        x2, y2 = path(t + 0.01)
        ang = math.atan2(y2 - y, x2 - x)
        side = 1 if i % 2 else -1
        ox, oy = -math.sin(ang) * 11 * side, math.cos(ang) * 11 * side
        paw(d, (x + ox) * S, (y + oy) * S, 12 * S, ang + math.pi / 2 + rng.uniform(-0.12, 0.12))
    mk = mask_arr(m)
    rgb = emboss(rgb, mk, depth=1.0, light=30)
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def ribbon():
    w, h, S = 32, 128, 4
    m = Image.new("L", (w * S, h * S), 0)
    d = ImageDraw.Draw(m)
    d.polygon([(4 * S, 0), (28 * S, 0), (28 * S, h * S), (16 * S, (h - 16) * S), (4 * S, h * S)], fill=255)
    a = np.array(m.resize((w, h), Image.LANCZOS), dtype=float) / 255
    xx = np.linspace(0, 1, w)[None, :]
    # silk: soft fold across the width, a faint sheen line
    fold = 0.75 + 0.35 * np.sin(xx * math.pi) - 0.15 * np.abs(np.sin(xx * math.pi * 3))
    rgb = np.zeros((h, w, 3)) + np.array([150, 18, 24], float)
    rgb *= fold[..., None]
    yy = np.linspace(0, 1, h)[:, None]
    rgb *= (1 - yy * 0.25)[..., None]
    rgb += (np.exp(-((xx - 0.35) ** 2) / 0.003) * 60)[..., None]
    # gold thread along the edges
    edge = np.zeros((h, w))
    edge[:, 5:7] = 1
    edge[:, 25:27] = 1
    rgb = rgb * (1 - edge[..., None]) + edge[..., None] * np.array([214, 170, 80])
    out = np.dstack([np.clip(rgb, 0, 255), a * 255])
    return Image.fromarray(out.astype(np.uint8), "RGBA")


# --- Moonglade -------------------------------------------------------------------
def bg_moonglade():
    yy = np.linspace(0, 1, H)[:, None, None]
    top, mid, bot = np.array([5, 6, 20.]), np.array([14, 12, 42.]), np.array([22, 30, 60.])
    rgb = np.where(yy < 0.55, top + (mid - top) * (yy / 0.55), mid + (bot - mid) * ((yy - 0.55) / 0.45))
    rgb = np.broadcast_to(rgb, (H, W, 3)).copy()
    # aurora: soft curtains with vertical rays, fading upward
    xs = np.arange(W)[None, :]
    ys = np.arange(H)[:, None]
    for amp, base, ph, col, wid, alpha, seed in ((50, 250, 0.0, (40, 190, 170), 46, 0.42, 1),
                                                  (38, 300, 1.9, (130, 80, 210), 60, 0.32, 2)):
        cy = base + amp * np.sin(xs / W * 2.2 * math.pi + ph) + 16 * np.sin(xs / W * 6.3 * math.pi + ph * 2)
        d = (ys - cy) / wid
        # sharp lower edge, long soft fade upward
        band = np.where(d > 0, np.exp(-(d * 2.2) ** 2), np.exp(-(d / 1.8) ** 2))
        rays = noise(1, W, 2.2, seed)[0]
        rays = np.clip(0.55 + 0.45 * rays / np.abs(rays).max() * 1.6, 0.1, 1.3)
        slow = np.clip(0.6 + 0.4 * noise(1, W, 40, seed + 5)[0], 0.15, 1.2)
        rgb += (band * rays[None, :] * slow[None, :] * alpha)[..., None] * np.array(col, float)
    # nebula dust
    rgb += (np.clip(noise(H, W, 40, 9) - 0.6, 0, 3) * 0.12)[..., None] * np.array([90, 60, 140])
    # stars
    rng = random.Random(3)
    stars = np.zeros((H, W))
    for _ in range(700):
        x, y = rng.randrange(W), rng.randrange(int(H * 0.88))
        stars[y, x] = max(stars[y, x], 0.25 + rng.random() ** 4 * 0.75)
    rgb += stars[..., None] * np.array([235, 238, 255.])
    rgb += fblur(stars, 1.3)[..., None] * np.array([120, 140, 255.]) * 3
    for _ in range(14):  # bright stars with spikes
        x, y = rng.randrange(20, W - 20), rng.randrange(20, int(H * 0.7))
        for k in range(-9, 10):
            f = (1 - abs(k) / 10) ** 2.2
            rgb[y, x + k] += np.array([170, 185, 255.]) * f
            rgb[y + k, x] += np.array([170, 185, 255.]) * f
        rgb[y - 1:y + 2, x - 1:x + 2] += 120
    # the moon with its halo, top right
    mcx, mcy, mr = W - 120, 70, 40
    r = radial(mcx, mcy, 1, 1)
    halo = np.exp(-((r / 170) ** 2)) * 0.8 + np.exp(-((r / 60) ** 2)) * 0.6
    rgb += halo[..., None] * np.array([60, 70, 120.])
    disc = np.clip(mr + 0.5 - r, 0, 1)
    craters = 1 - np.clip(noise(H, W, 4, 77) * 0.07, -0.08, 0.12)
    shade = np.clip(1 - ((np.mgrid[0:H, 0:W][1] - mcx + 18) / mr) * 0.25, 0.7, 1.1)
    moon = np.array([226, 232, 250.]) * (craters * shade)[..., None]
    rgb = rgb * (1 - disc[..., None]) + moon * disc[..., None]
    # forest on the horizon: two layers of dense, uneven tree crowns
    def treeline(seed, base, hmin, hmax, rmin, rmax):
        S = 2
        m, d = mask_draw(S)
        pts = [(0, H * S)]
        for x in range(0, W + 8, 8):
            y = base - 10 * math.sin(x / 170 + seed) - 6 * math.sin(x / 53 + seed * 2)
            pts.append((x * S, y * S))
        pts.append((W * S, H * S))
        d.polygon(pts, fill=255)
        rr = random.Random(seed)
        x = -10
        while x < W + 10:
            gb = base - 10 * math.sin(x / 170 + seed)
            hgt = rr.uniform(hmin, hmax) * (1.6 if rr.random() < 0.08 else 1)
            top = gb - hgt
            d.rectangle([(x - 1.5) * S, top * S, (x + 1.5) * S, gb * S], fill=255)
            for k in range(7):
                r = rr.uniform(rmin, rmax) * (1 - k * 0.07)
                cx = x + rr.uniform(-r * 0.8, r * 0.8)
                cy = top + k * r * 0.55 + rr.uniform(-3, 3)
                d.ellipse([(cx - r) * S, (cy - r * 0.8) * S, (cx + r) * S, (cy + r * 0.8) * S], fill=255)
            x += rr.uniform(9, 22)
        return mask_arr(m)
    far = treeline(4, H - 70, 18, 46, 6, 11)
    rgb = rgb * (1 - far[..., None] * 0.85) + np.array([16, 20, 44.]) * far[..., None] * 0.85
    sil = treeline(9, H - 40, 26, 70, 8, 15)
    rim = np.clip(sil - np.roll(sil, 2, 0), 0, 1)
    rgb = rgb * (1 - sil[..., None]) + np.array([5, 6, 16.]) * sil[..., None]
    rgb += rim[..., None] * np.array([40, 60, 110.])
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def sparkle():
    n = 32
    yy, xx = np.mgrid[0:n, 0:n] - n / 2 + 0.5
    r = np.hypot(xx, yy)
    core = np.exp(-(r / 2.2) ** 2)
    spikes = np.exp(-(np.abs(xx) / 0.9) ** 2) * np.exp(-(np.abs(yy) / 11) ** 2) + np.exp(-(np.abs(yy) / 0.9) ** 2) * np.exp(-(np.abs(xx) / 11) ** 2)
    glow = np.exp(-(r / 7) ** 2) * 0.5
    a = np.clip(core + spikes * 0.9 + glow, 0, 1)
    out = np.dstack([np.full((n, n), 225), np.full((n, n), 232), np.full((n, n), 255), a * 255])
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def comet():
    w, h = 256, 16
    xx = np.linspace(0, 1, w)[None, :]
    yy = (np.arange(h)[:, None] - h / 2 + 0.5)
    tail = xx ** 2.2
    width = 0.6 + xx * 2.6
    a = np.clip(tail * np.exp(-(yy / width) ** 2), 0, 1)
    head = np.exp(-(((xx - 0.97) * w) ** 2 + yy ** 2) / 6)
    a = np.clip(a + head, 0, 1)
    out = np.dstack([np.full((h, w), 220), np.full((h, w), 230), np.full((h, w), 255), a * 255])
    return Image.fromarray(out.astype(np.uint8), "RGBA")


# --- WoW (warm wood) ----------------------------------------------------------------
def anoise(h, w, sy, sx, seed):
    from scipy.ndimage import gaussian_filter
    rng = np.random.default_rng(seed)
    n = gaussian_filter(rng.random((h, w)), (sy, sx), mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-9)


def bg_classic():
    rgb = np.zeros((H, W, 3)) + np.array([44, 29, 16], float)
    rng = np.random.default_rng(5)
    plank_h = 96
    ys = np.arange(H)[:, None].astype(float)
    xs = np.arange(W)[None, :].astype(float)
    tone = np.zeros((H, W))
    # long grain: noise stretched along the plank, plus fine fibres
    grain = anoise(H, W, 1.2, 70, 1) * 0.55 + anoise(H, W, 0.5, 25, 2) * 0.35 + anoise(H, W, 6, 160, 3) * 0.5
    for i, y0 in enumerate(range(0, H, plank_h)):
        sel = (ys >= y0) & (ys < y0 + plank_h)
        # each plank its own shade; a knot with grain bending around it
        shade = rng.uniform(-0.08, 0.08)
        kx, ky = rng.uniform(120, W - 120), y0 + plank_h * rng.uniform(0.35, 0.65)
        kr = np.hypot((xs - kx) / 3.0, ys - ky)
        ring = np.sin(kr / 2.2) * np.exp(-(kr / 16) ** 2) * 0.8 - np.exp(-(kr / 5) ** 2) * 0.9
        tone = np.where(sel, grain + ring + shade * 6, tone)
        # butt joint somewhere along the plank
        jx = int(rng.uniform(200, W - 200))
        rgb[y0:y0 + plank_h, jx:jx + 2] *= 0.45
    rgb *= (1 + tone * 0.11)[..., None]
    for y0 in range(0, H, plank_h):
        rgb[y0:y0 + 2] *= 0.3
        rgb[y0 + 2:y0 + 3] *= 1.25
    yy, xx = np.mgrid[0:H, 0:W]
    for y0 in range(0, H, plank_h):
        for x in (22, W - 22):
            cy = y0 + plank_h / 2
            nr = np.hypot(xx - x, yy - cy)
            nail = np.clip(4.5 - nr, 0, 1)
            light = np.clip(1 - np.hypot(xx - x + 1.5, yy - cy + 1.5) / 3, 0, 1)
            rgb = rgb * (1 - nail[..., None]) + (np.array([62, 58, 54.]) + light[..., None] * 90) * nail[..., None]
    r = radial(W * 0.5, H * 0.4, W * 0.65, H * 0.8)
    rgb += (np.clip(1 - r, 0, 1) ** 1.5)[..., None] * np.array([28, 17, 6.])
    rgb *= (1 - np.clip(r - 0.8, 0, 1) * 0.6)[..., None]
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


# --- panel edges: one strip per side, 8 px deep, drawn at their real size ---------
def edge_top(theme):
    S = 4
    w, h = 64, 8
    m = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(m)
    if theme == "journal":
        # dark leather lip and a cream stitch 4 px in
        d.rectangle([0, 0, w * S, 1 * S], fill=(6, 12, 9, 235))
        d.rectangle([0, 1 * S, w * S, 2 * S], fill=(80, 110, 84, 90))
        for x in range(0, w * S, 8 * S):
            d.rounded_rectangle([x + 1.5 * S, 3.6 * S, x + 6.2 * S, 4.9 * S], radius=S * 0.6, fill=(222, 204, 158, 215))
            d.rectangle([x + 1.5 * S, 4.9 * S, x + 6.2 * S, 5.4 * S], fill=(0, 0, 0, 90))
    elif theme == "moonglade":
        d.rectangle([0, 0, w * S, 1 * S], fill=(200, 214, 255, 210))
        d.rectangle([0, 1 * S, w * S, 2 * S], fill=(140, 165, 255, 80))
        d.rectangle([0, 2 * S, w * S, 4 * S], fill=(120, 150, 255, 34))
        d.rectangle([0, 4 * S, w * S, 7 * S], fill=(120, 150, 255, 12))
    elif theme == "classic":
        d.rectangle([0, 0, w * S, 1 * S], fill=(205, 150, 78, 235))
        d.rectangle([0, 1 * S, w * S, 2 * S], fill=(54, 32, 12, 235))
        d.rectangle([0, 3 * S, w * S, 3.8 * S], fill=(160, 112, 56, 170))
    else:
        d.rectangle([0, 0, w * S, 1 * S], fill=(210, 178, 112, 180))
        d.rectangle([0, 1 * S, w * S, 2 * S], fill=(0, 0, 0, 120))
    return m.resize((w, h), Image.LANCZOS)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    save(bg_journal(), out, "JournalArt")
    save(ribbon(), out, "Ribbon")
    save(bg_moonglade(), out, "MoongladeArt")
    save(sparkle(), out, "Sparkle")
    save(comet(), out, "Comet")
    save(bg_classic(), out, "ClassicArt")
    for t, n in (("journal", "Journal"), ("moonglade", "Moonglade"), ("classic", "Classic"), ("blizzard", "Blizzard")):
        top = edge_top(t)
        save(top, out, n + "EdgeT")
        save(top.transpose(Image.FLIP_TOP_BOTTOM), out, n + "EdgeB")
        left = top.transpose(Image.TRANSPOSE)
        save(left, out, n + "EdgeL")
        save(left.transpose(Image.FLIP_LEFT_RIGHT), out, n + "EdgeR")
    print("ok")


if __name__ == "__main__":
    main()
