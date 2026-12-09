#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root" || exit 1

for f in templates/project-single/__NAME__.scad templates/project-single/README.md templates/project-single/PRINTING.md \
         templates/project-multipart/assembly.scad templates/project-multipart/parts/body.scad \
         templates/project-multipart/README.md templates/project-multipart/PRINTING.md; do
  [ -f "$f" ] || { echo "missing $f"; exit 1; }
done

# Both project templates must open with the repo license on line 1.
for f in templates/project-single/__NAME__.scad templates/project-multipart/assembly.scad \
         templates/project-multipart/parts/body.scad; do
  head -n 1 "$f" | grep -qx '// SPDX-License-Identifier: CC-BY-NC-SA-4.0' \
    || { echo "missing SPDX header (line 1): $f"; exit 1; }
done

grep -q '__NAME__' templates/project-single/__NAME__.scad || { echo "single template missing placeholder"; exit 1; }
grep -q 'explode = 0; *// *\[0:0.01:1\]' templates/project-multipart/assembly.scad || { echo "assembly missing explode slider"; exit 1; }
grep -q 'show_body = true;' templates/project-multipart/assembly.scad || { echo "assembly missing part bool"; exit 1; }
echo ok
