#!/usr/bin/env bash
# Plumbing test for scripts/render-dind.sh — uses a STUB docker (no live dind).
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"; cleanup() { type restore_store >/dev/null 2>&1 && restore_store; rm -rf "$tmp"; }
trap cleanup EXIT
log="$tmp/args.log"

# The materialized library store is tar-piped into the container. Ensure one
# exists (plus a cache dir that must be excluded from the tar) WITHOUT
# destroying a real store/cache if they are already materialized.
had_store=0; had_cache=0
[ -d "$ROOT/.scad-libs" ] && had_store=1
[ -d "$ROOT/.scad-libs/.cache" ] && had_cache=1
mkdir -p "$ROOT/.scad-libs/.cache"
echo fake > "$ROOT/.scad-libs/.cache/placeholder"
restore_store() {
  rm -f "$ROOT/.scad-libs/.cache/placeholder"
  [ "$had_cache" -eq 0 ] && rm -rf "$ROOT/.scad-libs/.cache"
  [ "$had_store" -eq 0 ] && rm -rf "$ROOT/.scad-libs"
  return 0
}

mkdir -p "$tmp/bin"
cat > "$tmp/bin/docker" <<STUB
#!/usr/bin/env bash
echo "\$@" >> "$log"
case "\$1" in
  version) exit \${DOCKER_VERSION_RC:-0} ;;
  image)   exit 1 ;;                              # inspect: image "missing" -> triggers build
  build)   cat >/dev/null; exit 0 ;;             # consume Dockerfile from stdin
  run)     cat > "$tmp/in.tar"; tar -cf - -T /dev/null; exit 0 ;;  # capture tar in, emit empty tar out
  *)       exit 0 ;;
esac
STUB
chmod +x "$tmp/bin/docker"

pass=0; fail=0
ck(){ if eval "$2"; then echo "PASS: $1"; pass=$((pass+1)); else echo "FAIL: $1"; fail=$((fail+1)); fi; }

# 1) happy path, single project
PATH="$tmp/bin:$PATH" bash "$ROOT/scripts/render-dind.sh" keystone-faceplate >/dev/null 2>&1
rc=$?
# tar member list (avoid `tar | grep -q`: pipefail + early grep exit can
# SIGPIPE tar and make the check racy)
tar -tf "$tmp/in.tar" > "$tmp/members.txt" 2>/dev/null
ck "single-project exits 0"        "[ $rc -eq 0 ]"
ck "builds render image"           "grep -q 'build -t openscad-render:bookworm' '$log'"
ck "wraps in xvfb-run"             "grep -q 'xvfb-run' '$log'"
ck "forces software GL"            "grep -q 'LIBGL_ALWAYS_SOFTWARE=1' '$log'"
ck "invokes make render P=proj"    "grep -q 'make render P=keystone-faceplate' '$log'"
ck "tars .scad-libs into container" "grep -q '^\.scad-libs/' '$tmp/members.txt'"
ck "tars projects into container"  "grep -q '^projects/' '$tmp/members.txt'"
ck "excludes git cache from tar"   "! grep -q '^\.scad-libs/\.cache' '$tmp/members.txt'"

# 2) --all target
: > "$log"
PATH="$tmp/bin:$PATH" bash "$ROOT/scripts/render-dind.sh" --all >/dev/null 2>&1
ck "--all invokes make render-all" "grep -q 'make render-all' '$log'"

# 3) daemon unreachable -> clean exit 3, no build/run attempted
: > "$log"
DOCKER_VERSION_RC=1 PATH="$tmp/bin:$PATH" bash "$ROOT/scripts/render-dind.sh" foo >/dev/null 2>&1
rc=$?
ck "unreachable daemon exits 3"    "[ $rc -eq 3 ]"

# 4) usage error on missing arg -> exit 2
PATH="$tmp/bin:$PATH" bash "$ROOT/scripts/render-dind.sh" >/dev/null 2>&1
ck "missing arg exits 2"           "[ $? -eq 2 ]"

# 5) shell-metacharacter target rejected before any docker interaction
: > "$log"
PATH="$tmp/bin:$PATH" bash "$ROOT/scripts/render-dind.sh" 'foo;bar' >/dev/null 2>&1
rc=$?
ck "injection-shaped target exits 2"   "[ $rc -eq 2 ]"
ck "rejected before docker invoked"    "[ ! -s '$log' ]"

restore_store
echo "-- $pass passed, $fail failed --"
[ "$fail" -eq 0 ]
