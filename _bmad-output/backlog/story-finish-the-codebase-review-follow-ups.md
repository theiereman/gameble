---
id: story-finish-the-codebase-review-follow-ups
type: story
title: "Finish what the December codebase review left"
parent: none
covers: []
after: []
assignee: ""
refined: false
hitl: true
risk: low
estimate: ""
---

## What is left

1. System tests, batch 5 of the same plan. Also open: the entrust "desktop flow previews the batch" test (its over-cap line has no lighter test yet); the booster tests that need a second held capsule or an empty bank fixture; a vitest of `next_page_controller` before the scroll tests can go.
2. The web layer and the tests still use domain models directly: about 2,460 entries in the root `package_todo.yml`. Needs its own ticket.
3. For the lanes duel branch: `live_duel_test.rb` failed once at random (StaleElementReferenceError); the duel and deck system tests were not converted; the market step changed one line in `accept_challenge.rb` and `challenge_from_trade.rb` (`MarketPort.tied_accounts`).
4. Production: run `db:migrate`; run the avatar choices backfill before merging `hold/avatar-choices-reader`; in a later release drop `reachable_until`, `archive_cap_*`, `epic_slug`, the no-op jobs and the market job aliases.
