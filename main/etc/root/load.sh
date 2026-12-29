#!/usr/bin/env bash
set -euo pipefail

CMD="${1:?usage: main/etc/root/load.sh apply|required|makevars|probes|label|components|susfs-version <root> [kernel_dir]}"
ROOT="${2:?root name}"
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
HERE="$PROJ/main/etc/root"
WORK="${ROOT_WORK:-$PROJ/.build/root}"

[[ -f "$HERE/ksu/$ROOT/$ROOT.sh" ]] || { echo "unknown root '$ROOT' (no $HERE/ksu/$ROOT/$ROOT.sh)" >&2; exit 1; }
REQUIRED=(); PROBES=(); ROOT_MAKEVARS=(); ROOT_EXTRAS=(); ROOT_COMMITS=(); ROOT_KBUILD_APPEND=(); ROOT_ORIGIN_REFS=(); ROOT_LOCAL_REFS=(); ROOT_TAGS_REPO=""; ROOT_MIRROR_REPO=""
root_dynamic_makevars() { :; }
root_post_apply() { :; }
source "$HERE/susfs/susfs.sh"
source "$HERE/ksu/$ROOT/$ROOT.sh"

CHECKPOINT="$PROJ/main/config/checkpoint.json"
good_of() { jq -r --arg k "$1" '.[$k].good // empty' "$CHECKPOINT"; }
pin_of() { local v="PIN_${1^^}"; echo "${!v:-$(good_of "$1")}"; }
ROOT_REF="$(pin_of "$ROOT")"
SUSFS_REF="$(pin_of "$SUSFS_KEY")"

fetch_pin() {
  local url="$1" ref="$2" dir="$3" depth="$4" fallback="${5:-}"
  if [[ -d "$dir/.git" && "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" == "$ref" ]]; then
    git -C "$dir" checkout -q -f --detach "$ref"
    git -C "$dir" clean -ffdq
    return 0
  fi
  local ok=0 attempt
  if [[ -n "$fallback" ]]; then
    for attempt in 1 2 3; do
      rm -rf "$dir"; mkdir -p "$dir"
      git -C "$dir" init -q
      if [[ "$depth" == shallow ]]; then
        if timeout 180 git -C "$dir" fetch -q -f --depth=1 "$fallback" "$ref" 2>/dev/null; then ok=1; break; fi
      else
        if timeout 180 git -C "$dir" fetch -q -f --filter=blob:none --tags "$fallback" "$ref" 2>/dev/null; then ok=1; break; fi
      fi
      [[ "$attempt" -lt 3 ]] && sleep 2
    done
    if [[ "$ok" != 1 ]]; then
      echo "   $ref not in mirror $fallback yet, seeding from mirror and delta-fetching $url" >&2
      for attempt in 1 2 3; do
        rm -rf "$dir"; mkdir -p "$dir"
        git -C "$dir" init -q
        timeout 180 git -C "$dir" fetch -q -f --tags "$fallback" "+refs/heads/*:refs/remotes/mirror/*" 2>/dev/null || true
        if timeout 300 git -c http.version=HTTP/1.1 -c http.lowSpeedLimit=1024 -c http.lowSpeedTime=30 -C "$dir" fetch -q -f --tags "$url" "$ref"; then
          ok=1; break
        fi
        [[ "$attempt" -lt 3 ]] && sleep 5
      done
    fi
  else
    for attempt in 1 2 3; do
      rm -rf "$dir"; mkdir -p "$dir"
      git -C "$dir" init -q
      git -C "$dir" remote add origin "$url"
      if [[ "$depth" == shallow ]]; then
        if timeout 180 git -C "$dir" fetch -q --depth=1 origin "$ref"; then ok=1; break; fi
      else
        if timeout 180 git -C "$dir" fetch -q --filter=blob:none --tags origin "$ref"; then ok=1; break; fi
      fi
      [[ "$attempt" -lt 3 ]] && sleep 3
    done
  fi
  [[ "$ok" == 1 ]] || { echo "failed to fetch $ref from ${fallback:+$fallback or }$url" >&2; exit 1; }
  git -C "$dir" checkout -q FETCH_HEAD
  [[ "$(git -C "$dir" rev-parse HEAD)" == "$ref" ]] || { echo "pin mismatch for $ref" >&2; exit 1; }
}

case "$CMD" in
  apply)
    KSRC="${3:?kernel dir}"
    [[ -n "$ROOT_REF" && -n "$SUSFS_REF" ]] || { echo "no pin for '$ROOT' / '$SUSFS_KEY' in $CHECKPOINT" >&2; exit 1; }
    fetch_pin "$SUSFS_REPO" "$SUSFS_REF" "$WORK/susfs" shallow
    patch="$HERE/susfs/$SUSFS_PATCH.patch"
    if ! git -C "$KSRC" apply --check "$patch" 2>/dev/null; then
      adapted="$WORK/$SUSFS_PATCH.adapted.patch"
      python3 - "$patch" "$adapted" <<'PY'
import sys
txt = open(sys.argv[1]).read()
txt = txt.replace(
    " \tmnt->mnt.mnt_flags &= ~(MNT_WRITE_HOLD|MNT_MARKED|MNT_INTERNAL|MNT_UMOUNT);\n",
    " \tmnt->mnt.mnt_flags &= ~(MNT_WRITE_HOLD|MNT_MARKED|MNT_INTERNAL);\n",
)
txt = txt.replace(
    " \t\t\t\t  STATX_ATTR_DAX |\n \t\t\t\t  STATX_ATTR_VERITY);\n",
    " \tstat->attributes_mask |= (STATX_ATTR_AUTOMOUNT |\n \t\t\t\t  STATX_ATTR_DAX);\n",
)
open(sys.argv[2], "w").write(txt)
PY
      git -C "$KSRC" apply --check "$adapted" 2>/dev/null || { echo "susfs: $SUSFS_PATCH.patch does not apply cleanly" >&2; exit 1; }
      patch="$adapted"
    fi
    git -C "$KSRC" apply --whitespace=nowarn "$patch"
    SUSFS_VERSION="$(sed -nE 's/^#define SUSFS_VERSION +"([^"]+)".*/\1/p' "$WORK/susfs/kernel_patches/include/linux/susfs.h" | head -1)"
    echo "${SUSFS_VERSION:-unknown}" > "$WORK/susfs-version"
    echo "   applied $SUSFS_PATCH.patch (SUSFS ${SUSFS_VERSION:-unknown} @ ${SUSFS_REF:0:8})"
    for f in "${SUSFS_FILES[@]}"; do
      cp "$WORK/susfs/kernel_patches/$f" "$KSRC/$f"
    done
    echo "   copied ${#SUSFS_FILES[@]} SUSFS source files"
    python3 - "$patch" "$KSRC/fs/susfs.c" "$KSRC/security/selinux/ss/services.c" "$KSRC/fs/namespace.c" <<'PY'
import os, re, sys

patch_text = open(sys.argv[1]).read()
type_kw = {"void","char","short","int","long","signed","unsigned","bool","u8","u16","u32","u64","s8","s16","s32","s64","size_t","ssize_t","dev_t","uid_t","gid_t","umode_t","gfp_t","loff_t","pgoff_t","sector_t","*"}

def norm_params(pstr):
    pstr = re.sub(r'/\*.*?\*/', '', pstr, flags=re.S)
    pstr = re.sub(r'\b(__user|__rcu|__force|__iomem|const|restrict)\b', '', pstr)
    pstr = " ".join(pstr.split()).strip()
    if not pstr or pstr == "void":
        return []
    out = []
    for part in pstr.split(","):
        toks = re.sub(r'\s*\*\s*', ' * ', part).strip().split()
        if len(toks) >= 2 and toks[-1] not in type_kw and re.match(r'^[A-Za-z_][A-Za-z0-9_]*$', toks[-1]) and toks[-2] not in {"struct","enum","union"}:
            toks = toks[:-1]
        out.append(" ".join(toks).replace(" * *", " **").replace(" *", "*"))
    return out

defs = {}
def_re = re.compile(r'^(?!\s*(?:extern|static|#|if|else|while|for|switch|return)\b)[^\n;{}]*?\b(susfs_[A-Za-z0-9_]+)\s*\(([^;{}]*)\)\s*\{', re.M)
for src in sys.argv[2:]:
    if os.path.isfile(src):
        for m in def_re.finditer(open(src).read()):
            defs[m.group(1)] = norm_params(m.group(2))

added = "\n".join(l[1:] for l in patch_text.splitlines() if l.startswith("+") and not l.startswith("+++"))
ext_re = re.compile(r'^\s*extern\b[^;]*?\b(susfs_[A-Za-z0-9_]+)\s*\(([^;]*)\)\s*;', re.M)
checked = 0
errs = []
for m in ext_re.finditer(added):
    fn, params = m.group(1), norm_params(m.group(2))
    if fn in defs:
        checked += 1
        if params != defs[fn]:
            errs.append(f"{fn}: patch ({', '.join(params)}) != def ({', '.join(defs[fn])})")

if checked == 0:
    sys.exit("susfs: ABI guard checked 0 declarations against fs/susfs.c")
if errs:
    for e in errs:
        print(f"susfs ABI mismatch: {e}", file=sys.stderr)
    sys.exit(1)
print(f"   verified {checked} SUSFS extern signatures against source")
PY

    fetch_pin "$ROOT_REPO" "$ROOT_REF" "$WORK/$ROOT" full "$ROOT_MIRROR_REPO"
    [[ -d "$WORK/$ROOT/kernel" ]] || { echo "$ROOT: kernel/ missing in checkout" >&2; exit 1; }
    if [[ ${#ROOT_ORIGIN_REFS[@]} -gt 0 ]]; then
      git -C "$WORK/$ROOT" checkout -q -B "$ROOT_BRANCH"
      for _o in "${ROOT_ORIGIN_REFS[@]}"; do
        set -- $_o
        git -C "$WORK/$ROOT" fetch -q --filter=blob:none "$2" "+refs/heads/$3:refs/remotes/origin/$1" || { echo "$ROOT: cannot fetch $2 $3 for the version base" >&2; exit 1; }
      done
    fi
    for _o in ${ROOT_LOCAL_REFS[@]+"${ROOT_LOCAL_REFS[@]}"}; do
      set -- $_o
      if [[ -n "$ROOT_MIRROR_REPO" && "$2" == "$ROOT_REPO" ]]; then
        timeout 120 git -C "$WORK/$ROOT" fetch -q "$ROOT_MIRROR_REPO" "+refs/heads/$3:refs/heads/$1" 2>/dev/null || true
      fi
      if ! timeout 120 git -c http.version=HTTP/1.1 -c http.lowSpeedLimit=1024 -c http.lowSpeedTime=30 -C "$WORK/$ROOT" fetch -q "$2" "+refs/heads/$3:refs/heads/$1" 2>/dev/null; then
        if ! git -C "$WORK/$ROOT" rev-parse --verify -q "refs/heads/$1" >/dev/null; then
          echo "$ROOT: cannot fetch $2${ROOT_MIRROR_REPO:+ or $ROOT_MIRROR_REPO} $3 for the version base" >&2; exit 1
        fi
      fi
    done
    for _e in ${ROOT_EXTRAS[@]+"${ROOT_EXTRAS[@]}"}; do
      set -- $_e; _k="$1"; _r="$(pin_of "$_k")"
      [[ -n "$_r" ]] || { echo "no pin for '$_k' in $CHECKPOINT" >&2; exit 1; }
      fetch_pin "$2" "$_r" "$WORK/$_k" full
    done
    for _c in ${ROOT_COMMITS[@]+"${ROOT_COMMITS[@]}"}; do
      set -- $_c; _k="$1"; _off="$2"
      _sha="$(git -C "$WORK/$_k" rev-parse "HEAD~$_off")"
      git -C "$WORK/$_k" format-patch -1 "$_sha" --stdout > "$WORK/commit-$_k-$_off.patch"
      git -C "$WORK/$ROOT" apply --check "$WORK/commit-$_k-$_off.patch" 2>/dev/null || { echo "$ROOT: commit ${_sha:0:8} ($_k~$_off) does not apply cleanly to ${ROOT_REF:0:8}" >&2; exit 1; }
      git -C "$WORK/$ROOT" apply --whitespace=nowarn "$WORK/commit-$_k-$_off.patch"
      echo "   applied $_k~$_off (${_sha:0:8}) to $ROOT"
    done
    if [[ ${#ROOT_KBUILD_APPEND[@]} -gt 0 ]] && ! grep -qxF "# 91days:$ROOT" "$WORK/$ROOT/kernel/Kbuild"; then
      {
        printf '\n# 91days:%s\n' "$ROOT"
        printf '%s\n' "${ROOT_KBUILD_APPEND[@]}"
      } >> "$WORK/$ROOT/kernel/Kbuild"
    fi
    root_post_apply "$WORK/$ROOT" "$KSRC"
    ln -sfn "$WORK/$ROOT/kernel" "$KSRC/drivers/kernelsu"
    grep -q kernelsu "$KSRC/drivers/Makefile" || printf '\nobj-$(CONFIG_KSU) += kernelsu/\n' >> "$KSRC/drivers/Makefile"
    if ! grep -q 'drivers/kernelsu/Kconfig' "$KSRC/drivers/Kconfig"; then
      awk '/^endmenu/ { last = NR } { l[NR] = $0 }
           END { for (i = 1; i <= NR; i++) { if (i == last) print "source \"drivers/kernelsu/Kconfig\""; print l[i] } }' \
        "$KSRC/drivers/Kconfig" > "$KSRC/drivers/Kconfig.tmp" && mv "$KSRC/drivers/Kconfig.tmp" "$KSRC/drivers/Kconfig"
    fi
    grep -q 'drivers/kernelsu/Kconfig' "$KSRC/drivers/Kconfig" || { echo "failed to hook drivers/Kconfig" >&2; exit 1; }
    echo "   integrated $ROOT_LABEL @ ${ROOT_REF:0:8}" ;;
  required) for c in ${REQUIRED[@]+"${REQUIRED[@]}"}; do echo "CONFIG_$c=y"; done ;;
  makevars) printf '%s\n' ${ROOT_MAKEVARS[@]+"${ROOT_MAKEVARS[@]}"}; root_dynamic_makevars ;;
  probes)   for p in ${PROBES[@]+"${PROBES[@]}"}; do set -- $p; echo "- CONFIG_$1 $2"; done ;;
  label)    echo "$ROOT_LABEL" ;;
  components)
    echo "$ROOT $ROOT_REPO $ROOT_BRANCH"
    for _e in ${ROOT_EXTRAS[@]+"${ROOT_EXTRAS[@]}"}; do echo "$_e"; done
    echo "$SUSFS_KEY $SUSFS_REPO $SUSFS_BRANCH" ;;
  managerinfo)
    LOG="${3:-}"
    if [[ -n "$ROOT_TAGS_REPO" ]]; then
      tag="$(timeout 15 git ls-remote --tags "$ROOT_TAGS_REPO" 2>/dev/null | awk '{print $2}' | grep -v '\^{}$' | sed 's#refs/tags/##' | sort -V | tail -1 || true)"
      if [[ -z "$tag" && -n "$ROOT_MIRROR_REPO" && "$ROOT_TAGS_REPO" == "$ROOT_REPO" ]]; then
        tag="$(timeout 15 git ls-remote --tags "$ROOT_MIRROR_REPO" 2>/dev/null | awk '{print $2}' | grep -v '\^{}$' | sed 's#refs/tags/##' | sort -V | tail -1 || true)"
      fi
    else
      tag="$(git -C "$WORK/$ROOT" describe --tags --abbrev=0 2>/dev/null || true)"
    fi
    [[ -n "$tag" ]] || tag="$(git -C "$WORK/$ROOT" rev-parse --short=8 HEAD 2>/dev/null || true)"
    code=""; [[ -f "$LOG" ]] && code="$(sed -nE 's/^-- [A-Za-z-]+ version( code)?: ([0-9]+)( .*)?$/\2/p' "$LOG" | head -1)"
    uapi="$(cat "$WORK/$ROOT/uapi/supercall.h" "$WORK/$ROOT/kernel/include/uapi/supercall.h" 2>/dev/null | sed -nE 's/.*KERNEL_SU_UAPI_VERSION *=? *([0-9]+).*/\1/p' | head -1)"
    echo "$ROOT_LABEL ${tag}${code:+ ($code${uapi:+/$uapi})}" ;;
  susfs-version) cat "$WORK/susfs-version" 2>/dev/null || echo "-" ;;
  *) echo "unknown command '$CMD'" >&2; exit 2 ;;
esac
