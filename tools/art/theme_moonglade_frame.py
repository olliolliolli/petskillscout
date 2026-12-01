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


def main():
    out = sys.argv[1]
    def save(img, name):
        img.save(os.path.join(out, name + ".tga"))
    save(tile("branch_h.png"), "MoongladeBranchH")
    save(tile("branch_v.png").transpose(Image.ROTATE_90), "MoongladeBranchV")
    save(emblem("moon.png", 256), "MoongladeMoon")
    save(emblem("rune.png", 256, lo=0.9, hi=1.02), "MoongladeRune")
    save(emblem("knot.png", 128), "MoongladeKnot")
    print("ok")


if __name__ == "__main__":
    main()
