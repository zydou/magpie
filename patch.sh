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
#   skip-claude-agent-summary/      Claude Code progress summaries answered
#                               in the gateway; nothing goes upstream
#   redact-aliases/                 masked words go to vendors as chosen
#                               stand-ins (redactAliases), fail-closed
#   thinking-adaptive-to-enabled/   convert "adaptive" to "enabled" for
#                               providers that reject adaptive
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
apply skip-claude-agent-summary/diff.patch "gateway.go, observe.go or codex_titles.go"
apply redact-aliases/diff.patch "redact.go, alias.go, settings.go (settings or masking), masking.go, set.go, settingsapi.go or settings_keep_test.go"
apply thinking-adaptive-to-enabled/diff.patch "thinking_needed.go"

echo "::group::go vet"
CGO_ENABLED=0 go vet -tags nogui,grpcnotrace ./...
echo "::endgroup::"
# internal/gateway apart, as upstream's test.yml runs it: the heaviest
# package (4k+ tests, t.Setenv rules out t.Parallel, serial), which a
# 30m timeout has seen run past on a slow machine. Everything else in
# one go; both must be green for the build to go on.
echo "::group::go test (internal/gateway)"
CGO_ENABLED=0 go test -tags nogui,grpcnotrace -timeout 45m ./internal/gateway/
echo "::endgroup::"
echo "::group::go test (the rest)"
mapfile -t pkgs < <(go list -tags nogui,grpcnotrace ./... | grep -v '/internal/gateway$')
CGO_ENABLED=0 go test -tags nogui,grpcnotrace -timeout 30m "${pkgs[@]}"
echo "::endgroup::"
