# redact-aliases

A masked word (`Settings.RedactWords`) may go to a vendor as a stand-in word of the user's choosing instead of a `{{TERM_…}}` placeholder, and comes back as written: the stand-in is registered in redact's `values`/`shapes` exactly as a made-up key is, so Restore and the streaming writer put it back with no new path. TERM only — keys and personal data keep their placeholders and made-up keys.

Fail-closed throughout: a stand-in another value already goes as, a stand-in that isn't a plain token, or a word holding a quote/backslash/control character (which Restore would put back raw into tool-call JSON) sends the word as its placeholder, never as written.

Configured by hand in `settings.json` as `"redactAliases": {"<word>": "<stand-in>"}` — no GUI row, not in `settingsapi.Keys` (the CLI parity guard wants every Key page-sent, as with `RedactRules`), retained by `Merge` like `RedactRules`; `saveOwn` checks the table (`CheckAliases`), except a stand-in whose word was taken out of `RedactWords` on the page: kept but dormant, so deleting a word there never blocks the save.

Touched upstream files: `internal/redact/redact.go` (+ new `alias.go`, `alias_test.go`), settings field and its save check, the masking options (`internal/masking/masking.go`, `set.go`), `settingsapi.go`, and the GUI keep test — see `diff.patch` for the exact list.
