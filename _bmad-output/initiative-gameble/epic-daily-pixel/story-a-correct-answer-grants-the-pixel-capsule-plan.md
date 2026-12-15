---
title: 'A correct answer grants the Pixel capsule'
type: 'feature'
ticket: '5'
created: '2026-12-15'
status: 'built'
baseline_revision: '54575cb546b8f8dd5fcd112351afe60d188d192b'
route: 'full'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/initiative-gameble/spec-gameble/daily-pixel.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A correct answer ends the game but gives nothing: the Pixel capsule kind exists and no operation grants it.

**Approach:** Make `Game::DailyPixel::Answer` grant one Pixel capsule on the correct answer, in the same transaction, at the odds the gauge gives at that moment, keep those odds on the play, and have the pack healing redraw an unopened Pixel capsule at them.

## Boundaries & Constraints

**Always:** one capsule per player and day (the play row is unique); the gauge is read from `Clock.gauge` with the misses before this answer, at the answer's `now`; the capsule is 3 cards from the whole published pool, special reserve, available at once; it is created under the player's bank lock with `capsule_pack_id` and `capsule_odds` set in the same transaction; the answer's event carries the odds so the fortune counts the capsule at them (`LuckOdds.table`); a refused or failed answer grants nothing; expand-only migrations (foreign key `NOT VALID` then validated, unique index concurrently in its own migration).

**Never:** a capsule for five misses or for a replay; odds recomputed after the grant, from the gauge or from `PIXEL_TOP`; the end-state screen, share and community numbers (later stories); a change to other pack kinds' odds.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Early find | Correct on the first attempt before 7:00 Paris | One Pixel capsule at the top odds, in the special reserve | No error |
| Mid-day find | Correct at 14:00 Paris, first attempt | Capsule at gauge 5 000 | No error |
| After misses | Correct at 7:00 after 2 misses | Capsule at gauge 5 000 | No error |
| Late find | Correct at 21:00 or later | Capsule at the floor odds | No error |
| Fifth attempt | Correct on the fifth attempt | Capsule at the floor odds | No error |
| Five misses | Fifth wrong answer | No capsule, `capsule_pack_id` nil | No error |
| Replay | Another answer once the play ended | Refused, nothing granted | `Failure(:finished)` |
| Odds kept | Capsule granted, then the constant or the clock changes | `capsule_odds` unchanged | No error |
| Healing | Unopened Pixel capsule of an earlier season at a new publication | Redrawn in the published season at the stored odds, same kind, availability | No error |
| Fortune | A found play | `pixel_packs` and expected luck count the capsule at its odds | No error |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/daily_pixel/answer.rb` -- `record` is where a found answer grants; `lock_bank` and the bank lock helpers in `operations/game/operation.rb`; `operations/game/collect_daily_bonus.rb` -- the pack-creating pattern (`Pack.create!`, event, `Failure`); `models/game/duel_capsule.rb` -- `Pack.row` and `Draw.pack` for a pack of a kind.
- `app/domains/game/app/models/game/pixel_odds.rb`, `daily_pixel/clock.rb` (`gauge`), `draw_odds.rb`, `draw.rb`, `draw_pool.rb`, `luck_odds.rb` (`table(odds, size)`), `pack.rb` (`PIXEL_SIZE`).
- `app/domains/game/app/models/game/pixel_play.rb`, `queries/game/daily_pixel/progress.rb` -- expose the capsule's odds to a finished game.
- Fortune crediting for a granted pack: the handlers beside `Game::DailyBonusCollected` and `Game::DailyPixelAnswered` in `app/domains/game/app/handlers`, and `models/game/fortune.rb` (`contribution_of`); pass the odds from the event.
- `app/domains/game/app/jobs/game/heal_banks_job.rb`, `models/game/pack_redraw.rb` -- the redraw of unopened special packs; a Pixel capsule redraws at its play's `capsule_odds`.
- `db/migrate/20261215100000_create_game_daily_pixel_plays.rb` and the 61.4 migrations -- style; `app/domains/game/test/daily_pixel_answer_test.rb`, `heal_banks_job_test.rb`, `fortune_test.rb`, `support/game_packs.rb`, `support/daily_pixel_records.rb`.

## Tasks & Acceptance

**Execution:**
- [ ] `db/migrate/*_add_capsule_to_game_daily_pixel_plays.rb` (`capsule_pack_id` bigint, `capsule_odds` jsonb), a validating migration for the foreign key to `game_packs`, a concurrent unique index in its own migration; regenerate `db/schema.rb` as AGENTS.md says
- [ ] `Answer` and `PixelPlay` -- grant on a found answer per the matrix; the event carries the odds and the pack token
- [ ] Fortune handler -- credit the capsule at the event's odds
- [ ] `HealBanksJob` and `PackRedraw` -- redraw a Pixel capsule at its stored odds
- [ ] `Progress` -- the capsule's Légendaire odds and whether it was granted, once the play has ended
- [ ] Tests: every matrix row (hour and miss cases by travelling to Paris times, including a daylight-saving date), the pack's kind, size, reserve and cards from the whole pool, healing at stored odds, fortune, no grant on a refused answer

**Acceptance Criteria:**
- Given a player who finds the game at 8:00 Paris after one miss, when the answer is recorded, then one Pixel capsule of 3 cards waits in their special reserve and the play holds its odds.
- Given the play has ended, when the same player answers again, then nothing is granted and no second pack exists.
- Given `bundle exec packwerk check`, `zeitwerk:check` and the repository's `script/check_*`, when run, then they pass with no new `package_todo.yml` entry.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

- The gauge counts the misses before the found answer, so a find on the fifth attempt (four misses) is at the floor.
- The play row, not the pack, keeps the odds: the pack table stays unchanged, and healing finds the play through `capsule_pack_id`.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test app/domains/game/test test/controllers/daily_pixels_controller_test.rb test/controllers/daily_pixel_answers_controller_test.rb` -- expected: green
- `bundle exec packwerk check && bin/rails zeitwerk:check && script/check_operation_steps && script/check_cross_domain_writes && script/check_file_sizes && bundle exec rubocop` -- expected: no offence
