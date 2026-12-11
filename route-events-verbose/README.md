# route-events-verbose

Upstream's route-events feed is anonymous by design (#3387): `routeActivity` carries no session id, and a reply's running bytes/token counts (`live.go`) are told to the GUI's trace alone — never over HTTP.

This patch opts this deployment in:

- `routeActivity` gains `session`/`kind` and the running `bytes`/`contentAt`/`estTok`;
- `trace.liveBytes` broadcasts a `route_progress` event on the SSE stream at most once every 500 ms while a reply streams (never kept in the ring, so reconnects take a snapshot instead of replaying progress).

The consumer is the local magpie-status daemon. The one test change renames a fixture's session id so the existing privacy assertions (private account/email/folder/error) keep passing while the session itself is told on purpose.

Touched upstream files: `route_events.go`, `trace.go`, `route_events_test.go` (see `diff.patch`).
