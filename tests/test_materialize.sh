#!/usr/bin/env bash
# Drives scripts/materialize against local file:// fixture repos — no network,
# no third-party code, fully deterministic. Covers the happy path, idempotence,
# offline mode, pin semantics, stale detection, duplicate names, and local
# overrides (docs/DEPENDENCIES.md).
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
mat="$root/scripts/materialize"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ck(){ if eval "$2"; then echo "PASS: $1"; pass=$((pass+1)); else echo "FAIL: $1"; fail=$((fail+1)); fi; }

GITC='git -c user.name=t -c user.email=t@example.com'

# --- fixture "upstream" repo hosting two libraries -------------------------
src="$T/src"
mkdir -p "$src/libraries/fans" "$src/libraries/sbc"
printf 'FANS-v1\n' > "$src/libraries/fans/fans.scad"
printf '# fans\n' > "$src/libraries/fans/README.md"
printf 'SBC-v1\n' > "$src/libraries/sbc/sbc.scad"
git -C "$src" init -q -b main 2>/dev/null || { git -C "$src" init -q && git -C "$src" checkout -q -b main; }
$GITC -C "$src" add -A && $GITC -C "$src" commit -qm v1
commit1="$(git -C "$src" rev-parse HEAD)"

# --- fixture "consumer" repo root with the manifest -------------------------
FX="$T/repo"; mkdir -p "$FX"
cat > "$FX/scad.toml" <<EOF
[[lib]]
name = "fans"
repo = "file://$src"
subdir = "libraries/fans"
ref = "main"

[[lib]]
name = "sbc"
repo = "file://$src"
subdir = "libraries/sbc"
ref = "main"
EOF
cp "$FX/scad.toml" "$T/manifest.bak"

# 1) happy path: fresh root fills the store and writes the lock
"$mat" --root "$FX" > "$T/out1.log" 2>&1
ck "default run exits 0"                 "[ $? -eq 0 ]"
ck "fans materialized"                   "grep -q 'FANS-v1' '$FX/.scad-libs/fans/fans.scad'"
ck "sbc materialized"                    "grep -q 'SBC-v1' '$FX/.scad-libs/sbc/sbc.scad'"
ck "lock records both commits"           "[ \"\$(grep -c \"commit = \\\"$commit1\\\"\" '$FX/scad.lock')\" -eq 2 ]"
ck "lock has two entries"                "[ \"\$(grep -c '^\[\[lib\]\]' '$FX/scad.lock')\" -eq 2 ]"
ck "lock hashes are sha256 digests"      "grep -Eq '^hash = \"sha256:[0-9a-f]{64}\"$' '$FX/scad.lock'"

# 2) idempotence: a second run changes nothing
before_lock="$(md5sum "$FX/scad.lock")"
before_fans="$(md5sum "$FX/.scad-libs/fans/fans.scad")"
"$mat" --root "$FX" > "$T/out2.log" 2>&1
ck "second run exits 0"                  "[ $? -eq 0 ]"
ck "second run leaves lock identical"    "[ \"\$before_lock\" = \"\$(md5sum '$FX/scad.lock')\" ]"
ck "second run leaves store identical"   "[ \"\$before_fans\" = \"\$(md5sum '$FX/.scad-libs/fans/fans.scad')\" ]"
ck "second run does not rewrite lock"    "! grep -q 'updated scad.lock' '$T/out2.log'"

# 3) upstream moves: default run re-pins and updates the store; --locked agrees
printf 'FANS-v2\n' > "$src/libraries/fans/fans.scad"
$GITC -C "$src" add -A && $GITC -C "$src" commit -qm v2
commit2="$(git -C "$src" rev-parse HEAD)"
"$mat" --root "$FX" > "$T/out3.log" 2>&1
ck "refresh run exits 0"                 "[ $? -eq 0 ]"
ck "store updated to v2"                 "grep -q 'FANS-v2' '$FX/.scad-libs/fans/fans.scad'"
ck "lock repinned to new commit"         "[ \"\$(grep -c \"commit = \\\"$commit2\\\"\" '$FX/scad.lock')\" -eq 2 ]"
"$mat" --locked --root "$FX" >/dev/null 2>&1
ck "--locked passes after refresh"       "[ $? -eq 0 ]"

# 4) manifest edit without a lock refresh: --locked must fail naming the entry
sed -i 's#subdir = "libraries/fans"#subdir = "libraries/nope"#' "$FX/scad.toml"
"$mat" --locked --root "$FX" > "$T/out4.log" 2>&1
rc=$?
ck "--locked rejects stale manifest"     "[ $rc -ne 0 ]"
ck "names the stale entry"               "grep -q '^materialize: STALE: fans:' '$T/out4.log'"
cp "$T/manifest.bak" "$FX/scad.toml"

# 5) duplicate names exit non-zero
cat >> "$FX/scad.toml" <<EOF

[[lib]]
name = "fans"
repo = "file://$src"
subdir = "libraries/fans"
ref = "main"
EOF
"$mat" --root "$FX" > "$T/out5.log" 2>&1
rc=$?
ck "duplicate name exits non-zero"       "[ $rc -ne 0 ]"
ck "duplicate name is reported"          "grep -qi 'duplicate' '$T/out5.log'"
cp "$T/manifest.bak" "$FX/scad.toml"

# 6) local override: fans comes from a plain folder, with no SHA pin
lf="$T/localfans"; mkdir -p "$lf"
printf 'LOCAL-FANS\n' > "$lf/fans_local.scad"
cat > "$FX/scad.local.toml" <<EOF
[[lib]]
name = "fans"
path = "$lf"
EOF
"$mat" --root "$FX" > "$T/out6.log" 2>&1
ck "override run exits 0"                "[ $? -eq 0 ]"
ck "store holds the override content"    "grep -q 'LOCAL-FANS' '$FX/.scad-libs/fans/fans_local.scad'"
ck "override content replaces pinned"    "[ ! -e '$FX/.scad-libs/fans/fans.scad' ]"
ck "no SHA pin for overridden lib"       "! grep -q 'name = \"fans\"' '$FX/scad.lock'"
ck "other lib stays pinned"              "grep -q 'name = \"sbc\"' '$FX/scad.lock'"

# 7) override path must exist
cat > "$FX/scad.local.toml" <<EOF
[[lib]]
name = "fans"
path = "$T/does-not-exist"
EOF
"$mat" --root "$FX" >/dev/null 2>&1
ck "missing override path exits non-zero" "[ $? -ne 0 ]"

# 8) removing the override restores the pinned flow
rm "$FX/scad.local.toml"
"$mat" --root "$FX" >/dev/null 2>&1
ck "restore run exits 0"                 "[ $? -eq 0 ]"
ck "fans re-materialized from pin flow"  "grep -q 'FANS-v2' '$FX/.scad-libs/fans/fans.scad'"
ck "lock has fans pinned again"          "grep -q 'name = \"fans\"' '$FX/scad.lock'"

# 9) pruning: dropping a manifest entry removes it from store and lock
python3 - "$FX/scad.toml" <<'PY'
import sys
p = sys.argv[1]
text = open(p).read()
blocks = text.split("\n[[lib]]")
open(p, "w").write("\n[[lib]]".join(b for b in blocks if 'name = "sbc"' not in b))
PY
"$mat" --root "$FX" > "$T/out9p.log" 2>&1
ck "prune run exits 0"                   "[ $? -eq 0 ]"
ck "store pruned"                        "[ ! -e '$FX/.scad-libs/sbc' ]"
ck "lock pruned"                         "! grep -q 'name = \"sbc\"' '$FX/scad.lock'"

# 10) offline after a first run: even with the remote gone entirely
"$mat" --offline --root "$FX" > "$T/out10.log" 2>&1
ck "--offline exits 0"                   "[ $? -eq 0 ]"
"$mat" --offline --locked --root "$FX" > "$T/out10b.log" 2>&1
ck "--offline --locked exits 0"          "[ $? -eq 0 ]"
rm -rf "$src"
"$mat" --offline --locked --root "$FX" > "$T/out10c.log" 2>&1
ck "--offline --locked survives remote removal" "[ $? -eq 0 ]"

echo "-- $pass passed, $fail failed --"
[ "$fail" -eq 0 ]
