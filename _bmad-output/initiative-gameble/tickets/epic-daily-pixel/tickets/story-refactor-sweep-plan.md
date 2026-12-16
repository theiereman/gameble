---
title: 'Refactor sweep'
type: 'refactor'
ticket: '10'
created: '2026-12-15'
status: 'built'
baseline_revision: '1d1b9c39fb5c357eb65605e740bc22ba858bcf30'
route: 'full'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-daily-pixel/epic-daily-pixel.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Nine stories of the Daily Pixel epic were built one after the other; the code they left carries duplication, narrating comments and leftovers.

**Approach:** Clean only the Daily Pixel code, with no behaviour change: the files this epic added or changed since commit `ea0df0573` (`git diff --name-only ea0df0573..HEAD`, keep what concerns daily pixel, pixel capsule, pixel steps and the pixel panel/figures).

## Boundaries & Constraints

**Always:** behaviour, markup and locale text stay identical; remove comments that restate the code (AGENTS.md: comments only for an external constraint, in one line; keep the TypeScript IME comment and the `# ` lines that state a real external constraint); remove duplication between the daily pixel partials, helpers, queries and tests where it shrinks the code; keep files within `script/check_file_sizes` limits; use the domain's public queries across domains; every rule of AGENTS.md; drop leftovers (unused methods, constants, locale keys, helper parameters, fixtures not read by a test) found with a search, not by guess.

**Never:** a behaviour change, a new feature, a migration, a change to the pixel art or theme generated files, an edit of any plan's frozen block, the deferred bad-cover rule.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Same tests | The epic's tests before and after | Same results, same assertions | No error |
| Same markup | Regenerated HTML fixtures | No diff in fixtures | Any fixture diff means a behaviour change: undo it |
| Checks | The repository checks | All pass | No error |

</frozen-after-approval>

## Code Map

- Daily Pixel files under `app/domains/game/app/**/daily_pixel*`, `app/domains/game/app/models/game/pixel_*.rb`, `app/domains/catalog/**/pixel*`, `card_search*`, `app/controllers/daily_pixel*`, `app/views/daily_pixels/`, `app/helpers/daily_pixels_helper.rb`, `app/frontend/**/daily_pixel*`, `app/frontend/styles/daily-pixel*.css`, `app/controllers/back_office/daily_pixels_controller.rb`, and their tests.

## Tasks & Acceptance

**Execution:**
- [ ] Remove restating comments and leftovers in those files
- [ ] Merge duplicated test helpers and view fragments
- [ ] Run the epic's tests and the repository checks; the HTML fixtures must not change

**Acceptance Criteria:**
- Given the cleanup, when the epic's tests, vitest, `script/check_*`, packwerk, zeitwerk, rubocop and the format and lint checks run, then all pass and `git status` shows no fixture change.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test` on every daily pixel test file, `npx vitest run` on the daily pixel tests, `bundle exec packwerk check && bin/rails zeitwerk:check && bundle exec rubocop` on the touched files
