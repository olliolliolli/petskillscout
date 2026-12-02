# Keep only WoW Forever items in the gear data: every item of GearData.lua /
# CraftData.lua must be named somewhere in the ATT Forever database (drops,
# quests, vendors, crafts). Classic items that Forever replaced or never had
# (the old T0.5 pieces, some PvP gear) are removed.
# Items found only inside blocks ATT comments out as "not in Forever yet"
# (the Naxxramas patch content of Eastern Plaguelands) are kept but marked
# nf=true: the Gear tab hides them; the mark goes away by itself once ATT
# brings the content back.
# Usage: python -I tools/att/gearforever.py <att-src> PetSkillScout/GearData.lua [PetSkillScout/CraftData.lua ...]
import glob, os, re, sys

NOT_YET = re.compile(r"--\[(=*)\[[^\n]*not in Forever yet.*?\]\1\]", re.S)


def forever_items(att):
    """(every item named in ATT Forever, the ones named outside "not in Forever yet" blocks)"""
    ids, live = set(), set()
    root = os.path.join(att, ".contrib", ".db", "forever")
    for f in glob.glob(os.path.join(root, "**", "*.lua"), recursive=True):
        if os.sep + ".config" + os.sep in f:
            continue
        s = open(f, encoding="utf-8", errors="ignore").read()
        for t, out in ((s, ids), (NOT_YET.sub("", s), live)):
            out.update(int(x) for x in re.findall(r"\bi\(\s*(\d+)", t))
            out.update(int(x) for x in re.findall(r"itemID\s*=\s*(\d+)", t))
    return ids, live


def main():
    att, files = sys.argv[1], sys.argv[2:]
    ids, live = forever_items(att)
    print("ATT Forever items:", len(ids), "- not in Forever yet:", len(ids - live))
    line = re.compile(r'^\s*\{id=(\d+),n="((?:[^"\\]|\\.)*)"')
    for path in files:
        out, removed, marked = [], [], []
        for l in open(path, encoding="utf-8"):
            m = line.match(l)
            if m and int(m.group(1)) not in ids:
                removed.append("%s %s" % (m.group(1), m.group(2)))
                continue
            if m:
                l = l.replace(",nf=true", "")
                if int(m.group(1)) not in live:
                    l = l.replace(m.group(0), m.group(0) + ",nf=true", 1)
                    marked.append("%s %s" % (m.group(1), m.group(2)))
            out.append(l)
        open(path, "w", encoding="utf-8", newline="").write("".join(out))
        print("%s: removed %d, not in Forever yet %d" % (os.path.basename(path), len(removed), len(marked)))
        for r in removed:
            print("  -", r)
        for r in marked:
            print("  nf", r)


if __name__ == "__main__":
    main()
