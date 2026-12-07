#!/usr/bin/env bash
# Push the two builds to itch.io with butler. DRY RUN unless --yes-upload is given.
#   tools/ship/upload.sh <user/game> [--yes-upload]
# <user/game> is the itch target the owner passes (for example myname/primigenia). Channels: linux, windows.
# Needs `butler login` done by the owner beforehand. Nothing here logs in or uploads on its own.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TARGET=${1:-}; FLAG=${2:-}
[ -n "$TARGET" ] && [[ "$TARGET" == */* ]] || { echo "usage: $0 <user/game> [--yes-upload]" >&2; exit 2; }
VERSION=${VERSION:-0.1.0-alpha}
BUTLER=${BUTLER:-$HOME/.local/bin/butler}
[ -x "$BUTLER" ] || BUTLER=$(command -v butler) || { echo "butler not found" >&2; exit 2; }
for p in linux windows; do [ -d "$ROOT/build/ship/primigenia-$p" ] || { echo "run make ship first (missing primigenia-$p)" >&2; exit 2; }; done
ARGS=(--userversion "$VERSION")
if [ "$FLAG" = "--yes-upload" ]; then MODE=upload; else MODE=dry; ARGS+=(--dry-run); echo "DRY RUN (add --yes-upload to push)"; fi
for p in linux windows; do
  echo "butler push build/ship/primigenia-$p $TARGET:$p ($MODE)"
  "$BUTLER" push "${ARGS[@]}" "$ROOT/build/ship/primigenia-$p" "$TARGET:$p"
done
