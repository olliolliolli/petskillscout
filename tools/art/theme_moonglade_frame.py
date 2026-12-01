# Moonglade theme: the window's frame of twisted night elf branches.
# The pieces were made with FLUX.1-dev (+ the Warcraft key art LoRA) on a green
# screen (tools/art/moonglade/frame/*.png, prompts in f_*.txt); this keys the
# green out and makes the textures.
# Usage: python -I tools/art/theme_moonglade_frame.py PetSkillScout/Textures/Theme
#   MoongladeBranchH  a seamless horizontal tile of two twisted branches with
#                     violet leaves (512x64, repeated along the top and bottom)
#   MoongladeBranchV  the same, upright (64x512, left and right)
#   MoongladeMoon     the silver crescent with a violet gem (top left corner)
#   MoongladeRune     the glowing blue moon rune (both bottom corners)
#   MoongladeKnot     a sprig with violet leaves (top right)
#   MoongladeButton(On) a Warcraft III button plate (drawn here, not
#                     generated): dark violet glass in a bevelled silver-violet
#                     rim with cut corners; On = the active one, a gold rim.
#                     128x64, drawn as a nine-slice with 12 px margins.
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "moonglade", "frame")


def key(path, lo=1.1, hi=1.55):
    """RGBA with the green screen keyed out and the green spill removed.
    lo/hi: green over the other channels where it is solid / gone (a dark
    teal screen needs them low)."""
    a = np.asarray(Image.open(os.path.join(HERE, path)).convert("RGB"), np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # green over the other channels: the screen (dark in its corners too)
    ratio = g / (np.maximum(r, b) + 8)
    alpha = np.clip((hi - ratio) / (hi - lo), 0, 1)
    alpha = np.clip(gaussian_filter(alpha, 0.6) * 1.08, 0, 1)
    g2 = np.minimum(g, np.maximum(r, b) + 6)
    rgb = np.dstack([r, g2, b])
    return np.dstack([rgb, alpha * 255])


def bbox(rgba, pad=4):
    ys, xs = np.nonzero(rgba[..., 3] > 20)
    return max(0, xs.min() - pad), max(0, ys.min() - pad), min(rgba.shape[1], xs.max() + pad + 1), min(rgba.shape[0], ys.max() + pad + 1)


def emblem(path, size, flip=False, lo=1.1, hi=1.55):
    a = key(path, lo, hi)
    x0, y0, x1, y1 = bbox(a)
    a = a[y0:y1, x0:x1]
    h, w = a.shape[:2]
    n = max(h, w)
    sq = np.zeros((n, n, 4), np.float32)
    sq[(n - h) // 2:(n - h) // 2 + h, (n - w) // 2:(n - w) // 2 + w] = a
    img = Image.fromarray(sq.astype(np.uint8), "RGBA").resize((size, size), Image.LANCZOS)
    return img.transpose(Image.FLIP_LEFT_RIGHT) if flip else img


def tile(path, tw=512, th=64, blend=220):
    """A seamless tile: the end of the strip fades into its start."""
    a = key(path)
    ys = np.nonzero((a[..., 3] > 20).any(1))[0]
    mid = (ys.min() + ys.max()) // 2
    half = max(mid - ys.min(), ys.max() - mid) + 4
    a = a[mid - half:mid + half]
    w = a.shape[1] - blend
    t = a[:, :w].copy()
    k = (np.arange(blend, dtype=np.float32) / blend)[None, :, None]
    t[:, :blend] = a[:, w:w + blend] * (1 - k) + a[:, :blend] * k
    t[..., :3] *= np.array([0.74, 0.7, 0.8])  # darker night wood
    return Image.fromarray(np.clip(t, 0, 255).astype(np.uint8), "RGBA").resize((tw, th), Image.LANCZOS)


def plate(rim_hi, rim_lo, top, bottom, glow):
    w, h, cut = 128, 64, 5
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # distance inside the plate with its corners cut at 45 degrees
    d = np.minimum.reduce([xx, yy, w - 1 - xx, h - 1 - yy,
                           (xx + yy - cut) / 1.414, (w - 1 - xx + yy - cut) / 1.414,
                           (xx + h - 1 - yy - cut) / 1.414, (w - 1 - xx + h - 1 - yy - cut) / 1.414])
    alpha = np.clip(d + 1, 0, 1)
    t = (yy / (h - 1))[..., None]
    fill = np.array(top) * (1 - t) + np.array(bottom) * t
    rim = np.array(rim_hi) * (1 - t) + np.array(rim_lo) * t
    rgb = fill.copy()
    inner = np.clip(1 - np.abs(d - 4.5) / 1.2, 0, 1)[..., None]  # a thin glow line inside
    rgb = rgb * (1 - inner * 0.6) + np.array(glow) * inner * 0.6
    ring = ((d >= 1) & (d < 3.5))[..., None]
    rgb = np.where(ring, rim, rgb)
    edge = (d < 1)[..., None]
    rgb = np.where(edge, np.array([12, 6, 24]), rgb)
    a = np.where(d < 3.5, alpha, 0.93 * alpha)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a * 255]).astype(np.uint8), "RGBA")


def main():
    out = sys.argv[1]
    def save(img, name):
        img.save(os.path.join(out, name + ".tga"))
    save(tile("branch_h.png"), "MoongladeBranchH")
    save(tile("branch_v.png").transpose(Image.ROTATE_90), "MoongladeBranchV")
    save(emblem("moon.png", 256), "MoongladeMoon")
    save(emblem("rune.png", 256, lo=0.9, hi=1.02), "MoongladeRune")
    save(emblem("knot.png", 128), "MoongladeKnot")
    save(plate((206, 196, 240), (104, 90, 160), (54, 36, 94), (20, 13, 42), (150, 100, 235)), "MoongladeButton")
    save(plate((255, 220, 130), (170, 118, 40), (78, 48, 132), (30, 18, 60), (255, 200, 110)), "MoongladeButtonOn")
    print("ok")


if __name__ == "__main__":
    main()
