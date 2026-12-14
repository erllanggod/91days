import sys

path = sys.argv[1]
with open(path) as f:
    lines = f.read().split("\n")

starts = [i for i, l in enumerate(lines) if l.startswith("<<<<<<< ")]
mids = [i for i, l in enumerate(lines) if l == "======="]
ends = [i for i, l in enumerate(lines) if l.startswith(">>>>>>> ")]
if not starts or not (len(starts) == len(mids) == len(ends)):
    sys.exit(1)

for s, m, e in reversed(list(zip(starts, mids, ends))):
    ours, theirs = lines[s + 1:m], lines[m + 1:e]
    if (
        any("dma_sync_single_for_cpu(GET_MEM_PDEV_DEV, buf->addr," in l for l in ours)
        and len(theirs) == 1
        and "dma_sync_single_for_cpu(priv->device, buf->addr," in theirs[0]
    ):
        lines[s:e + 1] = [theirs[0].replace("priv->device", "GET_MEM_PDEV_DEV")]
    else:
        sys.exit(1)

with open(path, "w") as f:
    f.write("\n".join(lines))
