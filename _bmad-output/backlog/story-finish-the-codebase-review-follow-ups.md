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

1. System tests: done outside the duel and deck screens, 132 to 105 (68 outside them; the plan says what keeps each in the browser). A vitest run once reported 4 errors with every test passing (not reproduced); the two-capsule booster test of `booster_flow` has a 20 s timeout.
2. The web layer is done and the domain tests live in their packages (see the sibling story): 1283 package todo entries remain, mostly from controller tests, domain tests and `test/support`.
3. For the lanes duel branch: `live_duel_test.rb` failed once at random (StaleElementReferenceError); the duel and deck system tests were not converted; the market step changed one line in `accept_challenge.rb` and `challenge_from_trade.rb` (`MarketPort.tied_accounts`).
4. Production: run `db:migrate`; run the avatar choices backfill before merging `hold/avatar-choices-reader`; in a later release drop `reachable_until`, `archive_cap_*`, `epic_slug`, the no-op jobs and the market job aliases.
