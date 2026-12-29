# redact-aliases

A masked word (`Settings.RedactWords`) may go to a vendor as a stand-in word of the user's choosing instead of a `{{TERM_…}}` placeholder, and comes back as written: the stand-in is registered as a made-up key is (`addShape`, which keeps the shape tree the streaming writer reads, beside `values`), so Restore and the streaming writer put it back with no new path. TERM only — keys and personal data keep their placeholders and made-up keys.

A stand-in is at least four bytes (four letters, or two Chinese characters at six bytes), and is found wherever it is — at the end of a text, of a stream's delta, or of a tool call's JSON arguments too: the shape tree looks a stand-in up by the four bytes `gram` reads, so its scan stops at four bytes instead of `minShape`'s eight (a shorter alias was left un-restored near the end of a text, and a stand-in under four bytes panicked `addShape`). Case is matched as written, as for a made-up key; a change of case by the model is not put back.

Fail-closed throughout: a stand-in shorter than four bytes, one another value already goes as, one that isn't a plain token, or a word holding a quote/backslash/control character (which Restore would put back raw into tool-call JSON) sends the word as its placeholder, never as written.

Configured by hand in `settings.json` as `"redactAliases": {"<word>": "<stand-in>"}` — no GUI row, not in `settingsapi.Keys` (the CLI parity guard wants every Key page-sent, as with `RedactRules`), retained by `Merge` like `RedactRules`; `saveOwn` checks the table (`CheckAliases`), except a stand-in whose word was taken out of `RedactWords` on the page: kept but dormant, so deleting a word there never blocks the save.

Touched upstream files: `internal/redact/redact.go` (+ new `alias.go`, `alias_test.go`), `internal/redact/shapetree.go` (the scan's four-byte start), settings field and its save check, the masking options (`internal/masking/masking.go`, `set.go`), `settingsapi.go`, the GUI keep test, and one line of the clean memo's test (its every-option guard exempts `Aliases`, which changes how a found word goes out, not whether one is found) — see `diff.patch` for the exact list.
