import sys

# ACK dropped the per-device virtqueue list (lock + virtqueues) for
# virtio_device_for_each_vq() and added wake_irq_enabled; CLO adds mem_pool.
# The rest of the file already auto-merged to the list-free ACK code.
path = sys.argv[1]
with open(path) as f:
    lines = f.read().split("\n")

starts = [i for i, l in enumerate(lines) if l.startswith("<<<<<<< ")]
mids = [i for i, l in enumerate(lines) if l == "======="]
ends = [i for i, l in enumerate(lines) if l.startswith(">>>>>>> ")]
if not (len(starts) == len(mids) == len(ends) == 1):
    sys.exit(1)

s, m, e = starts[0], mids[0], ends[0]
ours, theirs = lines[s + 1:m], lines[m + 1:e]
if not any("struct list_head virtqueues;" in l for l in ours):
    sys.exit(1)
if not any("bool wake_irq_enabled;" in l for l in theirs):
    sys.exit(1)

drop = ("a list of queues so we can dispatch IRQs", "spinlock_t lock;", "struct list_head virtqueues;")
ours = [l for l in ours if not any(d in l for d in drop)]
lines[s:e + 1] = ours + theirs
text = "\n".join(lines)

for stale in ("vm_dev->lock", "vm_dev->virtqueues", "virtio_mmio_vq_info", "info->vq", "info->node"):
    if stale in text:
        sys.exit(1)

with open(path, "w") as f:
    f.write(text)
