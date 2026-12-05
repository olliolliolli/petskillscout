# Lua strings with a backslash the game reads as an escape: "Interface\Icons\X"
# becomes "InterfaceIconsX" (Lua 5.1 drops the backslash), so the texture is
# simply missing in game while every mock test still passes.
# Usage (from repo root): python tools/tests/escapes.py PetSkillScout
import re, sys, glob, os

VALID = set('abfnrtv\\"\'\n[]0123456789x')
STR = re.compile(r'"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'')
bad = 0
files = glob.glob(os.path.join(sys.argv[1], "*.lua"))
for f in files:
    for n, line in enumerate(open(f, encoding="utf-8", errors="ignore"), 1):
        code = line
        # Strings first, so "--" inside a string is not taken for a comment.
        pos = 0
        for m in STR.finditer(code):
            before = code[pos:m.start()]
            if "--" in before:
                break
            pos = m.end()
            s = m.group(0)[1:-1]
            i = 0
            while i < len(s):
                if s[i] == "\\":
                    if i + 1 < len(s) and s[i + 1] not in VALID:
                        print("ERROR %s:%d bad escape \\%s in %s" % (os.path.basename(f), n, s[i + 1], m.group(0)[:60]))
                        bad += 1
                        break
                    i += 2
                else:
                    i += 1
print("escapes: %d files, %d errors" % (len(files), bad))
sys.exit(1 if bad else 0)
