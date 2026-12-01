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


def main():
    out = sys.argv[1]
    src = Image.open(SRC).convert("RGB")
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
