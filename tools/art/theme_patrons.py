# "WoW" theme tavern, second part: the room and its patrons (own art).
# Usage: python -I tools/art/theme_patrons.py PetSkillScout/Textures/Theme
#   TavernRoom       the back wall over the plank wall: a stone hearth, a mantel
#                    with bottles, an Alliance and a Horde banner, hearth light
#   TavernCounter    the bar counter across the bottom of the window
#   HearthFire       flames (two of them flicker out of step)
#   Patron<Race>     rim-lit silhouettes: Dwarf, Gnome, Human, Troll, NightElf,
#                    Orc, Tauren (behind the counter, waist up)
#   PatronArm(R)     an arm with a mug: hangs behind the counter, lifts to drink
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

S = 4  # supersampling
ALLIANCE, HORDE, ELF = (34, 52, 112), (104, 28, 22), (62, 40, 104)


def save(img, out, name):
    img.save(os.path.join(out, name + ".tga"))


def canvas(w, h):
    imgs = {k: Image.new("L", (w * S, h * S), 0) for k in ("body", "acc", "bone", "eye")}
    return imgs, {k: ImageDraw.Draw(v) for k, v in imgs.items()}


def P(*pts):
    return [(x * S, y * S) for x, y in pts]


def E(x0, y0, x1, y1):
    return [x0 * S, y0 * S, x1 * S, y1 * S]


def shade(imgs, w, h, light, accent=(0, 0, 0)):
    m = {k: np.array(v.resize((w, h), Image.LANCZOS), dtype=float) / 255 for k, v in imgs.items()}
    a = np.clip(m["body"] + m["acc"] + m["bone"], 0, 1)
    lx, ly = light
    n = math.hypot(lx, ly)
    lx, ly = lx / n, ly / n
    b = gaussian_filter(a, 1.3)
    gy, gx = np.gradient(b)
    rim = np.clip(-(gx * lx + gy * ly) * 5.5, 0, 1) * a
    soft = np.clip(-(np.gradient(gaussian_filter(a, 5))[1] * lx + np.gradient(gaussian_filter(a, 5))[0] * ly) * 9, 0, 1) * a
    yy = np.linspace(1.25, 0.8, h)[:, None]
    base = np.array([22, 14, 10.]) * yy[..., None]
    rgb = np.broadcast_to(base, (h, w, 3)).copy()
    acc = m["acc"][..., None]
    vol = (0.55 + soft * 0.9)[..., None]  # cloth: dark faction colour, rounder toward the light
    rgb = rgb * (1 - acc) + np.array(accent, float) * 0.62 * yy[..., None] * vol * acc
    bone = m["bone"][..., None]
    rgb = rgb * (1 - bone) + np.array([104, 88, 66.]) * yy[..., None] * bone
    rgb += rim[..., None] * np.array([255, 150, 62.]) + soft[..., None] * np.array([70, 36, 14.])
    rgb += m["eye"][..., None] * np.array([190, 230, 255.]) * 1.4
    alpha = np.clip(a + m["eye"], 0, 1)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha * 255]).astype(np.uint8), "RGBA")


def figure(draw, w, h, accent, light):
    imgs, d = canvas(w, h)
    draw(d)
    return shade(imgs, w, h, light, accent)


# --- the patrons (canvas 128x256 unless said; the bottom is behind the counter) ---
def human(d):
    b, a = d["body"], d["acc"]
    b.ellipse(E(28, 118, 100, 152), fill=255)
    b.polygon(P((32, 134), (96, 134), (92, 256), (36, 256)), fill=255)
    b.rectangle(E(56, 102, 72, 124), fill=255)
    b.ellipse(E(48, 72, 80, 110), fill=255)
    b.ellipse(E(45, 66, 83, 92), fill=255)  # hair
    b.polygon(P((96, 134), (108, 142), (106, 214), (94, 216)), fill=255)
    a.ellipse(E(30, 120, 98, 150), fill=255)
    a.polygon(P((36, 136), (92, 136), (90, 256), (38, 256)), fill=255)


def dwarf(d):
    b, a, bo = d["body"], d["acc"], d["bone"]
    b.ellipse(E(18, 164, 110, 206), fill=255)
    b.rectangle(E(22, 186, 106, 256), fill=255)
    b.ellipse(E(46, 132, 82, 168), fill=255)
    b.chord(E(42, 124, 86, 160), 180, 360, fill=255)  # helmet
    bo.polygon(P((44, 138), (26, 118), (30, 116), (48, 132)), fill=255)  # helmet wings
    bo.polygon(P((84, 138), (102, 118), (98, 116), (80, 132)), fill=255)
    b.polygon(P((44, 152), (84, 152), (80, 196), (64, 214), (48, 196)), fill=255)  # beard
    a.ellipse(E(20, 166, 108, 204), fill=255)
    a.rectangle(E(24, 188, 104, 256), fill=255)


def gnome(d):
    b, a, bo = d["body"], d["acc"], d["bone"]
    b.polygon(P((42, 196), (86, 196), (90, 256), (38, 256)), fill=255)
    b.ellipse(E(40, 190, 88, 210), fill=255)
    b.ellipse(E(45, 150, 83, 192), fill=255)
    for p in (((48, 160), (36, 130), (56, 152)), ((60, 152), (62, 120), (70, 152)), ((72, 154), (92, 128), (80, 160))):
        b.polygon(P(*p), fill=255)  # spiky hair
    b.polygon(P((47, 170), (28, 160), (47, 178)), fill=255)  # ears
    b.polygon(P((81, 170), (100, 160), (81, 178)), fill=255)
    a.polygon(P((44, 198), (84, 198), (88, 256), (40, 256)), fill=255)


def troll(d):
    b, a, bo = d["body"], d["acc"], d["bone"]
    b.ellipse(E(30, 90, 100, 122), fill=255)
    b.polygon(P((34, 106), (96, 106), (90, 256), (40, 256)), fill=255)
    b.rectangle(E(58, 76, 72, 100), fill=255)
    b.ellipse(E(50, 44, 82, 86), fill=255)
    b.polygon(P((56, 58), (16, 46), (56, 68)), fill=255)  # long ears
    b.polygon(P((76, 58), (116, 46), (76, 68)), fill=255)
    b.polygon(P((60, 48), (64, 10), (70, 14), (72, 48)), fill=255)  # mohawk
    bo.polygon(P((58, 76), (48, 56), (52, 54), (62, 72)), fill=255)  # tusks
    bo.polygon(P((74, 76), (84, 56), (80, 54), (70, 72)), fill=255)
    b.line(P((74, 80), (94, 84)), fill=255, width=2 * S)  # pipe
    b.rectangle(E(92, 76, 98, 86), fill=255)
    a.ellipse(E(32, 92, 98, 120), fill=255)
    a.polygon(P((38, 108), (92, 108), (88, 256), (42, 256)), fill=255)


def nightelf(d):
    b, a, e = d["body"], d["acc"], d["eye"]
    b.polygon(P((48, 46), (80, 46), (86, 132), (42, 132)), fill=255)  # long hair
    b.ellipse(E(36, 82, 92, 108), fill=255)
    b.polygon(P((40, 94), (88, 94), (80, 256), (48, 256)), fill=255)
    b.rectangle(E(58, 66, 70, 86), fill=255)
    b.ellipse(E(51, 38, 77, 72), fill=255)
    b.polygon(P((53, 52), (30, 30), (36, 32), (57, 62)), fill=255)  # long ears, swept back
    b.polygon(P((75, 52), (98, 30), (92, 32), (71, 62)), fill=255)
    e.ellipse(E(56, 54, 61, 58), fill=255)
    e.ellipse(E(67, 54, 72, 58), fill=255)
    a.ellipse(E(38, 84, 90, 106), fill=255)
    a.polygon(P((42, 96), (86, 96), (78, 256), (50, 256)), fill=255)


def orc(d):
    b, a, bo = d["body"], d["acc"], d["bone"]
    b.ellipse(E(8, 100, 120, 152), fill=255)
    b.rectangle(E(14, 128, 114, 256), fill=255)
    b.ellipse(E(56, 72, 94, 114), fill=255)  # head, low and forward
    b.polygon(P((70, 74), (80, 50), (86, 76)), fill=255)  # topknot
    bo.polygon(P((14, 112), (6, 82), (30, 106)), fill=255)  # pauldron spikes
    bo.polygon(P((114, 112), (122, 82), (98, 106)), fill=255)
    bo.polygon(P((64, 104), (60, 92), (66, 100)), fill=255)  # tusks
    bo.polygon(P((84, 104), (88, 92), (82, 100)), fill=255)
    a.ellipse(E(10, 102, 118, 150), fill=255)
    a.rectangle(E(16, 130, 112, 256), fill=255)


def tauren(d):  # canvas 176x256
    b, a, bo = d["body"], d["acc"], d["bone"]
    b.ellipse(E(8, 100, 168, 166), fill=255)
    b.rectangle(E(14, 134, 162, 256), fill=255)
    b.ellipse(E(68, 60, 108, 108), fill=255)
    b.ellipse(E(72, 88, 104, 118), fill=255)  # snout
    bo.polygon(P((70, 72), (44, 64), (26, 36), (34, 34), (48, 56), (74, 64)), fill=255)  # horns
    bo.polygon(P((106, 72), (132, 64), (150, 36), (142, 34), (128, 56), (102, 64)), fill=255)
    b.polygon(P((68, 78), (54, 76), (66, 86)), fill=255)  # ears
    b.polygon(P((108, 78), (122, 76), (110, 86)), fill=255)
    b.polygon(P((150, 120), (166, 128), (162, 196), (150, 198)), fill=255)  # arm with a mug
    b.rectangle(E(146, 172, 170, 200), fill=255)
    a.ellipse(E(10, 102, 166, 164), fill=255)
    a.rectangle(E(16, 136, 160, 256), fill=255)


def arm(flip):
    """An arm with a mug, 40x72, the shoulder at the top centre."""
    w, h = 40, 72
    imgs, d = canvas(w, h)
    b = d["body"]
    b.line(P((20, 6), (18, 36)), fill=255, width=13 * S)
    b.ellipse(E(13, 0, 27, 14), fill=255)
    b.line(P((18, 36), (22, 60)), fill=255, width=11 * S)
    b.ellipse(E(15, 56, 29, 68), fill=255)  # hand
    b.rectangle(E(25, 52, 37, 70), fill=255)  # mug
    b.arc(E(33, 55, 40, 65), 270, 90, fill=255, width=2 * S)
    img = shade(imgs, w, h, (0.4, -1))
    return img.transpose(Image.FLIP_LEFT_RIGHT) if flip else img


# --- the room -------------------------------------------------------------------
W, H = 1024, 672


def noise(h, w, s, seed):
    rng = np.random.default_rng(seed)
    n = gaussian_filter(rng.random((h, w)), s)
    return (n - n.mean()) / (n.std() + 1e-9)


def room():
    """Transparent overlay for the plank wall (ClassicArt)."""
    rgb = np.zeros((H, W, 3))
    al = np.zeros((H, W))
    Y, X = np.mgrid[0:H, 0:W]
    # the hearth: a stone chimney breast with an arched opening
    hx, top, bot = 512, 300, 560
    stone = (np.abs(X - hx) < 120) & (Y > top)
    stones = np.array([66, 54, 44.]) * (1 + noise(H, W, 1.2, 4)[..., None] * 0.1)
    rows = ((Y - top) // 26) % 2
    joint = ((Y - top) % 26 < 2) | (((X - hx + 120 + rows * 30) % 60) < 2)
    stones = stones * np.where(joint, 0.6, 1.0)[..., None]
    rgb[stone] = stones[stone]
    al[stone] = 1
    mantel = (np.abs(X - hx) < 140) & (Y > top - 6) & (Y < top + 14)
    rgb[mantel] = np.array([58, 38, 22.]) * (1 + noise(H, W, 1, 6)[mantel][..., None] * 0.1)
    rgb[(np.abs(X - hx) < 140) & (Y >= top + 12) & (Y < top + 14)] *= 0.4
    al[mantel] = 1
    opening = (np.abs(X - hx) < 70) & (Y > 420) & (((Y - 420) > 0) & (np.hypot((X - hx) / 70, (Y - 440) / 30) > 0) )
    arch = np.hypot((X - hx) / 70, np.clip(Y - 440, None, 0) / 28) <= 1
    opening = (np.abs(X - hx) < 70) & (Y > 412) & arch
    rgb[opening] = np.array([16, 8, 4.])
    # firelight inside the opening and on the stones around it
    inner = np.exp(-((X - hx) / 60.) ** 2 - ((Y - 540) / 40.) ** 2)
    rgb[opening] += inner[opening][..., None] * np.array([230, 110, 30.])
    warm = np.exp(-((X - hx) / 210.) ** 2 - ((Y - 520) / 160.) ** 2)
    rgb[stone] += warm[stone][..., None] * np.array([90, 44, 12.])
    # bottles and a candle on the mantel
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    a_img = Image.fromarray((al * 255).astype(np.uint8))
    d, da = ImageDraw.Draw(img), ImageDraw.Draw(a_img)
    for bx, bh, col in ((420, 30, (40, 70, 40)), (440, 24, (90, 40, 30)), (590, 34, (40, 50, 80)), (612, 22, (70, 60, 30))):
        d.rectangle([bx - 6, top - 6 - bh, bx + 6, top - 6], fill=col)
        d.rectangle([bx - 2, top - 14 - bh, bx + 2, top - 6 - bh], fill=col)
        d.line([bx - 3, top - 4 - bh, bx - 3, top - 10], fill=tuple(min(255, c + 70) for c in col))
        da.rectangle([bx - 6, top - 14 - bh, bx + 6, top - 6], fill=255)
    # the banners: Alliance (blue and gold) on the left, Horde (red and black) on the right
    for cx, field, trim, emb in ((235, (30, 46, 104), (196, 160, 70), "a"), (790, (120, 26, 20), (30, 22, 18), "h")):
        poly = [(cx - 54, 96), (cx + 54, 96), (cx + 54, 300), (cx, 270), (cx - 54, 300)]
        d.polygon(poly, fill=field)
        d.line(poly + [poly[0]], fill=trim, width=5)
        d.rectangle([cx - 66, 88, cx + 66, 98], fill=(60, 40, 24))
        da.polygon(poly, fill=255)
        da.rectangle([cx - 66, 88, cx + 66, 98], fill=255)
        if emb == "a":  # a shield with a crossed sword
            d.polygon([(cx - 26, 140), (cx + 26, 140), (cx + 22, 190), (cx, 214), (cx - 22, 190)], fill=trim)
            d.polygon([(cx - 18, 148), (cx + 18, 148), (cx + 15, 186), (cx, 204), (cx - 15, 186)], fill=field)
            d.line([(cx, 128), (cx, 222)], fill=trim, width=6)
            d.line([(cx - 16, 158), (cx + 16, 158)], fill=trim, width=6)
        else:  # a jagged tribal mark
            d.polygon([(cx - 30, 150), (cx - 8, 170), (cx - 14, 132), (cx, 160), (cx + 14, 132), (cx + 8, 170), (cx + 30, 150),
                       (cx + 18, 196), (cx, 222), (cx - 18, 196)], fill=trim)
    rgb = np.array(img, dtype=float)
    shadow = np.array(a_img, dtype=float) / 255
    # banners and hearth in the same warm light as the wall, darker at the edges
    light = np.exp(-((X - hx) / 380.) ** 2 - ((Y - 500) / 320.) ** 2) * 0.55 + 0.55
    rgb *= light[..., None]
    banner_cloth = noise(H, W, 3, 9)[..., None] * 0.035
    rgb *= 1 + banner_cloth
    al = shadow
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), al * 255]).astype(np.uint8), "RGBA")


def counter():
    w, h = 1024, 128
    rng = np.random.default_rng(3)
    Y, X = np.mgrid[0:h, 0:w]
    grain = gaussian_filter(rng.random((h, w)), (0.8, 40)) * 2 - 1
    rgb = np.zeros((h, w, 3)) + np.array([60, 38, 20.])
    rgb *= (1 + grain * 0.6)[..., None]
    top = Y < 14
    rgb[top] = np.array([92, 60, 32.]) * (1 + grain[top][..., None] * 0.5)
    rgb[Y < 3] *= 1.45
    rgb[(Y >= 14) & (Y < 18)] *= 0.35
    for x0 in range(0, w, 128):  # front panels
        rgb[18:, x0:x0 + 3] *= 0.4
        rgb[18:, x0 + 3:x0 + 5] *= 1.25
    rgb[40:44] *= 0.55  # iron foot rail band
    rgb[40:42] += np.array([40, 38, 36.])
    rgb *= np.clip(1.15 - Y / h * 0.6, 0.5, 1.2)[..., None]
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    a = np.ones((h, w))
    d = ImageDraw.Draw(img)
    # a few mugs and a bottle on the counter top (they stick up above it)
    full = Image.new("RGBA", (w, h + 32), (0, 0, 0, 0))
    full.paste(img, (0, 32))
    fd = ImageDraw.Draw(full)
    for mx in (150, 330, 640, 860):
        fd.rectangle([mx, 34 - 18, mx + 13, 34], fill=(120, 84, 46, 255))
        fd.rectangle([mx, 34 - 18, mx + 13, 34 - 14], fill=(236, 226, 200, 255))  # foam
        fd.arc([mx + 10, 34 - 15, mx + 18, 34 - 5], 270, 90, fill=(120, 84, 46, 255), width=2)
    fd.rectangle([520, 4, 530, 34], fill=(40, 70, 42, 255))
    fd.rectangle([523, 0, 527, 6], fill=(40, 70, 42, 255))
    return full


def flames():
    w, h = 128, 128
    yy, xx = np.mgrid[0:h, 0:w]
    a = np.zeros((h, w))
    rng = np.random.default_rng(2)
    for k in range(7):
        cx = 30 + k * 11 + rng.uniform(-4, 4)
        tall = rng.uniform(60, 108)
        wid = rng.uniform(10, 18)
        t = np.clip((h - yy) / tall, 0, 1.2)
        prof = np.exp(-((xx - cx - np.sin(yy / 9 + k) * 3 * t) / (wid * (1.05 - t))) ** 2)
        a = np.maximum(a, prof * (t <= 1) * (1 - t ** 3))
    a = gaussian_filter(a, 1.4)
    heat = np.clip(a * 1.4, 0, 1)
    rgb = np.dstack([255 * np.ones_like(heat), 70 + 180 * heat ** 1.5, 20 + 150 * heat ** 4])
    return Image.fromarray(np.dstack([rgb, np.clip(a * 1.3, 0, 1) * 255]).astype(np.uint8), "RGBA")


FIGURES = {  # name: (draw, canvas width, faction colour, light from)
    "Dwarf": (dwarf, 128, ALLIANCE, (1, -0.7)),
    "Gnome": (gnome, 128, ALLIANCE, (1, -0.7)),
    "Human": (human, 128, ALLIANCE, (1, -0.7)),
    "Troll": (troll, 128, HORDE, (1, -0.7)),
    "NightElf": (nightelf, 128, ELF, (-1, -0.7)),
    "Orc": (orc, 128, HORDE, (-1, -0.7)),
    "Tauren": (tauren, 176, HORDE, (-1, -0.7)),
}


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name, (fn, w, col, light) in FIGURES.items():
        save(figure(fn, w, 256, col, light), out, "Patron" + name)
    save(arm(False), out, "PatronArm")
    save(arm(True), out, "PatronArmR")
    save(room(), out, "TavernRoom")
    save(counter(), out, "TavernCounter")
    save(flames(), out, "HearthFire")
    print("ok")


if __name__ == "__main__":
    main()
