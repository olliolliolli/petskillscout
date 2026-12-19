# Compare two QuestDB.lua files (data check): new / removed entries and
# changed fields. Usage: python tools/att/qdiff.py <old QuestDB.lua> <new QuestDB.lua>
import re, sys

LINE = re.compile(r'^\[(\d+)\]=\{(.*)\},?$')
FIELD = re.compile(r'(\w+)=("(?:[^"\\]|\\.)*"|\{[^{}]*\}|[^,{}]+)')

def load(path):
    d = {}
    for line in open(path, encoding="utf-8"):
        m = LINE.match(line.strip())
        if m:
            d.setdefault(int(m.group(1)), dict(FIELD.findall(m.group(2))))
    return d

old, new = load(sys.argv[1]), load(sys.argv[2])
added = sorted(k for k in new if k not in old)
removed = sorted(k for k in old if k not in new)
def name(rec): return rec.get("n", "").strip('"')
def kind(rec): return "item" if "il" in rec or "q" in rec and "g" not in rec and "l" not in rec else "quest"
print("new %d, removed %d" % (len(added), len(removed)))
for k in added:
    r = new[k]; print(" + %s %d %s l=%s i=%s" % (kind(r), k, name(r), r.get("l"), r.get("i")))
for k in removed:
    r = old[k]; print(" - %s %d %s" % (kind(r), k, name(r)))
changes = {}
for k in sorted(set(old) & set(new)):
    a, b = old[k], new[k]
    for f in sorted(set(a) | set(b)):
        if a.get(f) != b.get(f):
            changes.setdefault(f, []).append((k, a.get(f), b.get(f)))
for f, lst in sorted(changes.items()):
    print("changed %s: %d" % (f, len(lst)))
    for k, x, y in lst[:8]:
        print("   %d %s: %s -> %s" % (k, name(new[k]), x, y))
