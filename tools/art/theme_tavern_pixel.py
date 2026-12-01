# "WoW" theme: the pixel-art tavern (an animated GIF made with ChatGPT,
# tools/art/tavern/tavern_pixel.gif: 9 frames of 500x329).
# Usage: python -I tools/art/theme_tavern_pixel.py PetSkillScout/Textures/Theme
#   TavernFlip   the frames in a 3x3 sheet (played by a FlipBook animation,
#                drawn with NEAREST filtering so the pixels stay sharp)
#   ClassicArt   the first frame at the window size (shown before the
#                animation starts and in clients without FlipBook)
import os, sys
import numpy as np
from PIL import Image, ImageSequence

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tavern", "tavern_pixel.gif")
COLS, ROWS = 3, 3
DIM = 0.9  # a bit darker: it is the background of the window


def main():
    out = sys.argv[1]
    frames = [f.convert("RGB") for f in ImageSequence.Iterator(Image.open(SRC))]
    assert len(frames) == COLS * ROWS, len(frames)
    w, h = frames[0].size
    sheet = Image.new("RGB", (w * COLS, h * ROWS))
    for i, f in enumerate(frames):
        a = np.array(f, float) * DIM
        sheet.paste(Image.fromarray(a.astype(np.uint8)), ((i % COLS) * w, (i // COLS) * h))
    sheet.save(os.path.join(out, "TavernFlip.tga"))
    first = Image.fromarray((np.array(frames[0], float) * DIM).astype(np.uint8))
    first.resize((1100, 720), Image.NEAREST).save(os.path.join(out, "ClassicArt.tga"))
    print("ok", len(frames), "frames", w, "x", h)


if __name__ == "__main__":
    main()
