---
title: 'The day''s figures for the author'
type: 'feature'
ticket: '9'
created: '2026-12-15'
status: 'built'
baseline_revision: '62cbdda87144e05e06a22369b6d9971566025e2d'
route: 'full'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/initiative-gameble/spec-gameble/daily-pixel.md'
  - '{project-root}/docs/design-system.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The author cannot see how Daily Pixel is doing: no count of a day's players, finders or failures.

**Approach:** The back-office shows each day's Daily Pixel players, finders and failures (finders by number of attempts too if the existing figures allow it cheaply), as a short list of the recent days, placed beside the existing Légendaire backlog indicator (find it: `app/controllers/back_office/cards_controller.rb` and its view), through a read-only query of the Game domain and the back-office's existing patterns (policies, tabs, panels).

## Boundaries & Constraints

**Always:** counts only, no player identity; a Pundit policy on the action, staff only (moderator and administrator as the neighbouring back-office pages do), a player and a visitor refused as they are there; the back-office controllers read through domain queries and never write; a GET writes nothing; en and fr; no `style` attribute; design system components.

**Never:** a write path, a player list, the puzzle's game name for a day still running (a day's game may be named for past days only if the neighbouring pages show such names; otherwise omit it), any change to the player-facing screens.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Days with plays | Plays over several days | One row per day, latest first: players, finders, failures | No error |
| Playing | A play not ended | Counted as a player only | No error |
| No plays | Empty table | An empty state | No error |
| Staff | Moderator or administrator | The figures | No error |
| Others | Player or visitor | Refused as other back-office pages | Redirect or 404 as the neighbours |

</frozen-after-approval>

## Code Map

- `app/controllers/back_office/` (base_controller, cards_controller, duels_controller for a light read-only page), `app/views/back_office/`, `config/routes/back_office.rb`, the back-office policies and tests (`test/controllers/back_office/`), `app/domains/game/app/queries/game/daily_pixel/day_numbers.rb` (the day's counts for one puzzle) and `models/game/pixel_play.rb`, `pixel_puzzle.rb`.
- Tests: a controller test beside the neighbours listing a day's figures for staff and refusing a player and a visitor, a domain test of the per-day counts.

## Tasks & Acceptance

**Execution:**
- [ ] Domain query: per-day players, finders, failures for the last days
- [ ] Back-office action, policy, route, view, locale keys en and fr, navigation entry if the neighbours have one
- [ ] Tests as above

**Acceptance Criteria:**
- Given staff, when they open the figures, then each recent day lists its players, finders and failures.
- Given a player or a visitor, when they request it, then they are refused.
- Given the repository checks (format, lint, `script/check_*`, packwerk, zeitwerk, i18n-tasks missing), when run, then they pass with no new package_todo entry.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test` on the touched controller and domain tests -- expected: green
