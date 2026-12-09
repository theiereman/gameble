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

1. Check the CI run of c34d6c188 (the market as its own package and the token fixture fix). Its market system tests and brakeman were not run locally before the push.
2. System tests, batch 4 of `_bmad-output/initiative-gameble/plan-system-tests-to-lighter-layers.md`: built on branch `wip/system-tests-batch-4` (one commit, 17 booster system tests to happy-dom vitest, 178 to 161), not on develop. It regenerated `booster_page.html`: on a conflict take develop's and regenerate. Verify with the full suite and the booster system files, then cherry-pick.
3. System tests, batch 5 of the same plan. Also open: the entrust "desktop flow previews the batch" test (its over-cap line has no lighter test yet); the booster tests that need a second held capsule or an empty bank fixture; a vitest of `next_page_controller` before the scroll tests can go.
4. The web layer and the tests still use domain models directly: about 2,460 entries in the root `package_todo.yml`. Needs its own ticket.
5. For the lanes duel branch: `live_duel_test.rb` failed once at random (StaleElementReferenceError); the duel and deck system tests were not converted; the market step changed one line in `accept_challenge.rb` and `challenge_from_trade.rb` (`MarketPort.tied_accounts`).
6. Production: run `db:migrate`; run the avatar choices backfill before merging `hold/avatar-choices-reader`; in a later release drop `reachable_until`, `archive_cap_*`, `epic_slug`, the no-op jobs and the market job aliases.
