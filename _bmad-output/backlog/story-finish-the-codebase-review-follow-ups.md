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

1. System tests, batch 5: partly done, 161 to 132. Not examined: trades and trade suggestion boards, friends, feed reactions, trade updates, share card, back office, card detail art loader, the filter half of the bottom sheet test, the phone unfold in custom sets, and the merge into one journey per screen. A vitest run once reported 4 errors with every test passing (not reproduced); the two-capsule booster test of `booster_flow` has a 20 s timeout.
2. The web layer is done and the domain tests live in their packages (see the sibling story): 1379 package todo entries remain, mostly from controller, domain and system tests.
3. For the lanes duel branch: `live_duel_test.rb` failed once at random (StaleElementReferenceError); the duel and deck system tests were not converted; the market step changed one line in `accept_challenge.rb` and `challenge_from_trade.rb` (`MarketPort.tied_accounts`).
4. Production: run `db:migrate`; run the avatar choices backfill before merging `hold/avatar-choices-reader`; in a later release drop `reachable_until`, `archive_cap_*`, `epic_slug`, the no-op jobs and the market job aliases.
