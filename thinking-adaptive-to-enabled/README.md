# thinking-adaptive-to-enabled

## What it does

Lets magpie's Anthropic-native path work with providers that take `thinking.type: "enabled"` alone and turn `"adaptive"` away.

When such a provider answers

```text
field Thinking.Type invalid, should be one of: enabled
```

magpie learns it (`thinkingNeededRefusal`, the `thinkingNeeded` mark) and, from then on, sends that provider `thinking.type: "enabled"` where it would have sent `"adaptive"`, keeping the `display` and `budget_tokens` the client asked. The request that was refused is asked again at once, so the client never sees the refusal.

Upstream already learns `thinkingNeeded` for a request that asked for no thinking, or turned it off; this patch adds the request that asked adaptively, which upstream left alone (it took every upstream to take `adaptive`).

## Files changed

- `internal/gateway/thinking_needed.go`
- `internal/gateway/gateway.go` (the two places that learn `thinkingNeeded` from a 400)
- `internal/gateway/thinking_adaptive_refused_test.go` (new)

## Changes

1. `thinkingNeededRefusal` also matches `thinking.type … invalid … should be one of … enabled`.
2. `asEnabled` makes a body's `adaptive` thinking `"enabled"`, keeping `display` and `budget_tokens` and the `output_config.effort` the client asked. `asThinkingEnabled` picks it for an adaptive body and `withThinkingEnabled` (the least budget) for one that asked no thinking.
3. `thinkingAsTaken` sends an `adaptive` body `"enabled"` once its model is marked `thinkingNeeded`, before `adaptiveThinking` would leave it as it came. Only a model the upstream actually refused is converted: `s.fits` reads the mark, never the model's name.
4. Both places that learn `thinkingNeeded` from a 400 (`passthrough`, `forwardTranslated`) ask again for an `adaptive` body too, not only one that asked no thinking or turned it off.

The test fails on the unpatched tree (the refusal comes back, one call), and passes here.

## Upstream drift handling

If upstream changes `thinking_needed.go` or the two places in `gateway.go`:

1. Apply existing patches in `patch.sh` order
2. On this patch, `git apply --reject`
3. Fix `.rej` files by hand
4. Regenerate: `git diff <parent> <commit> > thinking-adaptive-to-enabled/diff.patch`
