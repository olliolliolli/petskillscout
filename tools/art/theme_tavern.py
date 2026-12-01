# "WoW" theme: a warm tavern (third generation art).
# Usage: python -I tools/art/theme_tavern.py PetSkillScout/Textures/Theme
#   ClassicArt   the tavern wall: oak planks, a ceiling beam, posts with iron
#                brackets, warm light from the lanterns and from above
#   Lantern      a forged lantern on its chain (hangs beside the window, swings)
#   LanternGlow  its warm light (flickers)
#   Mote         a speck of dust in the light
#   LightRays    white rays from above (tinted warm in the game, breathing)
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

W, H = 1024, 672


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


def noise(h, w, sy, sx, seed):
    rng = np.random.default_rng(seed)
    n = gaussian_filter(rng.random((h, w)), (sy, sx), mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-9)


def radial(cx, cy, rx, ry):
    yy, xx = np.mgrid[0:H, 0:W]
    return np.hypot((xx - cx) / rx, (yy - cy) / ry)


def wood(h, w, base, seed, plank=None, vertical=False):
    """Oak with long grain; planks with joints when plank is given."""
    if vertical:
        return np.transpose(wood(w, h, base, seed, plank), (1, 0, 2))
    rgb = np.zeros((h, w, 3)) + np.array(base, float)
    grain = noise(h, w, 1.2, 70, seed) * 0.55 + noise(h, w, 0.5, 25, seed + 1) * 0.35 + noise(h, w, 6, 160, seed + 2) * 0.5
    rgb *= (1 + grain * 0.11)[..., None]
    if plank:
        rng = np.random.default_rng(seed)
        for y0 in range(0, h, plank):
            rgb[y0:y0 + plank] *= 1 + rng.uniform(-0.08, 0.08)
            rgb[y0:y0 + 2] *= 0.35
            rgb[y0 + 2:y0 + 3] *= 1.25
            jx = int(rng.uniform(w * 0.2, w * 0.8))
            rgb[y0:y0 + plank, jx:jx + 2] *= 0.45
    return rgb


def tavern_art():
    rgb = wood(H, W, (46, 31, 18), 1, plank=84)
    Y, X = np.mgrid[0:H, 0:W]
    # ceiling beam behind the header, posts at both sides with iron brackets
    beam = wood(70, W, (36, 24, 14), 5)
    beam[-6:] *= 0.5
    beam[:3] *= 1.3
    rgb[:70] = beam
    for x0 in (0, W - 44):
        post = wood(H, 44, (34, 22, 12), 7 + x0, vertical=True)
        post[:, :3] *= 1.3
        post[:, -4:] *= 0.5
        rgb[:, x0:x0 + 44] = post
        for y0 in (90, H - 120):
            rgb[y0:y0 + 26, x0:x0 + 44] = np.array([48, 46, 44.]) * (1 + noise(26, 44, 0.6, 0.6, y0)[..., None] * 0.1)
            rgb[y0:y0 + 2, x0:x0 + 44] *= 1.5
            rgb[y0 + 24:y0 + 26, x0:x0 + 44] *= 0.5
            for bx in (x0 + 10, x0 + 34):
                r = np.hypot(X[y0:y0 + 26, x0:x0 + 44] - bx, Y[y0:y0 + 26, x0:x0 + 44] - (y0 + 13))
                rgb[y0:y0 + 26, x0:x0 + 44] += np.clip(3.5 - r, 0, 1)[..., None] * 70
    # warm light: the two lanterns by the top corners and a glow from above
    for lx in (40, W - 40):
        rgb += np.exp(-radial(lx, 130, 300, 260) ** 2)[..., None] * np.array([80, 46, 16.])
    rgb += np.exp(-radial(W * 0.5, -80, 520, 420) ** 2)[..., None] * np.array([40, 26, 10.])
    # darker toward the bottom and the far corners
    rgb *= (1 - np.clip(radial(W * 0.5, H * 0.35, W * 0.7, H * 0.9) - 0.7, 0, 1) * 0.6)[..., None]
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def metal_shade(a, top, bottom):
    h, w = a.shape
    t = np.linspace(0, 1, h)[:, None, None]
    base = np.array(top, float) * (1 - t) + np.array(bottom, float) * t
    b = gaussian_filter(a, 1.2)
    gy, gx = np.gradient(b)
    shade = np.clip(-(gx + gy) * 6, -1, 1)
    return np.broadcast_to(base, (h, w, 3)) * (1 + shade[..., None] * 0.8)


def lantern():
    w, h, s = 64, 128, 4
    m = Image.new("L", (w * s, h * s), 0)
    glass = Image.new("L", (w * s, h * s), 0)
    d, g = ImageDraw.Draw(m), ImageDraw.Draw(glass)
    cx = w * s / 2
    # chain
    for k in range(6):
        y = k * 9 * s
        if k % 2:
            d.ellipse([cx - 2 * s, y, cx + 2 * s, y + 10 * s], outline=255, width=int(1.4 * s))
        else:
            d.ellipse([cx - 3.5 * s, y, cx + 3.5 * s, y + 10 * s], outline=255, width=int(1.4 * s))
    top = 54 * s
    d.ellipse([cx - 5 * s, top - 6 * s, cx + 5 * s, top + 2 * s], outline=255, width=int(2 * s))
    d.polygon([(cx - 16 * s, top + 14 * s), (cx + 16 * s, top + 14 * s), (cx + 6 * s, top), (cx - 6 * s, top)], fill=255)
    d.rectangle([cx - 18 * s, top + 14 * s, cx + 18 * s, top + 18 * s], fill=255)
    body0, body1 = top + 18 * s, top + 60 * s
    g.rectangle([cx - 15 * s, body0, cx + 15 * s, body1], fill=255)
    for bx in (-16, -6, 4, 14):
        d.rectangle([cx + bx * s, body0, cx + (bx + 2) * s, body1], fill=255)
    d.rectangle([cx - 18 * s, body1, cx + 18 * s, body1 + 4 * s], fill=255)
    d.polygon([(cx - 14 * s, body1 + 4 * s), (cx + 14 * s, body1 + 4 * s), (cx + 5 * s, body1 + 12 * s), (cx - 5 * s, body1 + 12 * s)], fill=255)
    a = np.array(m.resize((w, h), Image.LANCZOS), dtype=float) / 255
    ga = np.array(glass.resize((w, h), Image.LANCZOS), dtype=float) / 255
    iron = metal_shade(a, (110, 100, 90), (40, 34, 30))
    yy, xx = np.mgrid[0:h, 0:w]
    flame = np.exp(-(((xx - w / 2) / 6) ** 2 + ((yy - 96) / 10) ** 2))
    glow = np.array([255, 170, 70.]) * (0.55 + 0.45 * flame[..., None]) + flame[..., None] * np.array([0, 60, 80.])
    rgb = glow * ga[..., None] * (1 - a[..., None]) + iron * a[..., None]
    alpha = np.clip(a + ga * 0.92, 0, 1)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8), "RGBA")


def glow(n, col, power=1.6):
    yy, xx = np.mgrid[0:n, 0:n] - n / 2 + 0.5
    r = np.hypot(xx, yy) / (n / 2)
    a = np.clip(1 - r, 0, 1) ** power
    rgb = np.dstack([np.full((n, n), c, float) for c in col])
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def rays():
    w, h = 512, 512
    Y, X = np.mgrid[0:h, 0:w]
    ang = np.arctan2(Y + 220, X - w * 0.5)
    r = (np.sin(ang * 26) * 0.5 + 0.5) ** 5 * (np.sin(ang * 6 + 0.7) * 0.5 + 0.5)
    r *= np.exp(-np.hypot(X - w * 0.5, Y + 220) / 560) * np.clip(1.1 - Y / h, 0, 1)
    a = np.clip(gaussian_filter(r, 2) * 2.2, 0, 1)
    return Image.fromarray(np.dstack([np.full((h, w, 3), 255.), a * 255]).astype(np.uint8), "RGBA")


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    # the background is a painting (tavern_painting.webp, generated with
    # FLUX.1-schnell); the drawn plank wall is the fallback
    src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tavern_painting.webp")
    if os.path.exists(src):
        art = Image.open(src).convert("RGB").resize((W, H), Image.LANCZOS)
        a = np.array(art, float) * 0.92
        save(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB"), out, "ClassicArt")
    else:
        save(tavern_art(), out, "ClassicArt")
    save(lantern(), out, "Lantern")
    save(glow(128, (255, 170, 80)), out, "LanternGlow")
    save(glow(16, (255, 220, 160), 1.2), out, "Mote")
    save(rays(), out, "LightRays")
    print("ok")


if __name__ == "__main__":
    main()
