#!/usr/bin/env python3
import argparse
import os
import sys

def main():
    ap = argparse.ArgumentParser(description="Gate Layer 5: Duplicate export verifier")
    ap.add_argument("symvers")
    ap.add_argument("kmi_ref", nargs="+")
    a = ap.parse_args()

    try:
        ours = set()
        with open(a.symvers, "r", encoding="utf-8", errors="replace") as f:
            for ln in f:
                s = ln.strip()
                if not s:
                    continue
                parts = s.split("\t")
                if len(parts) < 4:
                    parts = s.split()
                if len(parts) >= 4 and parts[2] == "vmlinux":
                    ours.add(parts[1])
    except OSError as e:
        sys.stderr.write(f"FAIL [dup_export_check]: {e}\n")
        return 2
    mods = {}
    for ref in a.kmi_ref:
        p = os.path.join(ref, "exports.tsv")
        if not os.path.isfile(p):
            sys.stderr.write(f"FAIL [dup_export_check]: missing {p}\n")
            return 2
        with open(p, "r", encoding="utf-8") as f:
            for ln in f:
                cols = ln.rstrip("\n").split("\t")
                if len(cols) >= 3:
                    mods.setdefault(cols[1], set()).add(cols[2])
    if not ours or not mods:
        sys.stderr.write(
            f"FAIL [dup_export_check]: vacuous (vmlinux exports {len(ours)}, module exports {len(mods)})\n"
        )
        return 2
    dup = sorted(s for s in mods if s in ours)
    if dup:
        sys.stderr.write(
            f"FAIL [dup_export_check]: {len(dup)} names exported by vmlinux AND a stock module "
            f"(the module is refused with -ENOEXEC):\n"
        )
        for s in dup[:40]:
            sys.stderr.write(
                f"  DUPLICATE {s}  (also exported by {', '.join(sorted(mods[s]))})\n"
            )
        return 1
    print(
        f"PASS [dup_export_check]: vmlinux exports {len(ours)}, stock module exports {len(mods)}, 0 duplicates"
    )
    return 0

if __name__ == "__main__":
    sys.exit(main())
