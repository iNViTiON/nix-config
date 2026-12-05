# Pastes Anim.js's keyframe tables into sprite.vert as GLSL constants, so the keyframes stay in one readable file.
# Usage: python3 anim-tables.py Anim.js sprite.vert > out.vert
import json
import re
import sys

anim = open(sys.argv[1]).read()
shader = open(sys.argv[2]).read()


def table(name):
    m = re.search(r"var " + name + r"\s*=\s*(\[.*?\]);", anim, re.S)
    if not m:
        sys.exit("anim-tables: no table " + name + " in " + sys.argv[1])
    return json.loads(m.group(1))


def glsl(name, rows):
    width = len(rows[0])
    vec = "vec%d" % width
    items = ", ".join(vec + "(" + ", ".join(repr(float(v)) for v in row) + ")" for row in rows)
    return "const int %s_N = %d;\nconst %s %s[%d] = %s[%d](%s);" % (
        name, len(rows), vec, name, len(rows), vec, len(rows), items)


tables = "\n".join([glsl("HOP", table("HOP")), glsl("JIG", table("JIG")), glsl("XS", table("X"))])
# the marker is a line of its own; the word may also appear inside comments
marker = re.compile(r"^// ANIM_TABLES$", re.M)
if len(marker.findall(shader)) != 1:
    sys.exit("anim-tables: need exactly one '// ANIM_TABLES' line in " + sys.argv[2])
sys.stdout.write(marker.sub(lambda m: tables, shader, count=1))
