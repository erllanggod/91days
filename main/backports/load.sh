#!/usr/bin/env bash
set -euo pipefail

CMD="${1:?usage: main/backports/load.sh apply|required|optional|probes <backport> [kernel_dir]}"
BP="${2:?backport name}"
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DIR="$PROJ/main/backports/$BP"
MANIFEST="$DIR/$BP.sh"

[[ -f "$MANIFEST" ]] || { echo "unknown backport '$BP' (no $MANIFEST)" >&2; exit 1; }
PATCH=""; PATCHES=(); REQUIRED=(); UNSET=(); OPTIONAL=(); PROBES=()
WORK="$PROJ/.build/backports/$BP"
source "$MANIFEST"

case "$CMD" in
  apply)
    KSRC="${3:?kernel dir}"
    [[ -z "$PATCH" ]] || PATCHES=("$PATCH" ${PATCHES[@]+"${PATCHES[@]}"})
    for p in ${PATCHES[@]+"${PATCHES[@]}"}; do
      f="$DIR/$p"
      [[ -f "$f" ]] || { echo "backport '$BP': missing $f" >&2; exit 1; }
      git -C "$KSRC" apply --check "$f" 2>/dev/null || { echo "backport '$BP': $p does not apply cleanly" >&2; exit 1; }
      git -C "$KSRC" apply "$f"
      echo "   applied $BP/$p"
    done
    if declare -F backport_apply >/dev/null; then
      rm -rf "$WORK"; mkdir -p "$WORK"
      backport_apply "$KSRC" "$WORK"
    elif [[ ${#PATCHES[@]} -eq 0 ]]; then
      [[ ${#REQUIRED[@]} -gt 0 || ${#UNSET[@]} -gt 0 ]] || { echo "backport '$BP' defines no patches or config switches" >&2; exit 1; }
      echo "   configured $BP (kconfig)"
    fi ;;
  required)
    for c in ${REQUIRED[@]+"${REQUIRED[@]}"}; do [[ "$c" == *=* ]] && echo "CONFIG_$c" || echo "CONFIG_$c=y"; done
    for c in ${UNSET[@]+"${UNSET[@]}"}; do echo "# CONFIG_$c is not set"; done ;;
  optional)
    for c in ${OPTIONAL[@]+"${OPTIONAL[@]}"}; do echo "CONFIG_$c=y"; done ;;
  probes)
    for p in ${PROBES[@]+"${PROBES[@]}"}; do set -- $p; echo "$BP CONFIG_$1 $2"; done ;;
  *) echo "unknown command '$CMD'" >&2; exit 2 ;;
esac
