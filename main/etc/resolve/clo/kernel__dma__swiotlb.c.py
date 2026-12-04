import re
import sys

# ACK now passes vaddr into swiotlb_init_io_tlb_pool() instead of deriving it
# from start. Drop CLO's local "vaddr = swiotlb_phys_to_virt(start)" and give
# CLO's CONFIG_SWIOTLB_NONLINEAR caller the same vaddr it computed before
# (tlb == io_tlb_vstart == swiotlb_phys_to_virt(io_tlb_start)).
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
if [l.strip() for l in ours] != ["void *vaddr = swiotlb_phys_to_virt(start);"] or any(l.strip() for l in theirs):
    sys.exit(1)
lines[s:e + 1] = []
text = "\n".join(lines)

old = "swiotlb_init_io_tlb_pool(mem, io_tlb_start, nslabs, true, default_nareas);"
new = "swiotlb_init_io_tlb_pool(mem, io_tlb_start, tlb, nslabs, true, default_nareas);"
if text.count(old) != 1:
    sys.exit(1)
text = text.replace(old, new)

# every call must use the 6-argument ACK signature
for mt in re.finditer(r"\bswiotlb_init_io_tlb_pool\(", text):
    if text[:mt.start()].rstrip().endswith("void"):
        continue
    depth, args, j = 1, 1, mt.end()
    while depth:
        c = text[j]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
        elif c == "," and depth == 1:
            args += 1
        j += 1
    if args != 6:
        sys.exit(1)

with open(path, "w") as f:
    f.write(text)
