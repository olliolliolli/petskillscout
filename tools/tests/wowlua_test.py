"""WOWLUA (2026-12-13): wowlua-ls (TradeSkillMaster, WoW-aware Lua checker: Forever API, secret values, unbalanced
assignments ...) over the addon. Known warnings are in wowlua_baseline.txt (rule|file|message, no line numbers);
a new one is a !!.   python -I wowlua_test.py [addon dir] [--update]   (--update rewrites the baseline)"""
import sys, os, re, subprocess, collections
sys.stdout.reconfigure(encoding='utf-8')
EXE = r'C:\Users\extaz\tools\wowlua-ls\wowlua_ls.exe'
args = [a for a in sys.argv[1:] if not a.startswith('--')]
A = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'PetSkillScout')
BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'wowlua_baseline.txt')
for a in sys.argv[1:]:
    if a.startswith('--base='): BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), a[7:])
if not os.path.exists(EXE):
    print('WOWLUA: wowlua_ls.exe not installed - skipped'); sys.exit(0)
out = subprocess.run([EXE, 'check', A], capture_output=True, text=True, encoding='utf-8', errors='replace').stdout
rx = re.compile(r'^(\S+?):(\d+):\d+: warning\[([\w-]+)\] (.*)$')
cur = collections.Counter()
where = {}
for l in out.splitlines():
    m = rx.match(l.strip())
    if m:
        k = '%s|%s|%s' % (m.group(3), m.group(1), m.group(4))
        cur[k] += 1; where.setdefault(k, []).append(m.group(2))
if '--update' in sys.argv:
    with open(BASE, 'w', encoding='utf-8') as f:
        for k in sorted(cur): f.write('%d\t%s\n' % (cur[k], k))
    print('WOWLUA: baseline written, %d warnings' % sum(cur.values())); sys.exit(0)
base = collections.Counter()
if os.path.exists(BASE):
    for l in open(BASE, encoding='utf-8'):
        if '\t' in l:
            n, k = l.rstrip('\n').split('\t', 1); base[k] = int(n)
bad = 0
for k in sorted(cur):
    if cur[k] > base.get(k, 0):
        print('!! WOWLUA new: %s (lines %s)' % (k, ','.join(where[k]))); bad += 1
gone = sum(1 for k in base if cur.get(k, 0) < base[k])
print('WOWLUA: %d bad (%d warnings, %d known fixed - run --update)' % (bad, sum(cur.values()), gone))
