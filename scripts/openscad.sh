#!/usr/bin/env bash
# Launch OpenSCAD with OPENSCADPATH pointed at the materialized library
# store (.scad-libs/, filled by scripts/materialize from scad.toml).
# All other scripts go through this so the library path is always correct.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export OPENSCADPATH="$ROOT/.scad-libs"
if [ ! -d "$OPENSCADPATH" ]; then
  echo "OPENSCADPATH=$OPENSCADPATH is missing — run scripts/materialize first" >&2
fi
echo "OPENSCADPATH=$OPENSCADPATH" >&2
exec openscad "$@"
