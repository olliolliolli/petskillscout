# Keep only WoW Forever items in the gear data: every item of GearData.lua /
# CraftData.lua must be named somewhere in the ATT Forever database (drops,
# quests, vendors, crafts). Classic items that Forever replaced or never had
# (the old T0.5 pieces, some PvP gear) are removed.
# Usage: python -I tools/att/gearforever.py <att-src> PetSkillScout/GearData.lua [PetSkillScout/CraftData.lua ...]
import glob, os, re, sys


def forever_items(att):
    ids = set()
    root = os.path.join(att, ".contrib", ".db", "forever")
    for f in glob.glob(os.path.join(root, "**", "*.lua"), recursive=True):
        if os.sep + ".config" + os.sep in f:
            continue
        s = open(f, encoding="utf-8", errors="ignore").read()
        ids.update(int(x) for x in re.findall(r"\bi\(\s*(\d+)", s))
        ids.update(int(x) for x in re.findall(r"itemID\s*=\s*(\d+)", s))
    return ids


def main():
    att, files = sys.argv[1], sys.argv[2:]
    ids = forever_items(att)
    print("ATT Forever items:", len(ids))
    line = re.compile(r'^\s*\{id=(\d+),n="((?:[^"\\]|\\.)*)"')
    for path in files:
        out, removed = [], []
        for l in open(path, encoding="utf-8"):
            m = line.match(l)
            if m and int(m.group(1)) not in ids:
                removed.append("%s %s" % (m.group(1), m.group(2)))
                continue
            out.append(l)
        open(path, "w", encoding="utf-8", newline="").write("".join(out))
        print("%s: removed %d" % (os.path.basename(path), len(removed)))
        for r in removed:
            print("  -", r)


if __name__ == "__main__":
    main()
