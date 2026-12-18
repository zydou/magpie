# thinking-adaptive-to-enabled

## What it does

Allows magpie's Anthropic-native path to work with providers that only accept `thinking.type: "enabled"` or `"disabled"`, rejecting `"adaptive"`.

When such a provider returns an error like:

```text
field Thinking.Type invalid, should be one of: enabled
```

magpie now learns (via `thinkingNeededRefusal`) that this upstream requires thinking enabled, and on subsequent requests automatically converts `adaptive` → `enabled` (preserving `display` and `budget_tokens`) for non-`adaptiveOnly` models (i.e., non-Claude models).

## Files changed

- `internal/gateway/thinking_needed.go`

## Changes

1. Extended `thinkingNeededRefusal` regex to match `"field Thinking.Type invalid, should be one of: enabled"` (and similar) errors.
2. Added `asEnabled` function to convert `adaptive` → `enabled` while preserving `display` and `budget_tokens`, and clearing `output_config.effort` if it was derived from the adaptive budget.
3. Modified `thinkingAsTaken` to call `asEnabled` when:
   - The upstream has been marked `thinkingNeeded` (requires enabled)
   - The client sent `adaptive`
   - The model is NOT `adaptiveOnly` (Claude 4.6+)

## Upstream drift handling

If upstream changes `thinking_needed.go`:

1. Apply existing patches in `patch.sh` order
2. On this patch, `git apply --reject`
3. Fix `.rej` files by hand
4. Regenerate: `git diff <parent> <commit> > thinking-adaptive-to-enabled/diff.patch`
