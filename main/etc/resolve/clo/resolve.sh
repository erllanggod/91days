#!/usr/bin/env bash
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
base="${1:-}"
[ -n "$base" ] || { echo "usage: resolve.sh <clo-base-ref>"; exit 2; }

list() { grep -v -e '^#' -e '^[[:space:]]*$' "$DIR/$1"; }
unmerged() { git diff --name-only --diff-filter=U; }
in_list() { list "$1" | grep -Fxq -- "$2"; }

while read -r p; do
  git rm -r -q -f --ignore-unmatch -- "$p" >/dev/null
  rm -rf -- $p
  if git checkout "$base" -- "$p" 2>/dev/null; then
    echo "keep-clo: $p"
  else
    echo "keep-clo: $p (not in CLO, dropped)"
  fi
done < <(list keep-clo.list)

touched=()
for f in $(unmerged); do
  touched+=("$f")
  r="$DIR/${f//\//__}.py"
  if in_list take-ack.list "$f"; then
    git checkout --theirs -- "$f" && git add -- "$f" && echo "take-ack: $f"
  elif in_list union.list "$f"; then
    python3 "$DIR/union.py" "$f" && git add -- "$f" && echo "union: $f"
  elif [ -f "$r" ]; then
    python3 "$r" "$f" && git add -- "$f" && echo "resolver: $f"
  fi || echo "::warning::could not resolve $f"
done

left="$(unmerged)"
if [ -n "$left" ]; then
  echo "::warning::still unmerged:"; echo "$left"
  git diff --diff-filter=U -U15
  exit 1
fi
for f in ${touched[@]+"${touched[@]}"}; do
  if [ -f "$f" ] && grep -q -E '^(<<<<<<< |=======$|\|\|\|\|\|\|\| |>>>>>>> )' -- "$f"; then
    echo "::error::conflict markers left in $f"; exit 1
  fi
done
echo "resolve: all conflicts resolved"
