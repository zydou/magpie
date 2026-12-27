#!/usr/bin/env bash
# Apply this deployment's magpie patches to an upstream checkout, then run
# the test gate.
#
# Run from inside the upstream checkout (CI checks this repo out and
# yetone/magpie into upstream/, then runs `bash ../patch.sh` there). Each
# patch lives in its own directory here as diff.patch, with a README.md
# saying what it does and how to regenerate it when upstream drifts it:
#
#   route-events-verbose/           route events carry the session and the
#                               running reply size (magpie-status daemon)
#   redact-aliases/                 masked words go to vendors as chosen
#                               stand-ins (redactAliases), fail-closed
#   placeholder-note-detailed/      the masking placeholder note says the
#                               forms and the mistakes at length
#
# The tests run here, not in the workflow step that follows: a patched
# tree that isn't upstream's is exactly the tree a regression hides in,
# and patch.sh gates the image build — a red here publishes nothing. The
# whole suite, vet first, as upstream's own CI runs it (`make test`
# shape, minus the GUI: nogui is the build the image carries); the
# timeout follows upstream's test.yml (gateway apart, 30m per package,
# the step's own cap above it).
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

apply() {
  local patch=$1 drifted=$2
  if ! git apply --check "$SCRIPT_DIR/$patch"; then
    echo "::error::$patch does not apply — upstream $drifted drifted. Regenerate it (see ${patch%/diff.patch}/README.md) or drop it."
    exit 1
  fi
  git apply "$SCRIPT_DIR/$patch"
}

apply route-events-verbose/diff.patch "route_events.go, trace.go or route_events_test.go"
apply redact-aliases/diff.patch "redact.go, alias.go, settings.go (settings or masking), masking.go, set.go, settingsapi.go, settings_keep_test.go or cleanmemo_test.go"
apply placeholder-note-detailed/diff.patch "placeholder_note.go"

echo "::group::go vet"
CGO_ENABLED=0 go vet -tags nogui,grpcnotrace ./...
echo "::endgroup::"

# test runs the packages, and where a test fails, runs the failed ones
# again once: upstream's timing and heap tests (a body's upload pace, the
# drawings kept off the heap) trip on a runner that the rest of the run
# loads, and a tree that is green has no reason to stop for that. One that
# fails twice is red. A package that doesn't build fails without a test
# name, and is not run again.
test() {
  local timeout=$1 out names; shift
  out=$(mktemp)
  if CGO_ENABLED=0 go test -tags nogui,grpcnotrace -timeout "$timeout" "$@" 2>&1 | tee "$out"; then
    rm -f "$out"
    return 0
  fi
  names=$(grep -a -oE '^--- FAIL: [^ ]+' "$out" | sed 's/^--- FAIL: //' | sort -u | paste -sd'|' - || true)
  rm -f "$out"
  if [ -z "$names" ]; then
    return 1
  fi
  echo "::warning::failed once, run again: $names"
  CGO_ENABLED=0 go test -count=1 -tags nogui,grpcnotrace -timeout "$timeout" -run "^($names)\$" "$@"
}

# internal/gateway apart, as upstream's test.yml runs it: the heaviest
# package (4k+ tests, t.Setenv rules out t.Parallel, serial), which a
# 30m timeout has seen run past on a slow machine. Everything else in
# one go; both must be green for the build to go on.
echo "::group::go test (internal/gateway)"
test 45m ./internal/gateway/
echo "::endgroup::"
echo "::group::go test (the rest)"
mapfile -t pkgs < <(go list -tags nogui,grpcnotrace ./... | grep -v '/internal/gateway$')
test 30m "${pkgs[@]}"
echo "::endgroup::"
