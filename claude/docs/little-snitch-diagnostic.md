# Little Snitch 6.5: diagnostic (read on demand)

Read-only checks. Claude has no sudo: give the user the command to run and wait for the output.

- `"/Applications/Little Snitch.app/Contents/Components/littlesnitch" log-traffic -b "YYYY-MM-DD HH:MM:SS"`: CSV per connection; `denyCount > 0` on the host means a firewall deny.
- `... export-model` (no file argument → JSON to stdout): rules, to see which one matches.
- `... read-preference <key>` / `list-preferences`.

These need `sudo` and the setting Settings > Security > "Allow access via Terminal". Only `littlesnitch log -l 10m` runs without root (debug log). Never run `write-preference`, `restore-model`, `rulegroup`, `profile`, `recrypt-config`, `update-rule-groups` or `capture-traffic`.

In the UI: Network Monitor shows denied rows in red, held connections with a blinking orange rule button; the rule filter next to the search field shows denied connections only, Cmd-K ("From Now") clears the list before reproducing.
