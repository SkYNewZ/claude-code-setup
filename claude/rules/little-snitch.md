# Little Snitch (network firewall on this Mac)

A connection with no matching rule is held until the user answers the alert (the caller hangs or times out); a denied one gets a network error. Rules can be temporary, so a command may work now and fail later.
- When a network call fails (timeout, hang, DNS error, connection refused or reset), never say "internet outage", "network is down" or "network is back": say Little Snitch probably blocked or held it, name the process and the host, and ask the user to check the alert or the rule.
- Do not retry in a loop. Retry once after the user says the alert is answered. Call it a real outage only when another process reaches the same host or the error clearly comes from the remote server (HTTP 4xx/5xx, TLS certificate error).
- Diagnostic commands and UI hints: `~/.claude/docs/little-snitch-diagnostic.md`.
