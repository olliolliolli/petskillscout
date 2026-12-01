# Moonglade theme in the night elf style (fourth generation).
# Usage: python -I tools/art/theme_elf.py PetSkillScout/Textures/Theme
#   MoongladeArt   night over an elven grove: violet sky, aurora and stars,
#                  the moon, a lake, giant elven trees with violet crowns, a
#                  moonwell in its stone ring at the bottom
#   MoongladeCorner(Top), MoongladeTrim, MoongladePanelCorner, MoongladeEdge*:
#                  silver elven filigree: crescents, glaive-like leaf blades,
#                  violet gems
#   ElfLantern     a slender elven lamp on a silver chain (swings in the game)
#   SoftGlow, Petal, MoonBeam: white sprites tinted in the game
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from theme_fx import W, H, S, canvas, done, paint, noise, radial, leaf
from theme_scenes import soft_rim, tree

SILVER = ((240, 236, 255), (120, 110, 170))


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


def metal(mask, top, bottom, light=0.8, emboss=1.4, glow=None):
    h, w = mask.shape
    b = gaussian_filter(mask, emboss)
    gy, gx = np.gradient(b)
    shade = np.clip(-(gx + gy) * 6, -1, 1)
    t = np.linspace(0, 1, h)[:, None, None]
    base = np.array(top, float) * (1 - t) + np.array(bottom, float) * t
    rgb = np.broadcast_to(base, (h, w, 3)) * (1 + shade[..., None] * light)
    a = mask.copy()
    out = np.zeros((h, w, 4))
    if glow:
        g = np.clip(gaussian_filter(mask, 4) * 1.8, 0, 1) * glow[3]
        out[..., :3] = glow[:3]
        out[..., 3] = g
    out[..., :3] = rgb * a[..., None] + out[..., :3] * (1 - a[..., None])
    out[..., 3] = a + out[..., 3] * (1 - a)
    return out


def to_img(out):
    return Image.fromarray(np.clip(np.dstack([out[..., :3], out[..., 3:] * 255]), 0, 255).astype(np.uint8), "RGBA")


def gem(out, cx, cy, r, col=(170, 90, 255)):
    h, w = out.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot(xx - cx, yy - cy)
    m = np.clip(r + 0.5 - d, 0, 1)
    shade = np.clip(1.2 - np.hypot(xx - cx + r * 0.35, yy - cy + r * 0.35) / r, 0, 1)
    c = np.array(col, float) * (0.45 + shade[..., None] * 0.9)
    spec = np.clip(1 - np.hypot(xx - cx + r * 0.4, yy - cy + r * 0.4) / (r * 0.3), 0, 1)
    c += spec[..., None] * 200
    out[..., :3] = out[..., :3] * (1 - m[..., None]) + c * m[..., None]
    out[..., 3] = np.maximum(out[..., 3], m)


def blade(d, cx, cy, ang, ln, wd):
    """A curved leaf blade, like a glaive's edge."""
    pts = []
    for k in range(40):
        t = k / 39
        pts.append((t * ln, -math.sin(t * math.pi) ** 0.7 * wd - math.sin(t * math.pi) * wd * 0.6))
    for k in range(39, -1, -1):
        t = k / 39
        pts.append((t * ln, math.sin(t * math.pi) ** 1.4 * wd * 0.25 - math.sin(t * math.pi) * wd * 0.6))
    ca, sa = math.cos(ang), math.sin(ang)
    d.polygon([(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts], fill=255)


def corner(top=False):
    N = 128 * 4
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    # thin rules along both edges
    d.polygon([(16, 16), (N - 40, 22), (16, 28)], fill=255)
    d.polygon([(16, 16), (22, N - 40), (28, 16)], fill=255)
    # crescent at the corner
    moon = Image.new("L", (N, N), 0)
    md = ImageDraw.Draw(moon)
    md.ellipse([20, 20, 190, 190], fill=255)
    md.ellipse([66, 40, 214, 188], fill=0)
    m = Image.fromarray(np.maximum(np.array(m), np.array(moon)))
    d = ImageDraw.Draw(m)
    # glaive-like blades sweeping out along the edges
    blade(d, 120, 40, 0.08, 230, 26)
    blade(d, 40, 120, math.pi / 2 - 0.08, 230, 26)
    if not top:
        blade(d, 150, 150, 0.78, 150, 20)
    a = np.array(m.resize((128, 128), Image.LANCZOS), dtype=float) / 255
    out = metal(a, *SILVER, glow=(170, 140, 255, 0.55))
    gem(out, 30, 30, 7)
    return to_img(out)


def trim():
    w, h = 256, 16
    s4 = 4
    m = Image.new("L", (w * s4, h * s4), 0)
    d = ImageDraw.Draw(m)
    d.rectangle([0, 30, w * s4, 34], fill=255)
    for x in (128 * s4 // 2, 384 * s4 // 2):
        moon = Image.new("L", (w * s4, h * s4), 0)
        md = ImageDraw.Draw(moon)
        md.ellipse([x - 24, 8, x + 24, 56], fill=255)
        md.ellipse([x - 12, 4, x + 34, 50], fill=0)
        m = Image.fromarray(np.maximum(np.array(m), np.array(moon)))
        d = ImageDraw.Draw(m)
        blade(d, x + 30, 32, 0.0, 120, 9)
        blade(d, x - 30, 32, math.pi, 120, 9)
    a = np.array(m.resize((w, h), Image.LANCZOS), dtype=float) / 255
    return to_img(metal(a, *SILVER, emboss=0.8, glow=(170, 140, 255, 0.5)))


def panel_corner():
    N = 32 * 4
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    d.polygon([(6, 6), (N - 20, 9), (6, 13)], fill=255)
    d.polygon([(6, 6), (9, N - 20), (13, 6)], fill=255)
    blade(d, 18, 18, 0.78, 70, 10)
    a = np.array(m.resize((32, 32), Image.LANCZOS), dtype=float) / 255
    out = metal(a, *SILVER, emboss=0.7, glow=(170, 140, 255, 0.6))
    gem(out, 6, 6, 3)
    return to_img(out)


def edge_top():
    s4 = 4
    w, h = 64, 8
    m = Image.new("RGBA", (w * s4, h * s4), (0, 0, 0, 0))
    d = ImageDraw.Draw(m)
    d.rectangle([0, 0, w * s4, 1 * s4], fill=(220, 210, 255, 200))
    d.rectangle([0, 1 * s4, w * s4, 2 * s4], fill=(170, 130, 255, 80))
    d.rectangle([0, 2 * s4, w * s4, 5 * s4], fill=(150, 110, 255, 22))
    return m.resize((w, h), Image.LANCZOS)


# ---------- the scene ---------------------------------------------------------------------
HORIZON = 0.64


def elf_crown(d, x, y, r, rng):
    """A drooping violet crown: clusters that hang down at the rim."""
    for _ in range(60):
        a = rng.uniform(0, 2 * math.pi)
        rr = r * rng.uniform(0.1, 0.95)
        cx, cy = x + math.cos(a) * rr * 1.25, y + math.sin(a) * rr * 0.45
        lr = rng.uniform(r * 0.12, r * 0.24)
        d.ellipse([(cx - lr) * S, (cy - lr * 0.8) * S, (cx + lr) * S, (cy + lr * 0.8) * S], fill=255)
        if rng.random() < 0.35 and abs(math.sin(a)) > 0.3:
            # hanging fronds
            ln = rng.uniform(r * 0.3, r * 0.7)
            d.line([(cx * S, cy * S), ((cx + rng.uniform(-6, 6)) * S, (cy + ln) * S)], fill=255, width=int(3 * S))


def elf_tree(d, x, base, h, r, rng, lean):
    top = base - h
    pts_l, pts_r = [], []
    for k in range(30):
        t = k / 29
        wdt = (1 - t) * r * 0.32 + r * 0.08 + (r * 0.35 if t < 0.08 else 0) * (1 - t / 0.08)
        cx = x + lean * t ** 1.5 + math.sin(t * 3) * r * 0.08
        y = base - h * t
        pts_l.append(((cx - wdt) * S, y * S))
        pts_r.append(((cx + wdt) * S, y * S))
    d.polygon(pts_l + pts_r[::-1], fill=255)
    ex = x + lean
    for k in range(4):
        cy = top + k * r * 0.45
        sx = ex + rng.uniform(-r * 0.5, r * 0.5)
        elf_crown(d, sx, cy, r * (1.0 - k * 0.12), rng)
        for sgn in (-1, 1):
            d.line([(ex * S, (cy + r * 0.3) * S), ((ex + sgn * r * 0.8) * S, cy * S)], fill=255, width=int(4 * S))


def sky(rng):
    Y, X = np.mgrid[0:H, 0:W]
    yy = (Y / H)[..., None]
    top, mid = np.array([6, 4, 22.]), np.array([40, 24, 76.])
    rgb = top + (mid - top) * np.clip(yy / HORIZON, 0, 1) ** 1.2
    rgb = np.broadcast_to(rgb, (H, W, 3)).copy()
    for amp, base, ph, col, wid, alpha, seed in ((34, 150, 0.4, (60, 200, 200), 36, 0.26, 1), (26, 200, 2.1, (170, 90, 230), 46, 0.26, 2)):
        cy = base + amp * np.sin(X / W * 2.2 * math.pi + ph)
        dd = (Y - cy) / wid
        band = np.where(dd > 0, np.exp(-(dd * 2.2) ** 2), np.exp(-(dd / 1.8) ** 2))
        r = noise(1, W, 2.2, seed)[0]
        r = np.clip(0.55 + 0.45 * r / np.abs(r).max() * 1.6, 0.1, 1.3)
        rgb += (band * r[None, :] * alpha)[..., None] * np.array(col, float)
    stars = np.zeros((H, W))
    for _ in range(900):
        x, y = rng.randrange(W), rng.randrange(int(H * HORIZON))
        stars[y, x] = max(stars[y, x], 0.2 + rng.random() ** 4 * 0.8)
    rgb += stars[..., None] * np.array([240, 236, 255.])
    rgb += gaussian_filter(stars, 1.2)[..., None] * np.array([150, 130, 255.]) * 2.5
    return rgb


MOON = (0.72, 0.13)
WELL = (0.5, 0.95)


def moonglade_art():
    rng = random.Random(8)
    rgb = sky(rng)
    Y, X = np.mgrid[0:H, 0:W]
    mcx, mcy, mr = W * MOON[0], H * MOON[1], 36
    r = np.hypot(X - mcx, Y - mcy)
    rgb += (np.exp(-(r / 200) ** 2) * 0.7 + np.exp(-(r / 64) ** 2) * 0.6)[..., None] * np.array([80, 70, 150.])
    disc = np.clip(mr + 0.5 - r, 0, 1)
    craters = 1 - np.clip(noise(H, W, 4, 77) * 0.07, -0.08, 0.12)
    rgb = rgb * (1 - disc[..., None]) + (np.array([236, 232, 255.]) * craters[..., None]) * disc[..., None]
    hy = int(H * HORIZON)
    # far hills with a distant giant tree (Teldrassil) on the horizon
    m, d = canvas()
    pts = [(0, H * S)]
    for x in range(0, W + 6, 6):
        y = hy - 26 - 22 * math.sin(x / 170 + 2) - 10 * math.sin(x / 57)
        pts.append((x * S, y * S))
    pts.append((W * S, H * S))
    d.polygon(pts, fill=255)
    tx, tb = W * 0.3, hy - 20
    d.polygon([((tx - 14) * S, tb * S), ((tx + 14) * S, tb * S), ((tx + 5) * S, (tb - 150) * S), ((tx - 5) * S, (tb - 150) * S)], fill=255)
    elf_crown(d, tx, tb - 160, 70, rng)
    far = done(m, 1.0)
    rgb = paint(rgb, far, (24, 16, 50), 0.9)
    rgb += soft_rim(far, mcx, mcy, 0.4)[..., None] * np.array([90, 70, 170.])
    # the lake
    lh = H - hy
    refl = rgb[hy - lh:hy][::-1].copy() * 0.42 + np.array([4, 3, 14.])
    ly = np.arange(lh)[:, None]
    bands = 0.78 + 0.22 * np.sin(ly * 0.5 + noise(lh, W, 8, 21) * 1.5)
    path = np.exp(-((X[:lh] - mcx) / (10 + ly * 0.42)) ** 2) * np.exp(-ly / 230)
    refl += (path * bands)[..., None] * np.array([170, 160, 240.]) * 0.85
    rgb[hy:] = refl
    rgb[hy:hy + 1] += np.array([40, 30, 90.])
    # the moonwell: a stone ring with glowing water at the bottom middle
    wx, wy = W * WELL[0], H * WELL[1]
    ring = np.clip(1 - np.abs(np.hypot((X - wx) / 150, (Y - wy) / 34) - 1) * 9, 0, 1)
    water = np.clip(1.05 - np.hypot((X - wx) / 136, (Y - wy) / 28), 0, 1) ** 0.5
    rgb = paint(rgb, water, (90, 220, 230), 0.85)
    rgb = paint(rgb, ring, (110, 100, 140), 0.95)
    rgb += np.exp(-radial(wx, wy - 30, 260, 120) ** 2)[..., None] * np.array([40, 110, 130.])
    # giant elven trees at both sides
    m, d = canvas()
    for x, h, rr, lean in ((50, 640, 140, 40), (W - 50, 640, 140, -40), (180, 420, 90, 20), (W - 185, 410, 88, -20)):
        elf_tree(d, x, H + 20, h, rr, rng, lean)
    trees = done(m)
    rgb = paint(rgb, trees, (10, 6, 22), 0.97)
    rgb += soft_rim(trees, mcx, mcy, 0.35, 4)[..., None] * np.array([150, 110, 230.])
    # violet glow in the crowns (leaves catching moonlight)
    crown_glow = gaussian_filter(trees, 6) * np.clip(1 - Y / (H * 0.55), 0, 1)
    rgb += (crown_glow * trees)[..., None] * np.array([26, 8, 36.])
    rgb += noise(H, W, 0.7, 9)[..., None] * 1.2
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def elf_lantern():
    w, h, s4 = 48, 128, 4
    m = Image.new("L", (w * s4, h * s4), 0)
    g = Image.new("L", (w * s4, h * s4), 0)
    d, gd = ImageDraw.Draw(m), ImageDraw.Draw(g)
    cx = w * s4 / 2
    for k in range(5):
        y = k * 9 * s4
        d.ellipse([cx - 2.5 * s4, y, cx + 2.5 * s4, y + 10 * s4], outline=255, width=int(1.2 * s4))
    top = 48 * s4
    # crescent hook
    d.arc([cx - 12 * s4, top - 12 * s4, cx + 12 * s4, top + 8 * s4], 200, 340, fill=255, width=int(2.5 * s4))
    # teardrop glass with silver leaf ribs
    pts = []
    for k in range(60):
        t = k / 59 * 2 * math.pi
        x = math.sin(t) * 14 * (1 - 0.35 * math.cos(t))
        y = -math.cos(t) * 30
        pts.append((cx + x * s4, (top + 34) * s4 / s4 * 1 + y * s4 + 0))
    gd.polygon(pts, fill=255)
    for sgn in (-1, 1):
        blade(d, cx, top + 4 * s4, math.pi / 2 + sgn * 0.35, 66 * s4, 5 * s4)
    d.ellipse([cx - 4 * s4, top + 62 * s4, cx + 4 * s4, top + 70 * s4], fill=255)
    a = np.array(m.resize((w, h), Image.LANCZOS), dtype=float) / 255
    ga = np.array(g.resize((w, h), Image.LANCZOS), dtype=float) / 255
    out = metal(a, *SILVER, emboss=0.8)
    yy, xx = np.mgrid[0:h, 0:w]
    core = np.exp(-(((xx - w / 2) / 6) ** 2 + ((yy - 82) / 12) ** 2))
    glass = np.array([110, 200, 255.]) * (0.6 + 0.4 * core[..., None]) + core[..., None] * np.array([80, 50, 0.])
    rgb = glass * ga[..., None] * (1 - a[..., None]) + out[..., :3] * a[..., None]
    alpha = np.clip(a + ga * 0.9, 0, 1)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8), "RGBA")


def white_glow(n, power=1.6):
    yy, xx = np.mgrid[0:n, 0:n] - n / 2 + 0.5
    a = np.clip(1 - np.hypot(xx, yy) / (n / 2), 0, 1) ** power
    return Image.fromarray(np.dstack([np.full((n, n, 3), 255.), a * 255]).astype(np.uint8), "RGBA")


def petal():
    n = 32
    m = Image.new("L", (n * 4, n * 4), 0)
    d = ImageDraw.Draw(m)
    leaf(d, 16, n * 2, -0.2, 100, 30, 0.6)
    a = np.array(m.resize((n, n), Image.LANCZOS), dtype=float) / 255
    xx = np.linspace(0, 1, n)[None, :]
    rgb = np.dstack([np.full((n, n), 255.), np.full((n, n), 255.), np.full((n, n), 255.)]) * (0.75 + 0.25 * xx)[..., None]
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def beam():
    w, h = 128, 512
    xx = np.linspace(-1, 1, w)[None, :]
    yy = np.linspace(0, 1, h)[:, None]
    a = np.exp(-(xx / (0.18 + (1 - yy) * 0.25)) ** 2) * (yy ** 0.6) * np.clip(0.85 + 0.15 * np.sin(yy * 40), 0, 1)
    return Image.fromarray(np.dstack([np.full((h, w, 3), 255.), np.clip(a, 0, 1) * 255]).astype(np.uint8), "RGBA")


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    save(moonglade_art(), out, "MoongladeArt")
    save(corner(), out, "MoongladeCorner")
    save(corner(top=True), out, "MoongladeCornerTop")
    save(trim(), out, "MoongladeTrim")
    save(panel_corner(), out, "MoongladePanelCorner")
    top = edge_top()
    save(top, out, "MoongladeEdgeT")
    save(top.transpose(Image.FLIP_TOP_BOTTOM), out, "MoongladeEdgeB")
    left = top.transpose(Image.TRANSPOSE)
    save(left, out, "MoongladeEdgeL")
    save(left.transpose(Image.FLIP_LEFT_RIGHT), out, "MoongladeEdgeR")
    save(elf_lantern(), out, "ElfLantern")
    save(white_glow(128), out, "SoftGlow")
    save(petal(), out, "Petal")
    save(beam(), out, "MoonBeam")
    print("ok")


if __name__ == "__main__":
    main()
