# Living scenes for the Hunter's Journal and Moonglade themes (third generation),
# drawn like the Hunter's Camp: layered silhouettes, light and air; plus the
# sprites the game animates over them.
# Usage: python -I tools/art/theme_fx.py PetSkillScout/Textures/Theme
#   JournalArt   a forest at dusk: misty layers of trees, light rays through the
#                crowns, great trunks framing the sides, ferns in the corners
#   MoongladeArt a night lake in Moonglade: stars and aurora, the moon and its
#                path on the water, a ring of mountains, slender elven trees
#   Firefly, Leaf, Wisp, Rays, Shimmer, JournalEdge{T,B,L,R}: sprites and edges
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

W, H = 1024, 672
S = 2  # supersampling of the silhouettes


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


def noise(h, w, r, seed):
    rng = np.random.default_rng(seed)
    n = gaussian_filter(rng.random((h, w)), r, mode="reflect")
    return (n - n.mean()) / (n.std() + 1e-9)


def radial(cx, cy, rx, ry):
    yy, xx = np.mgrid[0:H, 0:W]
    return np.hypot((xx - cx) / rx, (yy - cy) / ry)


def canvas():
    m = Image.new("L", (W * S, H * S), 0)
    return m, ImageDraw.Draw(m)


def done(m, blur=0):
    a = np.array(m.resize((W, H), Image.LANCZOS), dtype=float) / 255
    return gaussian_filter(a, blur) if blur else a


def paint(rgb, mask, col, alpha=1.0):
    return rgb * (1 - mask[..., None] * alpha) + np.array(col, float) * mask[..., None] * alpha


def rim(mask, toward_x, power=1.0):
    """Light on the edges of a silhouette that face the middle of the picture."""
    X = np.arange(W)[None, :]
    left = np.clip(mask - np.roll(mask, -2, 1), 0, 1)   # lit on the right side
    right = np.clip(mask - np.roll(mask, 2, 1), 0, 1)   # lit on the left side
    top = np.clip(mask - np.roll(mask, 2, 0), 0, 1)
    r = np.where(X < toward_x, left, right) * 0.8 + top * 0.6
    return gaussian_filter(r, 0.7) * power


def leaf(d, cx, cy, ang, ln, wd, tip=0.8):
    pts = []
    for k in range(24):
        t = k / 23
        pts.append((t * ln, -math.sin(t * math.pi) ** tip * wd))
    for k in range(23, -1, -1):
        t = k / 23
        pts.append((t * ln, math.sin(t * math.pi) ** tip * wd))
    ca, sa = math.cos(ang), math.sin(ang)
    d.polygon([(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts], fill=255)


def fern(d, x0, y0, a0, bend, length, lf):
    pts = []
    for j in range(48):
        t = j / 47
        a = a0 + t * bend
        pts.append((x0 + math.cos(a) * length * t, y0 + math.sin(a) * length * t))
    d.line([(x * S, y * S) for x, y in pts], fill=255, width=int(2.5 * S))
    for j in range(4, 48, 3):
        t = j / 47
        (px, py), (qx, qy) = pts[j - 1], pts[j]
        a = math.atan2(qy - py, qx - px)
        ln = ((1 - t) * lf + lf * 0.25)
        for side in (-1, 1):
            leaf(d, px * S, py * S, a + side * 0.8, ln * S, ln * 0.26 * S)


def crown(d, x, y, r, rng, lumps=9):
    """A rounded tree crown of overlapping lumps."""
    for _ in range(lumps):
        a = rng.uniform(0, 2 * math.pi)
        rr = r * rng.uniform(0.45, 0.75)
        cx, cy = x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.4
        d.ellipse([(cx - rr) * S, (cy - rr * 0.85) * S, (cx + rr) * S, (cy + rr * 0.85) * S], fill=255)
    d.ellipse([(x - r * 0.7) * S, (y - r * 0.6) * S, (x + r * 0.7) * S, (y + r * 0.6) * S], fill=255)


# ---------- sprites ---------------------------------------------------------------------------
def glow_sprite(n, core_r, glow_r, glow_a, col, core_col):
    yy, xx = np.mgrid[0:n, 0:n] - n / 2 + 0.5
    r = np.hypot(xx, yy)
    core = np.exp(-(r / core_r) ** 2)
    a = np.clip(core + np.exp(-(r / glow_r) ** 2) * glow_a, 0, 1)
    rgb = np.array(col, float)[None, None, :] * (1 - core[..., None]) + np.array(core_col, float)[None, None, :] * core[..., None]
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def leaf_sprite():
    n = 32
    m = Image.new("L", (n * 4, n * 4), 0)
    d = ImageDraw.Draw(m)
    leaf(d, 10, n * 2, 0, 108, 34, 0.75)
    d.line([(0, n * 2), (118, n * 2)], fill=0, width=2)
    a = np.array(m.resize((n, n), Image.LANCZOS), dtype=float) / 255
    xx = np.linspace(0, 1, n)[None, :]
    rgb = np.dstack([np.full((n, n), 120.), np.full((n, n), 170.), np.full((n, n), 60.)])
    rgb *= (0.75 + 0.35 * xx)[..., None]
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def rays_sprite():
    w, h = 512, 512
    Y, X = np.mgrid[0:h, 0:w]
    ang = np.arctan2(Y + 200, X - w * 0.5)
    r = (np.sin(ang * 30) * 0.5 + 0.5) ** 6 * (np.sin(ang * 7 + 1.1) * 0.5 + 0.5)
    r *= np.exp(-np.hypot(X - w * 0.5, Y + 200) / 520) * np.clip(1.1 - Y / h, 0, 1)
    a = np.clip(r * 2.2, 0, 1)
    rgb = np.dstack([np.full((h, w), 200.), np.full((h, w), 240.), np.full((h, w), 150.)])
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def shimmer_sprite():
    w, h = 64, 256
    yy = np.linspace(0, 1, h)[:, None]
    xx = np.linspace(-1, 1, w)[None, :]
    a = np.exp(-(xx / (0.25 + yy * 0.35)) ** 2) * np.exp(-yy * 1.6)
    a *= np.clip(0.5 + 0.5 * np.sin(yy * 70), 0, 1) ** 0.6
    rgb = np.dstack([np.full((h, w), 200.), np.full((h, w), 215.), np.full((h, w), 255.)])
    return Image.fromarray(np.dstack([rgb, np.clip(a, 0, 1) * 255]).astype(np.uint8), "RGBA")


def journal_edge():
    S4 = 4
    w, h = 64, 8
    m = Image.new("RGBA", (w * S4, h * S4), (0, 0, 0, 0))
    d = ImageDraw.Draw(m)
    d.rectangle([0, 0, w * S4, 1 * S4], fill=(214, 220, 150, 170))
    d.rectangle([0, 1 * S4, w * S4, 2 * S4], fill=(160, 210, 120, 60))
    d.rectangle([0, 2 * S4, w * S4, 5 * S4], fill=(140, 200, 110, 18))
    return m.resize((w, h), Image.LANCZOS)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import theme_scenes
    save(theme_scenes.journal_art(), out, "JournalArt")
    save(theme_scenes.moonglade_art(), out, "MoongladeArt")
    save(glow_sprite(16, 1.3, 4.5, 0.6, (190, 240, 110), (255, 255, 210)), out, "Firefly")
    save(glow_sprite(32, 3.0, 9, 0.55, (130, 170, 255), (235, 245, 255)), out, "Wisp")
    save(leaf_sprite(), out, "Leaf")
    save(rays_sprite(), out, "Rays")
    save(shimmer_sprite(), out, "Shimmer")
    top = journal_edge()
    save(top, out, "JournalEdgeT")
    save(top.transpose(Image.FLIP_TOP_BOTTOM), out, "JournalEdgeB")
    left = top.transpose(Image.TRANSPOSE)
    save(left, out, "JournalEdgeL")
    save(left.transpose(Image.FLIP_LEFT_RIGHT), out, "JournalEdgeR")
    print("ok")


if __name__ == "__main__":
    main()
