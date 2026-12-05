import sys

path = sys.argv[1]
with open(path) as f:
    lines = f.read().split("\n")

out, i, n = [], 0, 0
while i < len(lines):
    if not lines[i].startswith("<<<<<<< "):
        out.append(lines[i])
        i += 1
        continue
    try:
        m = lines.index("=======", i)
        e = next(j for j in range(m, len(lines)) if lines[j].startswith(">>>>>>> "))
    except (ValueError, StopIteration):
        sys.exit(1)
    ours, theirs = lines[i + 1:m], lines[m + 1:e]
    if any(
        l.startswith(("<<<<<<< ", "||||||| ", ">>>>>>> ")) or l in ("=======", "|||||||")
        for l in ours + theirs
    ):
        sys.exit(1)
    out += ours + [l for l in theirs if l not in ours]
    i, n = e + 1, n + 1

if n == 0:
    sys.exit(1)
with open(path, "w") as f:
    f.write("\n".join(out))
