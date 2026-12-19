# Moonglade theme in the night elf style: the frame pieces and sprites (the
# painting and its waterfalls come from theme_moonglade_art.py).
# Usage: python -I tools/art/theme_elf.py PetSkillScout/Textures/Theme
#   MoongladeCorner(Top), MoongladeTrim, MoongladePanelCorner, MoongladeEdge*:
#                  silver elven filigree: crescents, glaive-like leaf blades,
#                  violet gems
#   SoftGlow, Petal: white sprites tinted in the game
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


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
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
    save(white_glow(128), out, "SoftGlow")
    save(petal(), out, "Petal")
    print("ok")


if __name__ == "__main__":
    main()
