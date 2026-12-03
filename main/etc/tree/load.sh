#!/usr/bin/env bash
set -euo pipefail

CMD="${1:?usage: main/etc/tree/load.sh apply|defconfig|series|backports|addons|pin|branch|label|repo|bullets <tree> [kernel_dir]}"
TREE="${2:?tree name}"
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
DIR="$PROJ/main/etc/tree/$TREE"
MANIFEST="$DIR/$TREE.sh"

[[ -f "$MANIFEST" ]] || { echo "unknown tree '$TREE' (no $MANIFEST)" >&2; exit 1; }
TREE_LABEL=""; TREE_REPO=""; TREE_BRANCH=""; TREE_REF="-"; TREE_UPSTREAM_REF="-"
TREE_DEFCONFIG=""; TREE_SERIES=""; TREE_PATCHES=(); TREE_BACKPORTS=(); TREE_ADDONS=(); TREE_BULLETS=()
source "$MANIFEST"

case "$CMD" in
  apply)
    KSRC="${3:?kernel dir}"
    for p in ${TREE_PATCHES[@]+"${TREE_PATCHES[@]}"}; do
      f="$DIR/$p"
      [[ -f "$f" ]] || { echo "tree '$TREE': missing $f" >&2; exit 1; }
      git -C "$KSRC" apply --check "$f" 2>/dev/null || { echo "tree '$TREE': $p does not apply cleanly" >&2; exit 1; }
      git -C "$KSRC" apply "$f"
      echo "   applied tree/$TREE/$p"
    done ;;
  defconfig) echo "$TREE_DEFCONFIG" ;;
  series)    echo "$TREE_SERIES" ;;
  backports) for b in ${TREE_BACKPORTS[@]+"${TREE_BACKPORTS[@]}"}; do echo "$b"; done ;;
  addons)    for a in ${TREE_ADDONS[@]+"${TREE_ADDONS[@]}"}; do echo "$a"; done ;;
  pin)       echo "${TREE_REF:--} ${TREE_UPSTREAM_REF:--}" ;;
  branch)    echo "$TREE_BRANCH" ;;
  label)     echo "$TREE_LABEL" ;;
  repo)      echo "$TREE_REPO" ;;
  bullets)   for b in ${TREE_BULLETS[@]+"${TREE_BULLETS[@]}"}; do echo "$b"; done ;;
  *) echo "unknown command '$CMD'" >&2; exit 2 ;;
esac
