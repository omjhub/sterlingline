#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2001  # backticks are literal Markdown; sed indents lists
# Checks that every evidence file has a caption in its README and every caption names a file.
# Usage: scripts/check-evidence.sh [docs/evidence/phase-1]
set -euo pipefail
dir="${1:-docs/evidence/phase-1}"
readme="$dir/README.md"
[[ -f "$readme" ]] || { echo "No $readme" >&2; exit 2; }

files="$(cd "$dir" && find . -maxdepth 1 -type f ! -name README.md ! -name '.*' | sed 's|^\./||' | sort)"
captioned="$(grep -oE '^\| `[^`]+`' "$readme" | sed -E 's/^\| `([^`]+)`/\1/' | sort -u)"

no_caption="$(comm -23 <(echo "$files") <(echo "$captioned"))"
no_file="$(comm -13 <(echo "$files") <(echo "$captioned"))"

status=0
if [[ -n "$no_caption" ]]; then
  echo "Files with no caption in $readme:"; echo "$no_caption" | sed 's/^/  /'; status=1
fi
if [[ -n "$no_file" ]]; then
  echo "Captions with no file in $dir:"; echo "$no_file" | sed 's/^/  /'; status=1
fi
[[ $status -eq 0 ]] && echo "Evidence complete: $(echo "$files" | wc -l | tr -d ' ') files, each with a caption."
exit $status
