---
title: 'The template library is stored by situation and register'
type: feature
ticket: '3'
created: '2026-12-16'
status: built
baseline_revision: '467353408bd005082f028360658846357b03827f'
route: full
route_source: pinned
risk: medium
review: quick
review_source: pinned
lenses_ran: [self-review]
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Traces:** R3

**Problem:** The reviewed French templates exist only as planning drafts; nothing stores them by situation and register or fills their figures.

**Approach:** Load the 239 templates into `config/locales/fr.yml` under `communications.personal.templates.<situation>.<register>.<mechanism>`, and add a game query that returns the templates of a situation for a locale with their slots filled from `Game::PlayerWeekFacts::Facts`.

## Boundaries & Constraints

**Always:** Texts copied verbatim with `%{slot}` interpolation; the key is the English mechanism name, unique per situation and register; slots pre-formatted by i18n plural keys; a template whose slot is nil is not offered; English has no templates.

**Never:** No selection or no-repeat rule (next ticket), no English templates, no French outside `fr.yml`.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R3-1 | Filled slots | French, facts with all figures | Texts with unit and agreement (aucune capsule, 1 jour, 12e sur 40, -312) | No error expected |
| R3-2 | Missing fact | A slot's fact is nil | Templates using it are not offered | Others still offered |
| R3-3 | English | Locale en | No template | Empty list |
| R3-4 | Invalid text | Digit, unknown slot, over two slots, over 28 words | `violations` names it | Library test fails |

</intent-contract>

## Tasks & Acceptance

**Execution:**
- [x] `config/locales/fr.yml`, `config/locales/en.yml` -- templates (fr) and slot formats (both) -- storage
- [x] `app/domains/game/app/queries/game/personal_templates.rb` -- library, slot filling, violations -- the query
- [x] `app/domains/game/test/personal_templates_test.rb` -- validation of the whole library and slot behaviour
- [x] `config/i18n-tasks.yml` -- dynamic key patterns ignored
- [x] Planning folder -- French drafts deleted, references fixed

**Acceptance Criteria:**
- R3-1..R3-4 as in the matrix; all fourteen situations hold both registers.

## Implementation Notes

- Mechanism identity is the template key. `Game::PersonalTemplates.call(situation, facts, locale:, player:, now:)` returns `Template(situation, register, mechanism, text)`; the agent number is a CRC of player and week start, and the agent slot is nil without a player.
- The serie slot is the broken streak when there is one, else the current streak, nil at zero. `jours` is the account age.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/personal_templates_test.rb` -- expected: green
- `bundle exec i18n-tasks missing && bundle exec i18n-tasks unused` -- expected: clean

## Auto Run Result

Status: built
