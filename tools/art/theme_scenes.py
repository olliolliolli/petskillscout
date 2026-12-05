# Scenes for the Hunter's Journal and Moonglade themes (used by theme_fx.py):
# layered forests with ragged leaf crowns, soft light on the side facing the
# light, air between the layers.
import math, random
import numpy as np
from scipy.ndimage import gaussian_filter
from theme_fx import W, H, S, canvas, done, paint, noise, radial, fern
from PIL import Image


def soft_rim(mask, lx, ly, power=1.0, width=2.5):
    """Soft light on the side of a silhouette that faces the light point."""
    b = gaussian_filter(mask, width)
    gy, gx = np.gradient(b)
    Y, X = np.mgrid[0:H, 0:W]
    dx, dy = lx - X, ly - Y
    ln = np.hypot(dx, dy) + 1e-6
    dot = (gx * dx + gy * dy) / ln
    return np.clip(-dot * 9, 0, 1) * mask * power


def tree(d, x, base, h, cr, rng, lean=0.0, dense=1.0):
    """A broadleaf tree: tapered trunk, limbs, a ragged crown of leaf clusters."""
    top = base - h
    w0 = max(3, cr * 0.11)
    cx = x + lean
    d.polygon([((x - w0) * S, (base + 10) * S), ((x + w0) * S, (base + 10) * S),
               ((cx + w0 * 0.4) * S, (top + cr * 0.6) * S), ((cx - w0 * 0.4) * S, (top + cr * 0.6) * S)], fill=255)
    centres = []
    for _ in range(int(7 * dense)):
        a = rng.uniform(0, 2 * math.pi)
        rr = cr * rng.uniform(0.1, 0.55)
        centres.append((cx + math.cos(a) * rr * 1.1, top + cr * 0.55 + math.sin(a) * rr * 0.75))
    for (sx, sy) in centres:
        d.line([(cx * S, (top + cr * 1.1) * S), (sx * S, sy * S)], fill=255, width=int(max(2, w0 * 0.5) * S))
        for _ in range(int(34 * dense)):
            ox, oy = rng.gauss(0, cr * 0.22), rng.gauss(0, cr * 0.17)
            r = rng.uniform(cr * 0.11, cr * 0.24)
            d.ellipse([(sx + ox - r) * S, (sy + oy - r * 0.8) * S, (sx + ox + r) * S, (sy + oy + r * 0.8) * S], fill=255)


def forest_band(d, y, rng, crmin, crmax, hmin, hmax, step):
    x = -30
    while x < W + 30:
        tree(d, x, y, rng.uniform(hmin, hmax), rng.uniform(crmin, crmax), rng, rng.uniform(-8, 8), 0.8)
        x += step * rng.uniform(0.7, 1.3)


def journal_art():
    Y, X = np.mgrid[0:H, 0:W]
    yy = (Y / H)[..., None]
    top, mid, bot = np.array([8, 22, 22.]), np.array([34, 64, 44.]), np.array([7, 16, 12.])
    t1 = np.clip(yy / 0.58, 0, 1) ** 1.3
    t2 = np.clip((yy - 0.58) / 0.42, 0, 1) ** 0.8
    rgb = np.where(yy < 0.58, top + (mid - top) * t1, mid + (bot - mid) * t2)
    lx, ly = W * 0.5, H * 0.55
    rgb = rgb + np.exp(-radial(lx, ly, 340, 170) ** 2)[..., None] * np.array([80, 86, 40.])
    ang = np.arctan2(Y + 300, X - W * 0.47)
    rays = (np.sin(ang * 36) * 0.5 + 0.5) ** 5 * (np.sin(ang * 9 + 0.8) * 0.5 + 0.5)
    rays = gaussian_filter(rays * np.exp(-np.hypot(X - W * 0.47, Y + 300) / 800) * np.clip(1.2 - Y / H, 0, 1), 2)
    rgb += rays[..., None] * np.array([120, 150, 80.]) * 0.35
    rng = random.Random(3)
    # three layers of forest: further = lighter, softer
    for (yb, crmin, crmax, hmin, hmax, step, col, alpha, blur, rimp) in (
            (H * 0.66, 26, 40, 70, 120, 34, (36, 66, 50), 0.85, 1.6, 0.0),
            (H * 0.80, 42, 62, 130, 210, 64, (20, 42, 32), 0.92, 0.8, 0.18),
            (H * 1.00, 62, 90, 230, 360, 150, (9, 22, 16), 0.96, 0.0, 0.3)):
        m, d = canvas()
        if yb < H:
            d.rectangle([0, yb * S, W * S, H * S], fill=255)
        forest_band(d, yb, rng, crmin, crmax, hmin, hmax, step)
        layer = done(m, blur)
        if yb >= H:  # the nearest layer only at the sides: the middle stays open
            layer *= np.clip(np.abs(X - W / 2) / (W * 0.22) - 0.6, 0, 1)
        rgb = paint(rgb, layer, col, alpha)
        if rimp:
            rgb += soft_rim(layer, lx, ly, rimp)[..., None] * np.array([110, 130, 60.])
        fog = np.exp(-((Y - yb + 20) / 55) ** 2) * (0.7 + 0.3 * noise(H, W, 30, int(yb)))
        rgb = paint(rgb, np.clip(fog, 0, 1), (60, 96, 70), 0.28)
    # great trunks framing the sides, leaves hanging over the top corners, ferns
    m, d = canvas()
    for side in (-1, 1):
        x = W / 2 + side * (W / 2 + 6)
        d.polygon([((x - 58) * S, (H + 10) * S), ((x + 58) * S, (H + 10) * S), ((x + 36) * S, -10 * S), ((x - 36) * S, -10 * S)], fill=255)
        for k in (-1, 1):
            d.polygon([((x + k * 30) * S, (H - 70) * S), ((x + k * 120) * S, (H + 10) * S), ((x + k * 10) * S, (H + 10) * S)], fill=255)
        for k in range(3):
            by = 40 + k * 60
            ex = x - side * (170 + k * 50)
            d.line([(x * S, (by + 30) * S), (((x + ex) / 2) * S, (by - 10) * S), (ex * S, by * S)], fill=255, width=int((9 - k * 2) * S))
            for _ in range(90):
                ox, oy = rng.gauss(0, 40), rng.gauss(0, 20)
                r = rng.uniform(9, 18)
                d.ellipse([(ex + ox - r) * S, (by + oy - r * 0.8) * S, (ex + ox + r) * S, (by + oy + r * 0.8) * S], fill=255)
    for k in range(4):
        fern(d, -10 + k * 26, H + 6, math.radians(-72 + k * 11), 0.55, 190 + k * 26, 40)
        fern(d, W + 10 - k * 26, H + 6, math.radians(-108 - k * 11), -0.55, 190 + k * 26, 40)
    near = done(m)
    rgb = paint(rgb, near, (4, 11, 8), 0.97)
    rgb += soft_rim(near, lx, ly, 0.25, 4)[..., None] * np.array([100, 120, 60.])
    rgb += noise(H, W, 0.7, 9)[..., None] * 1.5
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


HORIZON = 0.66


def sky(rng):
    Y, X = np.mgrid[0:H, 0:W]
    yy = (Y / H)[..., None]
    top, mid = np.array([4, 6, 20.]), np.array([24, 24, 62.])
    rgb = top + (mid - top) * np.clip(yy / HORIZON, 0, 1) ** 1.2
    rgb = np.broadcast_to(rgb, (H, W, 3)).copy()
    for amp, base, ph, col, wid, alpha, seed in ((40, 170, 0.0, (40, 190, 170), 40, 0.30, 1), (30, 220, 1.9, (130, 80, 210), 50, 0.24, 2)):
        cy = base + amp * np.sin(X / W * 2.2 * math.pi + ph)
        dd = (Y - cy) / wid
        band = np.where(dd > 0, np.exp(-(dd * 2.2) ** 2), np.exp(-(dd / 1.8) ** 2))
        r = noise(1, W, 2.2, seed)[0]
        r = np.clip(0.55 + 0.45 * r / np.abs(r).max() * 1.6, 0.1, 1.3)
        rgb += (band * r[None, :] * alpha)[..., None] * np.array(col, float)
    stars = np.zeros((H, W))
    for _ in range(800):
        x, y = rng.randrange(W), rng.randrange(int(H * HORIZON))
        stars[y, x] = max(stars[y, x], 0.2 + rng.random() ** 4 * 0.8)
    rgb += stars[..., None] * np.array([235, 238, 255.])
    rgb += gaussian_filter(stars, 1.2)[..., None] * np.array([120, 140, 255.]) * 2.5
    return rgb


def moonglade_art():
    rng = random.Random(5)
    rgb = sky(rng)
    Y, X = np.mgrid[0:H, 0:W]
    mcx, mcy, mr = W * 0.66, 96, 34
    r = np.hypot(X - mcx, Y - mcy)
    rgb += (np.exp(-(r / 190) ** 2) * 0.7 + np.exp(-(r / 60) ** 2) * 0.6)[..., None] * np.array([60, 72, 130.])
    disc = np.clip(mr + 0.5 - r, 0, 1)
    craters = 1 - np.clip(noise(H, W, 4, 77) * 0.07, -0.08, 0.12)
    rgb = rgb * (1 - disc[..., None]) + (np.array([228, 234, 252.]) * craters[..., None]) * disc[..., None]
    hy = int(H * HORIZON)
    m, d = canvas()
    pts = [(0, H * S)]
    for x in range(0, W + 6, 6):
        y = hy - 36 - 30 * math.sin(x / 150 + 1) - 14 * math.sin(x / 53) - 6 * abs(math.sin(x / 23))
        pts.append((x * S, y * S))
    pts.append((W * S, H * S))
    d.polygon(pts, fill=255)
    mount = done(m, 0.8)
    rgb = paint(rgb, mount, (16, 18, 42), 0.9)
    rgb += soft_rim(mount, mcx, mcy, 0.5)[..., None] * np.array([60, 80, 150.])
    m, d = canvas()
    forest_band(d, hy + 4, rng, 10, 16, 26, 50, 16)
    shore = done(m, 0.8)
    rgb = paint(rgb, shore, (10, 12, 30), 0.92)
    # the lake: the sky mirrored and darker, with a calm moon path
    lh = H - hy
    refl = rgb[hy - lh:hy][::-1].copy() * 0.42 + np.array([3, 5, 12.])
    ly = np.arange(lh)[:, None]
    bands = 0.78 + 0.22 * np.sin(ly * 0.5 + noise(lh, W, 8, 21) * 1.5)
    path = np.exp(-((X[:lh] - mcx) / (10 + ly * 0.42)) ** 2) * np.exp(-ly / 230)
    refl += (path * bands)[..., None] * np.array([150, 170, 230.]) * 0.9
    rgb[hy:] = refl
    rgb[hy:hy + 1] += np.array([30, 40, 80.])
    m, d = canvas()
    for x, h, cr, lean in ((20, 480, 110, 10), (150, 360, 80, -6), (W - 20, 480, 112, -10), (W - 150, 350, 78, 6)):
        tree(d, x, H, h, cr, rng, lean, 1.2)
    d.rectangle([0, (H - 20) * S, W * S, H * S], fill=255)
    trees = done(m)
    rgb = paint(rgb, trees, (4, 5, 14), 0.97)
    rgb += soft_rim(trees, mcx, mcy, 0.3, 4)[..., None] * np.array([80, 110, 200.])
    rgb += noise(H, W, 0.7, 9)[..., None] * 1.2
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
