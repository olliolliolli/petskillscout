# "Hunter's Camp" theme art: a night in the woods by the fire.
# Usage: python -I tools/art/theme_camp.py PetSkillScout/Textures/Theme
#   CampArt      whole-window picture: night sky with the Milky Way and stars,
#                a far ridge, spruces on both sides lit orange from below by
#                the campfire, the fire's glow rising from the bottom.
#   CampCorner   forged iron corner with rivets and a warm edge (all corners)
#   CampTrim     iron bar with an ember line under it (header)
#   CampPanelCorner, CampEdge{T,B,L,R}: small iron corners, warm hairline edges
#   Ember, FireGlow: sprites for the animated sparks and the flicker
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

W, H = 1024, 672


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


def noise(h, w, r, seed):
    rng = np.random.default_rng(seed)
    n = gaussian_filter(rng.random((h, w)), r, mode="reflect")
    return (n - n.mean()) / (n.std() + 1e-9)


def radial(cx, cy, rx, ry):
    yy, xx = np.mgrid[0:H, 0:W]
    return np.hypot((xx - cx) / rx, (yy - cy) / ry)


def spruce(d, x, base, hgt, s, rng):
    """A spruce: tiers of drooping boughs with ragged needle edges."""
    tiers = int(hgt / 22)
    for k in range(tiers):
        t = k / tiers
        y = base - hgt * t
        half = (1 - t) ** 0.9 * hgt * 0.30 + 4
        droop = 10 + half * 0.25
        pts = [(x, y - hgt / tiers * 1.6)]
        n = 14
        for j in range(n + 1):  # right bough, ragged lower edge
            u = j / n
            px = x + half * u
            py = y - hgt / tiers * 1.6 * (1 - u) * 0.4 + droop * u ** 1.6 + (rng.uniform(-3, 3) if j % 2 else 0)
            pts.append((px, py))
        for j in range(n, -1, -1):
            u = j / n
            px = x - half * u
            py = y - hgt / tiers * 1.6 * (1 - u) * 0.4 + droop * u ** 1.6 + (rng.uniform(-3, 3) if j % 2 else 0)
            pts.append((px, py))
        d.polygon([(px * s, py * s) for px, py in pts], fill=255)
    d.rectangle([(x - 3) * s, (base - 10) * s, (x + 3) * s, (base + 40) * s], fill=255)
    d.polygon([(x * s, (base - hgt - 16) * s), ((x - 3) * s, (base - hgt + 10) * s), ((x + 3) * s, (base - hgt + 10) * s)], fill=255)


def camp_art():
    yy = np.linspace(0, 1, H)[:, None, None]
    top, mid, bot = np.array([5, 8, 20.]), np.array([12, 14, 30.]), np.array([30, 18, 14.])
    rgb = np.where(yy < 0.6, top + (mid - top) * (yy / 0.6), mid + (bot - mid) * ((yy - 0.6) / 0.4))
    rgb = np.broadcast_to(rgb, (H, W, 3)).copy()
    # Milky Way: a soft diagonal band with dust
    Y, X = np.mgrid[0:H, 0:W]
    dband = np.abs((Y - 40) - (X - 200) * 0.32) / 70
    band = np.exp(-dband ** 2) * np.clip(0.7 + 0.22 * noise(H, W, 12, 2), 0, 2) * np.clip(0.75 + 0.25 * noise(H, W, 40, 3), 0, 2)
    band *= np.clip(1 - Y / (H * 0.7), 0, 1)
    rgb += band[..., None] * np.array([40, 38, 56.])
    rgb -= (np.clip(noise(H, W, 8, 4) - 1.2, 0, 2) * band * 10)[..., None]
    # stars, denser in the band
    rng = random.Random(1)
    stars = np.zeros((H, W))
    for _ in range(1100):
        x, y = rng.randrange(W), rng.randrange(int(H * 0.7))
        if rng.random() < 0.5 + band[y, x]:
            stars[y, x] = max(stars[y, x], 0.2 + rng.random() ** 4 * 0.8)
    rgb += stars[..., None] * np.array([240, 236, 226.]) * np.clip(1 - Y / (H * 0.75), 0, 1)[..., None]
    rgb += gaussian_filter(stars, 1.2)[..., None] * np.array([150, 160, 220.]) * 2.5
    # the fire's glow from below
    fire = np.exp(-radial(W * 0.5, H + 70, 470, 300) ** 2)
    rgb += fire[..., None] * np.array([170, 78, 22.])
    rgb += np.exp(-radial(W * 0.5, H + 20, 200, 110) ** 2)[..., None] * np.array([110, 60, 20.])
    # far ridge
    S = 2
    m = Image.new("L", (W * S, H * S), 0)
    d = ImageDraw.Draw(m)
    pts = [(0, H * S)]
    for x in range(0, W + 8, 8):
        pts.append((x * S, (H - 150 - 30 * math.sin(x / 210) - 12 * math.sin(x / 63 + 2)) * S))
    pts.append((W * S, H * S))
    d.polygon(pts, fill=255)
    ridge = np.array(m.resize((W, H), Image.LANCZOS), dtype=float) / 255
    rgb = rgb * (1 - ridge[..., None] * 0.75) + np.array([10, 10, 16.]) * ridge[..., None] * 0.75
    # spruces on both sides, lit from the fire on their inner edges
    m = Image.new("L", (W * S, H * S), 0)
    d = ImageDraw.Draw(m)
    rng = random.Random(7)
    for x, base, h in ((-10, H + 20, 600), (70, H + 30, 500), (150, H + 40, 380), (215, H + 30, 250),
                       (W + 10, H + 20, 620), (W - 75, H + 30, 470), (W - 160, H + 40, 360), (W - 225, H + 30, 240)):
        spruce(d, x, base, h, S, rng)
    trees = np.array(m.resize((W, H), Image.LANCZOS), dtype=float) / 255
    # rim light toward the middle (the fire): left trees lit on the right, right trees on the left
    shift = np.where(X < W / 2, -2, 2)
    rolled_l = np.roll(trees, -2, 1)
    rolled_r = np.roll(trees, 2, 1)
    rim = np.where(X < W / 2, np.clip(trees - rolled_l, 0, 1), np.clip(trees - rolled_r, 0, 1))
    rim = gaussian_filter(rim, 0.7) * np.clip(1.4 - np.abs(X - W / 2) / (W / 2), 0, 1) * np.clip(Y / H * 1.6 - 0.3, 0, 1)
    rgb = rgb * (1 - trees[..., None]) + np.array([4, 6, 8.]) * trees[..., None]
    rgb += rim[..., None] * np.array([255, 120, 40.]) * 0.9
    # ground
    rgb[H - 18:] = rgb[H - 18:] * 0.6 + np.array([20, 10, 6.]) * 0.4
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def metal(mask, top, bottom, light=0.8, emboss=1.6, shadow=0.7, warm=None):
    w, h = mask.size
    m = np.array(mask, dtype=float) / 255
    b = gaussian_filter(m, emboss)
    gy, gx = np.gradient(b)
    shade = -(gx + gy) * 6
    t = np.linspace(0, 1, h)[:, None, None]
    base = np.array(top, float) * (1 - t) + np.array(bottom, float) * t
    rgb = np.broadcast_to(base, (h, w, 3)) * (1 + np.clip(shade, -1, 1)[..., None] * light)
    rgb = rgb * (1 + noise(h, w, 0.6, 5)[..., None] * 0.08)
    if warm is not None:  # ember light on the lower-right edges
        edge = np.clip(m - np.roll(np.roll(m, -1, 0), -1, 1), 0, 1)
        rgb += edge[..., None] * np.array(warm, float)
    sh = np.roll(np.roll(gaussian_filter(m, 2.2), 2, 0), 2, 1) * shadow
    a = m + sh * (1 - m)
    out = np.zeros((h, w, 4))
    out[..., :3] = np.where(m[..., None] > 0, rgb, 0)
    out[..., 3] = a * 255
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


IRON = ((120, 112, 104), (40, 36, 34))


def corner():
    S = 4
    N = 128 * S
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    Wd = 46
    d.polygon([(0, 0), (N - 120, 0), (N - 150, Wd), (Wd, Wd), (Wd, N - 150), (0, N - 120)], fill=255)
    # a pointed finial at both ends
    d.polygon([(N - 150, 0), (N - 60, Wd / 2), (N - 150, Wd)], fill=255)
    d.polygon([(0, N - 150), (Wd / 2, N - 60), (Wd, N - 150)], fill=255)
    img = metal(m.resize((128, 128), Image.LANCZOS), *IRON, warm=(150, 70, 20))
    r = Image.new("L", (N, N), 0)
    rd = ImageDraw.Draw(r)
    for x, y in ((24, 24), (150, 24), (290, 24), (24, 150), (24, 290)):
        rd.ellipse([x - 11, y - 11, x + 11, y + 11], fill=255)
    return Image.alpha_composite(img, metal(r.resize((128, 128), Image.LANCZOS), (200, 190, 176), (60, 54, 50), light=1.4, emboss=0.7, shadow=0))


def panel_corner():
    S = 4
    N = 32 * S
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    d.polygon([(0, 0), (N - 24, 0), (N - 40, 16), (16, 16), (16, N - 40), (0, N - 24)], fill=255)
    img = metal(m.resize((32, 32), Image.LANCZOS), *IRON, emboss=0.8, warm=(160, 80, 24))
    r = Image.new("L", (N, N), 0)
    ImageDraw.Draw(r).ellipse([4, 4, 26, 26], fill=255)
    return Image.alpha_composite(img, metal(r.resize((32, 32), Image.LANCZOS), (210, 196, 180), (60, 54, 50), light=1.4, emboss=0.6, shadow=0))


def trim():
    S = 4
    w, h = 256, 16
    m = Image.new("L", (w * S, h * S), 0)
    d = ImageDraw.Draw(m)
    d.rectangle([0, 12, w * S, 40], fill=255)
    bar = metal(m.resize((w, h), Image.LANCZOS), *IRON, emboss=0.8, shadow=0.6)
    a = np.array(bar, dtype=float)
    glow = np.zeros((h, w))
    glow[11:13, :] = 1
    glow = gaussian_filter(glow, (1.2, 0))
    a[..., :3] += glow[..., None] * np.array([255, 120, 40.]) * 1.2
    a[..., 3] = np.clip(a[..., 3] + glow * 200, 0, 255)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def edge_top():
    S = 4
    w, h = 64, 8
    m = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(m)
    d.rectangle([0, 0, w * S, 1 * S], fill=(250, 160, 80, 190))
    d.rectangle([0, 1 * S, w * S, 2 * S], fill=(230, 110, 40, 70))
    d.rectangle([0, 2 * S, w * S, 5 * S], fill=(220, 100, 30, 22))
    return m.resize((w, h), Image.LANCZOS)


def ember():
    n = 16
    yy, xx = np.mgrid[0:n, 0:n] - n / 2 + 0.5
    r = np.hypot(xx, yy)
    a = np.clip(np.exp(-(r / 1.4) ** 2) + np.exp(-(r / 4) ** 2) * 0.55, 0, 1)
    core = np.exp(-(r / 1.6) ** 2)
    rgb = np.dstack([np.full((n, n), 255.), 150 + core * 90, 60 + core * 120])
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def fireglow():
    w, h = 512, 128
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.hypot((xx - w / 2) / (w / 2), (yy - h) / h)
    a = np.clip(1 - r, 0, 1) ** 1.6
    rgb = np.dstack([np.full((h, w), 255.), np.full((h, w), 140.), np.full((h, w), 50.)])
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    save(camp_art(), out, "CampArt")
    c = corner()
    save(c, out, "CampCorner")
    save(panel_corner(), out, "CampPanelCorner")
    save(trim(), out, "CampTrim")
    top = edge_top()
    save(top, out, "CampEdgeT")
    save(top.transpose(Image.FLIP_TOP_BOTTOM), out, "CampEdgeB")
    left = top.transpose(Image.TRANSPOSE)
    save(left, out, "CampEdgeL")
    save(left.transpose(Image.FLIP_LEFT_RIGHT), out, "CampEdgeR")
    save(ember(), out, "Ember")
    save(fireglow(), out, "FireGlow")
    print("ok")


if __name__ == "__main__":
    main()
