---
title: 'The war pack kind'
type: feature
ticket: '11'
created: '2026-12-16'
status: built
baseline_revision: '0e2cb4af48b2dae3d9cdbc53b2eda5e18403cd39'
route: full
route_source: auto
risk: high
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md
  - _bmad-output/initiative-gameble/ux-gameble/DESIGN.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R6

**Problem:** The war capsule has no pack kind, so no later grant can create one and the booster screen has no violet tower origin for it.

**Approach:** Add the `war` kind beside `pixel` in every list that names kinds, shipped as expand migrations with the replaced checks added NOT VALID then validated, with the violet tower art and token, and a draw of three cards at the weekly reward odds with one Epic or better.

## Boundaries & Constraints

**Always:** the kind checks are replaced, not extended: the new check is added NOT VALID, validated, the old dropped; a war capsule holds 3 cards and waits in the special reserve; one test opens a pack of every `Pack.kinds` value.

**Never:** granting a capsule (SettleWar grants nothing; the per-member grant is a later entry of the epic); a `tribute` kind (unapproved); editing pixel art by hand.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R6 | A war pack of three cards | insert kind war, 3 cards | stored, listed in the special reserve | no error |
| R6 | A war pack of two or five | insert kind war, 2 or 5 cards | refused by the card-count check | StatementInvalid |
| R6 | A fixture war capsule opened on the booster screen | special reserve, one war pack | violet origin, label, three cards, one Epic or better | no error |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/models/game/pack.rb` -- enum and `WAR_SIZE`
- `app/domains/game/app/models/game/draw_odds.rb` -- `WAR = REWARD`
- `app/domains/game/app/models/game/reward_draw.rb` -- the shared draw routine, now sized and odds-parameterised
- `app/domains/game/app/models/game/luck_odds.rb`, `fortune.rb` -- war expectation over three cards, `war_packs` column
- `app/domains/game/app/queries/game/reserve.rb` -- special reserve kinds
- `db/migrate/20261216140000_*`, `20261216140001_*` -- expand then validate; `db/schema.rb` regenerated
- `script/pixel_art/origin_canisters.mjs` -- the tower emblem and violet band; `tokens.css`, `booster-canister.css`, `booster-capsule.css`, `booster_render*.ts`, `boosters/_capsule.html.erb`, locales -- origin colour, label, names
- `public_profiles/_fortune_odds.html.erb` -- the profile odds view lists every fixed-odds kind, so it gains a war row with no change of its own

## Tasks & Acceptance

**Execution:**
- [x] migrations, schema -- add `game_fortunes.war_packs`, replace the three checks NOT VALID, validate
- [x] game domain lists -- enum, size, odds, expectation, reserve, fortune column, shared draw
- [x] origin art, token, styles, strings, locales, fixtures
- [x] tests -- every kind opens, schema checks, expectation by simulation, fortune, vitest, booster system test

**Acceptance Criteria:**
- R6: WHEN a pack of every `Pack.kinds` value is opened, the system shall open each from its reserve with its kind's card count
- R6: WHEN a war capsule is opened through the booster screen, the system shall show the violet origin and three cards, one Epic or better

## Implementation Notes

- The tower grid and its colours come from DESIGN.md; the band ramp (top, second, stripe, edge) is derived from the violet body and shade [ASSUMPTION].
- The war row of the profile odds view shows at zero, like the duel row.

## Plan Change Log

## Review Triage Log

- medium, patch: war origin text in the violet token reads under 4.5:1 -- the war text colour rule removed, default text colour kept.
- medium, deferred to report: schema.rb carries a regenerated ledger-index text -- Postgres 18 emits it, HEAD's line predates it; left as regenerated.
- false: same-name check replacement window -- the pixel kind shipped the same way, and the validation follows at once.
- low, rejected: system test epic assertion is by construction -- the draw is covered by the simulation test.
- low, rejected: pack_of sized by BONUS_SIZE -- the helper already does so for duel and pixel.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/pack_kinds_test.rb app/domains/game/test/pack_test.rb app/domains/game/test/luck_odds_test.rb app/domains/game/test/fortune_test.rb` -- expected: pass
- `node script/pixel_art/export.mjs --check` -- expected: up to date
