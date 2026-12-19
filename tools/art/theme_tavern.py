# "WoW" theme: the small lights over the tavern painting (the painting itself
# and the hearth's flames come from theme_tavern_art.py).
# Usage: python -I tools/art/theme_tavern.py PetSkillScout/Textures/Theme
#   LanternGlow  a warm light (the candles and the hearth, flickering)
#   Mote         a spark of the hearth, a speck of dust in the light
import os, sys
import numpy as np
from PIL import Image


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


def glow(n, col, power=1.6):
    yy, xx = np.mgrid[0:n, 0:n] - n / 2 + 0.5
    r = np.hypot(xx, yy) / (n / 2)
    a = np.clip(1 - r, 0, 1) ** power
    rgb = np.dstack([np.full((n, n), c, float) for c in col])
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    save(glow(128, (255, 170, 80)), out, "LanternGlow")
    save(glow(16, (255, 220, 160), 1.2), out, "Mote")
    print("ok")


if __name__ == "__main__":
    main()
