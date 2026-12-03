#!/usr/bin/env bash
set -euo pipefail

CMD="${1:?usage: main/etc/root/load.sh apply|required|makevars|probes|label|components|susfs-version <root> [kernel_dir]}"
ROOT="${2:?root name}"
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
HERE="$PROJ/main/etc/root"
WORK="${ROOT_WORK:-$PROJ/.build/root}"

[[ -f "$HERE/ksu/$ROOT/$ROOT.sh" ]] || { echo "unknown root '$ROOT' (no $HERE/ksu/$ROOT/$ROOT.sh)" >&2; exit 1; }
REQUIRED=(); PROBES=(); ROOT_MAKEVARS=(); ROOT_EXTRAS=(); ROOT_COMMITS=(); ROOT_KBUILD_APPEND=(); ROOT_ORIGIN_REFS=(); ROOT_LOCAL_REFS=(); ROOT_TAGS_REPO=""
root_dynamic_makevars() { :; }
source "$HERE/susfs/susfs.sh"
source "$HERE/ksu/$ROOT/$ROOT.sh"

# Pins live in main/config/checkpoint.json; the scout step (.github/runner/scout.sh) may override them per run.
CHECKPOINT="$PROJ/main/config/checkpoint.json"
good_of() { jq -r --arg k "$1" '.[$k].good // empty' "$CHECKPOINT"; }
pin_of() { local v="PIN_${1^^}"; echo "${!v:-$(good_of "$1")}"; }
ROOT_REF="$(pin_of "$ROOT")"
SUSFS_REF="$(pin_of "$SUSFS_KEY")"

fetch_pin() {
  local url="$1" ref="$2" dir="$3" depth="$4"
  if [[ -d "$dir/.git" && "$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)" == "$ref" ]]; then return 0; fi
  rm -rf "$dir"; mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" remote add origin "$url"
  if [[ "$depth" == shallow ]]; then
    git -C "$dir" fetch -q --depth=1 origin "$ref"
  else
    git -C "$dir" fetch -q --filter=blob:none --tags origin "$ref"
  fi
  git -C "$dir" checkout -q FETCH_HEAD
  [[ "$(git -C "$dir" rev-parse HEAD)" == "$ref" ]] || { echo "pin mismatch for $url" >&2; exit 1; }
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

    fetch_pin "$ROOT_REPO" "$ROOT_REF" "$WORK/$ROOT" full
    [[ -d "$WORK/$ROOT/kernel" ]] || { echo "$ROOT: kernel/ missing in checkout" >&2; exit 1; }
    # Some Kbuilds count commits from the merge-base with origin/<base branch> to leave a fork's own commits out of the
    # version code. A pinned checkout has no such ref, so recreate it: "<name> <repo> <branch>" -> refs/remotes/origin/<name>.
    if [[ ${#ROOT_ORIGIN_REFS[@]} -gt 0 ]]; then
      git -C "$WORK/$ROOT" checkout -q -B "$ROOT_BRANCH"
      for _o in "${ROOT_ORIGIN_REFS[@]}"; do
        set -- $_o
        git -C "$WORK/$ROOT" fetch -q --filter=blob:none "$2" "+refs/heads/$3:refs/remotes/origin/$1" || { echo "$ROOT: cannot fetch $2 $3 for the version base" >&2; exit 1; }
      done
    fi
    # Kbuilds that count commits on a local branch (rev-list --count main): "<branch> <repo> <upstream branch>" -> refs/heads/<branch>.
    for _o in ${ROOT_LOCAL_REFS[@]+"${ROOT_LOCAL_REFS[@]}"}; do
      set -- $_o
      git -C "$WORK/$ROOT" fetch -q --filter=blob:none "$2" "+refs/heads/$3:refs/heads/$1" || { echo "$ROOT: cannot fetch $2 $3 for the version base" >&2; exit 1; }
    done
    # extra source repos (pinned and scouted like the root) whose commits get applied on top of the root source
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
    for _l in ${ROOT_KBUILD_APPEND[@]+"${ROOT_KBUILD_APPEND[@]}"}; do
      grep -qxF "$_l" "$WORK/$ROOT/kernel/Kbuild" || printf '%s\n' "$_l" >> "$WORK/$ROOT/kernel/Kbuild"
    done
    ln -sfn "$WORK/$ROOT/kernel" "$KSRC/drivers/kernelsu"
    grep -q kernelsu "$KSRC/drivers/Makefile" || printf '\nobj-$(CONFIG_KSU) += kernelsu/\n' >> "$KSRC/drivers/Makefile"
    grep -q 'drivers/kernelsu/Kconfig' "$KSRC/drivers/Kconfig" || sed -i '/endmenu/i source "drivers/kernelsu/Kconfig"' "$KSRC/drivers/Kconfig"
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
    # "<name> <tag> (<version code>[/<uapi>])", read from the root source that was built and the build log
    LOG="${3:-}"
    if [[ -n "$ROOT_TAGS_REPO" ]]; then   # manager releases are tagged in another repo: show its newest tag
      tag="$(git ls-remote --tags "$ROOT_TAGS_REPO" 2>/dev/null | awk '{print $2}' | grep -v '\^{}$' | sed 's#refs/tags/##' | sort -V | tail -1 || true)"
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
