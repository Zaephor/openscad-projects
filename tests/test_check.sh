#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root" || exit 1

# Stub openscad so compile-checks succeed without the real renderer.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/openscad" <<'EOF'
#!/usr/bin/env bash
out=""; prev=""
for a in "$@"; do [ "$prev" = "-o" ] && out="$a"; prev="$a"; done
[ -n "$out" ] && : > "$out"
exit 0
EOF
chmod +x "$tmp/openscad"
export PATH="$tmp:$PATH"

cleanup() { rm -rf projects/_cok projects/_cbad projects/_mp; }
cleanup

# A well-formed project must pass.
bash scripts/new-project.sh _cok
# The template README references renders/<name>.png — create it so the embed check passes.
: > projects/_cok/renders/_cok.png
bash scripts/check.sh || { echo "valid tree failed check"; cleanup; exit 1; }

# Every .scad under projects/ must carry the SPDX header on line 1.
cp projects/_cok/_cok.scad "$tmp/_cok.scad.bak"
tail -n +2 "$tmp/_cok.scad.bak" > projects/_cok/_cok.scad
if bash scripts/check.sh >/dev/null 2>&1; then echo "missing SPDX header not caught"; cleanup; exit 1; fi
cp "$tmp/_cok.scad.bak" projects/_cok/_cok.scad

# The restored tree passes again — proves the check above failed for the stated reason.
bash scripts/check.sh || { echo "restored tree failed check"; cleanup; exit 1; }

# A project missing PRINTING.md must fail.
bash scripts/new-project.sh _cbad
: > projects/_cbad/renders/_cbad.png
rm projects/_cbad/PRINTING.md
if bash scripts/check.sh >/dev/null 2>&1; then echo "missing PRINTING.md not caught"; cleanup; exit 1; fi

# A multipart project (parts/ dir) without assembly.scad must fail.
bash scripts/new-project.sh _mp --multipart
: > projects/_mp/renders/_mp.png
rm projects/_mp/assembly.scad
if bash scripts/check.sh >/dev/null 2>&1; then echo "multipart missing assembly.scad not caught"; cleanup; exit 1; fi

cleanup
echo ok
