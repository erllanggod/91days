import sys

path = sys.argv[1]
with open(path) as f:
    lines = f.read().split("\n")

starts = [i for i, l in enumerate(lines) if l.startswith("<<<<<<< ")]
mids = [i for i, l in enumerate(lines) if l == "======="]
ends = [i for i, l in enumerate(lines) if l.startswith(">>>>>>> ")]

if not (len(starts) == len(mids) == len(ends) == 1):
    sys.exit(1)

s, m, e = starts[0], mids[0], ends[0]
ours = lines[s + 1:m]
theirs = lines[m + 1:e]

if not any("prepare_workingset_protection(pgdat, sc);" in l for l in ours):
    sys.exit(1)
if not any("mem_cgroup_calculate_protection_path(NULL, memcg);" in l for l in theirs):
    sys.exit(1)

ours = [l for l in ours if "lru_gen_age_node() called mem_cgroup_calculate_protection()" not in l]
lines[s:e + 1] = ours + theirs

with open(path, "w") as f:
    f.write("\n".join(lines))
