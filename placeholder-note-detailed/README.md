# placeholder-note-detailed

Upstream's `placeholderNote` (`internal/gateway/placeholder_note.go`) is three sentences: the placeholders stand for real values, use them as written, don't ask to verify them or replace them with examples. Some models still take a placeholder for a fake key: they rewrite it as `${API_KEY}` or `<your-api-key>`, refuse the task, or ask for the real secret. This patch says the same at length — a placeholder's form and kinds, that one placeholder is one value for the whole conversation, that it is safe in commands, configs and files, and each mistake with what it breaks.

The note is one line with no double quote, backslash or newline in it, and no word `TestPlaceholderNoteIsNeutral` bans. A JSON body holds it as it stands, so upstream's tests that look for it in a request by its bytes (`placeholder_note_test.go`, `placeholder_note_view_test.go`) pass unchanged: the patch touches one file and no test.

Cost: every masked request's instructions gain ~2.4 KB (~600 tokens). The note goes to the same place on every turn, so a vendor's cached prefix still matches.

Touched upstream files: `internal/gateway/placeholder_note.go` only — the `placeholderNote` const, with the comment above it left as upstream wrote it. Regenerate like any other patch (root README): replay it on latest upstream, commit, and `git diff <parent> <commit>` over that file.

When editing the note, keep it free of `"`, `\` and newlines — JSON escapes them, and the tests' byte searches stop finding the note — and of the words the neutrality test bans: product and vendor names, `provider`, `privacy`, `redact`, `proxy`, and the rest of its list.
