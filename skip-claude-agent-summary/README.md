# skip-claude-agent-summary

Claude Code asks a model for a sub-agent's progress ("Describe your most recent action in 3-5 words") every few seconds of a sub-agent's run, with the sub-agent's whole conversation, for a label in its UI only.

This patch answers those requests in the gateway itself with a fixed line ("Summary is skipped by magpie"), in the Messages API exactly as Claude Code reads a reply (whole or streamed), and sends nothing upstream, so the quota is kept. The request is still recorded in the usage ledger and the Routing page as the AgentSummary it is (`agent_summary_inferred`), answered by magpie and rejected.

Claude Code only: the request must be an Anthropic Messages one from Claude Code's own headers, so Codex and other agents are untouched. No setting: this deployment always skips them.

Touched upstream files: `gateway.go` (request entry), `observe.go` (the AgentSummary detector), `codex_titles.go` (`answeredHere`'s kind fallback) — see `diff.patch`.
