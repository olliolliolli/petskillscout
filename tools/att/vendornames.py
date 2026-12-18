# Ammo vendors in PetSkillScout/LearnedData.lua come from players' own visits:
# their names are in that player's client language (report 21: Russian names
# for a Swedish player). ATT's Forever files name every NPC in English in a
# comment ("n(1285, {	-- Thurman Mullby <Bowyer>"): such vendors get the
# English name and l = "enUS"; the others keep what they have.
# Usage (from the repo root, after tools/learned.lua):
#   python -I tools/att/vendornames.py ../att-src/.contrib/.db PetSkillScout/LearnedData.lua
import os, re, sys

db, path = sys.argv[1], sys.argv[2]
NODE = re.compile(r'n\((\d+),\s*\{\s*--\s*(.+?)\s*$')
names = {}
for root, _, files in os.walk(os.path.join(db, 'forever')):
    for f in files:
        if not f.endswith('.lua'):
            continue
        for line in open(os.path.join(root, f), encoding='utf-8', errors='ignore'):
            m = NODE.search(line)
            if m:
                name = re.sub(r'\s*<.*$', '', m.group(2)).strip()
                if name and int(m.group(1)) not in names:
                    names[int(m.group(1))] = name

s = open(path, encoding='utf-8').read()
i = s.index('\nvendors = {')
j = s.index('\n},', i)
block = s[i:j]
LINE = re.compile(r'^(  \[(\d+)\] = \{)n = ("(?:[^"\\]|\\.)*"), (.*?)(, l = "[^"]*")?\},$', re.M)
fixed = 0
def sub(m):
    global fixed
    npc = int(m.group(2))
    en = names.get(npc)
    if not en:
        return m.group(0)
    fixed += 1
    q = '"' + en.replace('\\', '\\\\').replace('"', '\\"') + '"'
    return '%sn = %s, %s, l = "enUS"},' % (m.group(1), q, m.group(4))
block2 = LINE.sub(sub, block)
open(path, 'w', encoding='utf-8', newline='').write(s[:i] + block2 + s[j:])
total = len(LINE.findall(block))
print('vendors %d, English names from ATT %d' % (total, fixed))
