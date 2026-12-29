#!/usr/bin/env bash
# Apply this deployment's magpie patches to an upstream checkout, then run
# the test gate.
#
# Run from inside the upstream checkout (CI checks this repo out and
# yetone/magpie into upstream/, then runs `bash ../patch.sh [full|related]`
# there). Each patch lives in its own directory here as diff.patch, with a
# README.md saying what it does and how to regenerate it when upstream
# drifts it:
#
#   route-events-verbose/           route events carry the session and the
#                               running reply size (magpie-status daemon)
#   redact-aliases/                 masked words go to vendors as chosen
#                               stand-ins (redactAliases), fail-closed
#   placeholder-note-detailed/      the masking placeholder note says the
#                               forms and the mistakes at length
#
# Both modes apply the patches and run `go vet ./...` (every package and
# test file, so any build break upstream or a patch brings still fails the
# run). They differ in the tests that gate the image:
#
#   full      the whole suite (default), as upstream's own CI runs it (`make
#             test` shape, minus the GUI: nogui is the build the image
#             carries); the timeout follows upstream's test.yml (gateway
#             apart, 30m per package, the step's own cap above it). Gates
#             :latest.
#   related   only the tests that cover the files this repo's patches touch:
#             the patched packages whole (redact, masking, settings,
#             settingsapi), the GUI keep test redact-aliases edits, and in
#             internal/gateway every test in the test files covering
#             route_events.go, trace.go and placeholder_note.go. Gates :edge.
#
# Either way a red gate publishes nothing.
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

MODE=${1:-full}
case "$MODE" in
  full | related) ;;
  *)
    echo "usage: bash patch.sh [full|related]" >&2
    exit 2
    ;;
esac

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
  # -run last: "$@" may already carry a filter (related's gateway tests),
  # so this one overrides it and the rerun is only the names that failed.
  CGO_ENABLED=0 go test -count=1 -tags nogui,grpcnotrace -timeout "$timeout" "$@" -run "^($names)\$"
}

if [ "$MODE" = related ]; then
  echo "::group::go test (patch packages)"
  test 10m ./internal/redact/ ./internal/masking/ ./internal/settings/ ./internal/settingsapi/
  echo "::endgroup::"

  echo "::group::go test (internal/gui: the settings keep test redact-aliases edits)"
  test 10m -run '^TestSettingsSaveKeepsWhatItDoesNotSend$' ./internal/gui/
  echo "::endgroup::"

  # Every test in the files that cover the patched gateway code, pulled
  # from the files themselves: a test upstream adds or renames there comes
  # along, and a missing file or empty list fails the run instead of
  # silently testing nothing.
  gw_tests=$(
    grep -hE '^func Test' \
      internal/gateway/route_events_test.go \
      internal/gateway/trace*_test.go \
      internal/gateway/placeholder_note*_test.go \
      internal/gateway/unredacted_test.go \
      internal/gateway/agent_canceled_test.go \
      internal/gateway/stream_rotated_test.go \
      internal/gateway/usage_stream_test.go \
                                            | sed -E 's/^func (Test[A-Za-z0-9_]+)\(.*/\1/' | sort -u | paste -sd'|' -
  )
  if [ -z "$gw_tests" ]; then
    echo "::error::no gateway tests matched the patch's test files"
    exit 1
  fi
  echo "::group::go test (internal/gateway: patch files, $(echo "$gw_tests" | tr '|' '\n' | wc -l) tests)"
  test 15m -run "^(${gw_tests})\$" ./internal/gateway/
  echo "::endgroup::"
  exit 0
fi

# full (default): internal/gateway apart, as upstream's test.yml runs it:
# the heaviest package (4k+ tests, t.Setenv rules out t.Parallel, serial),
# which a 30m timeout has seen run past on a slow machine. Everything else
# in one go; both must be green for the build to go on.
echo "::group::go test (internal/gateway)"
test 45m ./internal/gateway/
echo "::endgroup::"
echo "::group::go test (the rest)"
mapfile -t pkgs < <(go list -tags nogui,grpcnotrace ./... | grep -v '/internal/gateway$')
test 30m "${pkgs[@]}"
echo "::endgroup::"
