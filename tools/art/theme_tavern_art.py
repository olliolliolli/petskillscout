# "WoW" theme: the tavern painting (tools/art/tavern/tavern_art.jpg, 3840x2160)
# with its own fire brought to life.
# Usage: python -I tools/art/theme_tavern_art.py PetSkillScout/Textures/Theme
#   ClassicArt   the painting cropped to the window (1100x720), a bit darker;
#                the crop leaves out the wallpaper site's mark in the corner
#   TavernFire   16 frames (4x4 sheet, 256x256 each) of the hearth's flames:
#                the painted flames themselves, waving upwards (a scrolling
#                noise displacement, seamless loop), alpha = where the fire is,
#                so the stones and the grate stay still. Played by a FlipBook.
import os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import map_coordinates, gaussian_filter

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "tavern", "tavern_art.jpg")
CROP = (480, 0, 3720, 2120)  # 3240x2120 = the window's 1100x720
W, H = 1100, 720
DIM = 0.9
# the hearth's opening in window pixels (UI.lua TAVERN_FIRE must match)
FIRE = (960, 335, 1090, 505)
FRAMES, COLS, FS = 16, 4, 256


def fire_frames(src):
    k = (CROP[2] - CROP[0]) / W
    box = tuple(round(CROP[i % 2] + v * k) for i, v in enumerate(FIRE))
    reg = np.asarray(src.crop(box).resize((FS, FS), Image.LANCZOS), np.float32) / 255 * DIM
    # alpha: the bright parts inside the flames' area (the lit stones around
    # and the dark grate bars stay still)
    yy, xx = np.mgrid[0:FS, 0:FS].astype(np.float32)
    blob = np.clip(1.6 - np.hypot((xx - 160) / 100, (yy - 150) / 118) * 1.6, 0, 1)
    lum = reg.mean(2)
    mask = gaussian_filter(np.clip((lum - 0.38) / 0.22, 0, 1) * blob, 2)
    # the waving grows towards the top, the grate (bottom) barely moves
    grow = np.clip(1.15 - yy / FS, 0, 1) ** 1.3
    rng = np.random.default_rng(5)
    period = FS * 2
    n1 = gaussian_filter(rng.standard_normal((period, FS)), (9, 7), mode="wrap")
    n2 = gaussian_filter(rng.standard_normal((period, FS)), (12, 9), mode="wrap")
    n1 /= np.abs(n1).max(); n2 /= np.abs(n2).max()
    out = []
    for f in range(FRAMES):
        off = f / FRAMES * period  # the noise flows up and comes round again
        ys = (yy + off) % period
        dx = map_coordinates(n1, [ys, xx], order=1, mode="wrap") * 11 * grow
        dy = map_coordinates(n2, [ys, xx], order=1, mode="wrap") * 7 * grow + 3 * grow
        frame = np.stack([map_coordinates(reg[..., c], [yy + dy, xx + dx], order=1, mode="nearest")
                          for c in range(3)], 2)
        t = f / FRAMES * 2 * np.pi
        frame *= 1 + 0.06 * np.sin(2 * t) + 0.04 * np.sin(5 * t + 1)
        rgba = np.dstack([np.clip(frame, 0, 1), mask]) * 255
        out.append(Image.fromarray(rgba.astype(np.uint8), "RGBA"))
    return out


def fix_label(src):
    """The map on the table says a made-up "WORLD WARROTH": the inside of its
    cartouche is painted over with the parchment around it, and AZEROTH is
    written there between two thin ink rules."""
    from PIL import ImageDraw, ImageFont
    a = np.asarray(src, np.float32).copy()
    x0, y0, x1, y1 = 1880, 1985, 2150, 2112
    bx0, by0, bx1, by1 = 1904, 2002, 2114, 2097  # the old text
    reg = a[y0:y1, x0:x1]
    box = np.zeros(reg.shape[:2], np.float32)
    box[by0 - y0:by1 - y0, bx0 - x0:bx1 - x0] = 1
    m = np.clip(gaussian_filter(box, 1.5) * 2, 0, 1)
    # the parchment: the light pixels inside, smoothed over the ink
    lum = reg.mean(2)
    paper = (lum > np.percentile(lum[box > 0], 55)).astype(np.float32) * np.clip(gaussian_filter(box, 3) * 3, 0, 1)
    mean = reg[(paper > 0.5)].mean(0)  # where no paper is near (the corners)
    wsum = gaussian_filter(paper, 9) + 0.02
    fill = np.stack([(gaussian_filter(reg[..., c] * paper, 9) + 0.02 * mean[c]) / wsum for c in range(3)], 2)
    grain = gaussian_filter(np.random.default_rng(3).standard_normal(box.shape), 1.2)[..., None] * 6
    reg = reg * (1 - m[..., None]) + (fill + grain) * m[..., None]
    ink = Image.new("L", (x1 - x0, y1 - y0), 0)
    d = ImageDraw.Draw(ink)
    for y in (2011, 2067):
        d.line([(bx0 + 6 - x0, y - y0), (bx1 - 6 - x0, y - y0)], fill=150, width=2)
    font = ImageFont.truetype("C:/Windows/Fonts/georgiab.ttf", 36)
    w = d.textlength("AZEROTH", font=font)
    l, t, r, b = d.textbbox((0, 0), "AZEROTH", font=font)
    d.text(((bx0 + bx1) / 2 - x0 - w / 2, (2011 + 2067) / 2 - y0 - (t + b) / 2), "AZEROTH", fill=235, font=font)
    t = np.asarray(ink.filter(ImageFilter.GaussianBlur(0.6)), np.float32)[..., None] / 255 * 0.9
    reg = reg * (1 - t) + np.array([70, 40, 20], np.float32) * t
    a[y0:y1, x0:x1] = reg
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def main():
    out = sys.argv[1]
    src = fix_label(Image.open(SRC).convert("RGB"))
    art = src.crop(CROP).resize((W, H), Image.LANCZOS)
    art = Image.fromarray((np.asarray(art, np.float32) * DIM).astype(np.uint8))
    art.save(os.path.join(out, "ClassicArt.tga"))
    rows = FRAMES // COLS
    sheet = Image.new("RGBA", (FS * COLS, FS * rows), (0, 0, 0, 0))
    for i, fr in enumerate(fire_frames(src)):
        sheet.paste(fr, ((i % COLS) * FS, (i // COLS) * FS))
    sheet.save(os.path.join(out, "TavernFire.tga"))
    if len(sys.argv) > 2:  # a preview GIF of the hearth over the painting
        frames = []
        for fr in fire_frames(src):
            a = art.copy()
            a.paste(fr.resize((FIRE[2] - FIRE[0], FIRE[3] - FIRE[1]), Image.LANCZOS), FIRE[:2],
                    fr.resize((FIRE[2] - FIRE[0], FIRE[3] - FIRE[1]), Image.LANCZOS))
            frames.append(a.crop((860, 250, 1100, 560)).resize((480, 620)))
        frames[0].save(sys.argv[2], save_all=True, append_images=frames[1:], duration=70, loop=0)
    print("ok")


if __name__ == "__main__":
    main()
