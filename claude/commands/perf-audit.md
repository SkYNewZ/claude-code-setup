---
description: Audit app performance and perceived speed, ranked by user impact (read-only)
argument-hint: [optional focus area or path]
---

Audit this app's performance and perceived speed. Investigate, prove with evidence (measurements, file:line), and rank findings by user impact. Change nothing until I choose.

$ARGUMENTS

Challenge each of these. Drop what doesn't apply, add what I missed:

- Does the user ever stare at a blank screen? Where would skeletons or optimistic updates change how fast it feels?
- Are images and fonts the right format, size and loading strategy? Is anything below the fold loaded eagerly?
- Is any API call duplicated, serial when it could be parallel, uncached, or missing a timeout? Does search fire on every keystroke?
- Which queries are N+1, unindexed, or select more than needed? Is connection pooling in place? How far are the servers from the database?
- What slow work blocks a request that a background job could own?
- Is anything that could be static or cached being computed per request? Are hot data and the browser/CDN caches actually working?
- Is the JS bundle bigger than any single page needs? Which dependencies earn their weight? Are third-party scripts blocking the page?
- Which components re-render without reason? Which long lists render every row?
- Do AI responses stream, or does the user wait for the full answer?
- Would one instance survive a traffic spike? What breaks first?
- Do we know how real users on slow phones and networks experience this, or are we guessing?

Finish with: the 5 changes with the best impact/effort ratio, what you could not verify, and what you would measure before and after.
