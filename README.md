# zydou/magpie

This repo holds only the patches this deployment applies to [yetone/magpie](https://github.com/yetone/magpie), the script that applies and tests them, and the CI that publishes the result as a container image. Upstream's code is a build input, checked out fresh every run.

## Layout

```text
patch.sh                     applies every patch, then runs vet + tests (`full` or `related` scope)
route-events-verbose/        diff.patch + README.md
redact-aliases/              diff.patch + README.md
placeholder-note-detailed/   diff.patch + README.md
.github/workflows/daily.yml  daily build (below)
```

Each patch directory's README says what its patch does, which upstream files it touches, and where it came from. `patch.sh`'s header is the index.

## Daily build

`.github/workflows/daily.yml` (cron 08:00 UTC, on every push to `main`, plus manual dispatch):

1. Check out yetone/magpie at its latest `main` into `upstream/`.
2. Run `patch.sh` inside it: apply the patches in order (`git apply --check` first — a drifted patch fails the run naming the upstream files it touched), then `go vet ./...` (every package and test file), then the test gate in one of two scopes:
   - `full` — the whole suite (`-tags nogui,grpcnotrace`; gateway 45m timeout, the rest 30m). A test that fails is run again once — upstream's timing and heap tests trip on a loaded runner — and one that fails twice is red. Gates `:latest`, the deploy tag.
   - `related` — only the tests covering the patched files: `internal/redact`, `internal/masking`, `internal/settings` and `internal/settingsapi` whole, the one GUI settings-keep test `redact-aliases` edits, and in `internal/gateway` every test in the files covering `route_events.go`, `trace.go` and `placeholder_note.go` (taken from those test files themselves, so a test upstream adds or renames comes along; a missing file fails the run). Gates `:edge`. A red gate publishes nothing.
3. Smoke-test the Docker image (starts, answers `/v1/models`, passes `magpie healthcheck`).
4. Publish `ghcr.io/zydou/magpie:latest` (full gate) and `:edge` (related gate), built from the same upstream SHA and patches, linux/amd64, from upstream's Dockerfile; `VERSION` is the upstream SHA, and image labels record both the upstream SHA and this repo's SHA. No releases are published.

Upstream moves fast, so there is no skip/dedup logic: every run re-tests and rebuilds. Pushing a commit to `main` runs it too (queued behind a run in progress, never cancelling it), and it can be dispatched by hand to build immediately.

## Updating a patch after upstream drift

When a run fails with "`<topic>/diff.patch` does not apply":

1. In a scratch magpie checkout at latest upstream, replay the patches in `patch.sh`'s order by hand. On the drifted one, `git apply --reject`, fix the `.rej` files by hand, delete the `.rej`s, and continue with the next patch.
2. Make one scratch commit per topic as you go. Then regenerate each changed topic's diff against its parent commit: `git diff <parent> <commit> > <topic>/diff.patch` (in this repo).
3. In a fresh upstream checkout, re-run `bash ../patch.sh` end to end and confirm it applies cleanly and the full suite passes (`bash ../patch.sh related` is the quick check of the patch-related tests). Only then commit the new `diff.patch` here.
