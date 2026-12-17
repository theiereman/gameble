---
title: 'Refactor sweep'
type: refactor
ticket: '8'
created: '2026-12-17'
status: built
baseline_revision: 'a45f2ec2574b3ad92b07a8d0e0879fe77b61ad06'
route: oneshot
route_source: auto
risk: low
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - docs/design-system.md
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The war epic left dead styles (the squad page's first war panel rules, which still leak `flex-direction: column` into the PALMARÈS rows, and three war.css rules that change nothing) and the same war rules written in several places: the front list in six, who won a war in three, the settled filter and the opponent lookup in two each, the unpaired reason and its line in two each, the tiebreak label written out beside its helper. A change to any of those rules would have to find every copy.

**Approach:** Delete the dead rules and give each repeated rule one home that the copies call (`WarFigures::FRONTS`, `SquadWarSide#won?`, `SquadWar.settled`, `SquadWar#opponent_of`, `CurrentWar.unpaired_reason`, `war_unpaired_line`, `squad_war_tiebreak`), rename the squad page's `_war` partial to `_unpaired` after what it shows, and drop a guard `WarDuelTiming.too_late?` already holds. No copy, route, migration, schema or test changes; output is the same except the PALMARÈS row, which now lays out as the row its own rule and DESIGN.md describe.

</intent-contract>

## Implementation Notes

- Oneshot: about 60 changed lines across a dozen files, each change mechanical (a deletion, or a copy replaced by a call to one definition).
- Scope came from the three plans with notes (entries 5, 6 and 11; the others are stubs), the epic's commits on `feature/squads` (b133c2c8a to 75cc7dfce) and the squads sweep's hand-over (the dead war rules of `squad.css`). `deferred-work.md` holds no entry whose plan is in this epic, so none was settled.
- The first `.squad__war` block (the squad page's war panel from the pairing entry, replaced by `war.css`) still applied `flex-direction: column` to the PALMARÈS rows, since the record's own `.squad__war` rule sets no direction; with it gone each row is the 56px row of crest, name and outcome its rule and DESIGN.md describe. The only visible change of the sweep.
- `SquadWarSide#won?` reads `war`, already loaded where it is called (`includes(:war)` in the record and the export, the inverse of `war.sides` in the bell), so the query counts are unchanged; `SquadWar#opponent_of` replaces the two identical opponent lookups with the same two queries.
- `war_unpaired_line` writes both `wars.unpaired.*` keys literally; the squad partial `_war` became `_unpaired` (it renders only the unpaired note).
- Left out on purpose: `CurrentWar.for` run twice per squad page (load_squad and `WarBoard.for`; saving it changes `WarBoard.for`'s signature), the war-window and `left_at: nil` filters of `WarBetween` and `WarSeat` (`Departure` writes through `WarSeat`'s relation), the two counted-duel filters (`IS DISTINCT FROM 'removed'` against `where.not`, which differ on a NULL ending), the live-seat query in three places (older than the epic), the names widened by the epic (`picked_friend`, `ReachableFriends`, `friend_token`), the unused `war-roster__figure` class and the tiebreak's `squad__war-week` class (markup and fixtures would change), the two `PlayerDirectory` present-player reads (a handler and a query, two lines each), and the war-pack plan's deferred `db/schema.rb` ledger-index line (schema is out of bounds).
- Not cleanup, reported for the author: the bell promises the capsule to any winner with no `left_at`, while `GrantWarCapsule` also refuses a banned or deleted player and the no-season case; `heal_banks_job_test.rb` has no war-pack case.
- Files touched: `squad_war.rb`, `squad_war_side.rb`, `current_war.rb`, `war_board.rb`, `war_figures.rb`, `war_verdict.rb`, `war_record.rb`, `squad_notices.rb`, `export_of.rb`, `squads_controller.rb`, `wars_helper.rb`, `duel_challenge.rb`, `squads/show.html.erb`, `squads/_war.html.erb` renamed `_unpaired.html.erb`, `wars/_panel.html.erb`, `config/i18n-tasks.yml`, `wars/_roster.html.erb`, `wars/show.html.erb`, `squad.css`, `war.css`. No test edited; `ruby -c` and prettier on the changed files only.

## Plan Change Log

## Review Triage Log

### 2026-12-17 — Review pass
- verdicts: 2 findings — high 0, medium 0, low 2, false 0, maybe-false 0
- findings:
  - `[low]` `[patch]` `config/i18n-tasks.yml` still ignored `wars.unpaired.*` as unused although `war_unpaired_line` now names both keys literally and no dynamic lookup of them remains, so a dead unpaired key would go unreported — patched: `unpaired` dropped from the ignore line and its comment.
  - `[low]` `[patch]` `@sat_out` in `SquadsController#show` and `squads/show.html.erb` holds `unpaired_reason`, which is also `:odd` for a squad that never sat out — patched: renamed `@unpaired_reason`, output unchanged.

## Verification

**Commands (left to the coordinator):**
- `bin/rails test app/domains/game/test/squads test/domains/game/wars_controller_test.rb test/controllers/squads_controller_test.rb test/helpers/bell_helper_test.rb test/models/player_export_test.rb test/controllers/war_challenges_controller_test.rb` -- expected: green
- `bin/rails test test/system/war_screen_test.rb test/system/squad_page_test.rb` -- expected: green
- `npm run lint:css && npm run format:check` -- expected: pass
- `bundle exec i18n-tasks unused && bundle exec i18n-tasks missing` -- expected: no key reported
- `bin/ci`, `npm run test:js` and `bin/rails zeitwerk:check` -- expected: pass

## Auto Run Result

Status: built

- Summary: behaviour-preserving sweep of the squad-wars epic. Dead styles removed (the squad page's first war panel rules in `squad.css`, three no-op rules in `war.css`); each repeated war rule has one home: the front list (`WarFigures::FRONTS`, used by the board, the verdict and the roster view), who won (`SquadWarSide#won?`), the settled filter (`SquadWar.settled`), the opponent lookup (`SquadWar#opponent_of`), the unpaired reason (`CurrentWar.unpaired_reason`) and its line (`war_unpaired_line`), the war screen's tiebreak label (`squad_war_tiebreak`); the squad partial `_war` renamed `_unpaired`; a guard `WarDuelTiming.too_late?` already holds dropped from `DuelChallenge#too_late?`.
- Files changed: see Implementation Notes.
- Review: one quick lens, 2 findings (both low, both patched). Nothing deferred, nothing rejected. No `deferred-work.md` entry belongs to this epic, so none was settled.
- Follow-up review recommended: false (two low patches).
- Verification: by inspection of the diff (each replacement compared with the code it replaces, association loading for `won?`, CSS specificity and cascade for each removed rule); `ruby -c` and prettier on the changed files. The Verification commands were not run in this session: the coordinator runs them in this worktree.
- Residual risks: the PALMARÈS rows change layout (column to row), the one visible change; `squad_page_test.rb` does not open the record tab, so a look at a squad with a settled war confirms it.
