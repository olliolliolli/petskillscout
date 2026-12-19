# Moonglade theme (night elves, Warcraft III style): the painting
# tools/art/moonglade/moonglade_art.png (1672x941) and its waterfalls.
# Usage: python -I tools/art/theme_moonglade_art.py PetSkillScout/Textures/Theme
#   MoongladeArt    the painting cropped to the window (1100x720)
#   MoongladeFalls  8 frames (2x4 sheet, 512x256 each) of the waterfalls of
#                   the painting flowing down: bright streaks scroll down the
#                   painted water (seamless loop); alpha = only the water,
#                   so the rocks and the trees stay still. Played by a
#                   FlipBook over FALLS (window pixels).
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "moonglade", "moonglade_art.png")
CROP = (150, 0, 1588, 941)  # 1438x941 = the window's 1100x720
W, H = 1100, 720
DIM = 0.95
# the area of the waterfalls (UI.lua MOON_FALLS must match) and each fall in it
FALLS = (220, 430, 850, 660)
WATER = [(232, 485, 300, 574), (486, 452, 534, 534), (450, 535, 500, 630), (758, 436, 842, 606),
         (688, 604, 782, 654), (405, 465, 440, 502)]
FRAMES, COLS, FW, FH = 8, 2, 512, 256


def falls(src):
    kx = (CROP[2] - CROP[0]) / W
    ky = (CROP[3] - CROP[1]) / H
    box = (CROP[0] + FALLS[0] * kx, CROP[1] + FALLS[1] * ky, CROP[0] + FALLS[2] * kx, CROP[1] + FALLS[3] * ky)
    reg = np.asarray(src.crop(tuple(round(v) for v in box)).resize((FW, FH), Image.LANCZOS), np.float32) / 255 * DIM
    sx, sy = FW / (FALLS[2] - FALLS[0]), FH / (FALLS[3] - FALLS[1])
    rect = np.zeros((FH, FW), np.float32)
    for x0, y0, x1, y1 in WATER:
        rect[round((y0 - FALLS[1]) * sy):round((y1 - FALLS[1]) * sy), round((x0 - FALLS[0]) * sx):round((x1 - FALLS[0]) * sx)] = 1
    rect = gaussian_filter(rect, 2)
    lum = reg.mean(2)
    water = np.clip((lum - 0.22) / 0.2, 0, 1) * np.clip((reg[..., 2] - reg[..., 0]) * 4 + 0.3, 0, 1)
    mask = gaussian_filter(water * rect, 1.2)
    # streaks: long in y, thin in x, they come round after `period` pixels
    period = 128
    rng = np.random.default_rng(11)
    n = gaussian_filter(rng.standard_normal((period, FW)), (7, 1.3), mode="wrap")
    n = (n - n.min()) / (n.max() - n.min())
    yy, xx = np.mgrid[0:FH, 0:FW].astype(np.float32)
    out = []
    for f in range(FRAMES):
        ys = (yy - f / FRAMES * period) % period
        s = map_coordinates(n, [ys, xx], order=1, mode="wrap")
        dy = (s - 0.5) * 2.5
        base = np.stack([map_coordinates(reg[..., c], [yy + dy, xx], order=1, mode="nearest") for c in range(3)], 2)
        frame = base * (0.78 + 0.45 * s[..., None]) + np.clip(s - 0.62, 0, 1)[..., None] * np.array([0.5, 0.6, 0.7])
        rgba = np.dstack([np.clip(frame, 0, 1), mask]) * 255
        out.append(Image.fromarray(rgba.astype(np.uint8), "RGBA"))
    return out


def main():
    out = sys.argv[1]
    src = Image.open(SRC).convert("RGB")
    art = src.crop(CROP).resize((W, H), Image.LANCZOS)
    art = Image.fromarray((np.asarray(art, np.float32) * DIM).astype(np.uint8))
    art.save(os.path.join(out, "MoongladeArt.tga"))
    rows = FRAMES // COLS
    sheet = Image.new("RGBA", (FW * COLS, FH * rows), (0, 0, 0, 0))
    for i, fr in enumerate(falls(src)):
        sheet.paste(fr, ((i % COLS) * FW, (i // COLS) * FH))
    sheet.save(os.path.join(out, "MoongladeFalls.tga"))
    print("ok")


if __name__ == "__main__":
    main()
