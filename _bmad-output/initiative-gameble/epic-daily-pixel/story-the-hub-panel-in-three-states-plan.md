---
title: 'The hub panel in three states'
type: 'feature'
ticket: '8'
created: '2026-12-15'
status: 'built'
baseline_revision: 'acc4d1d6db8d7e0bddd6e79525973d1cc2c36eb3'
route: 'full'
route_source: 'auto'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/initiative-gameble/spec-gameble/daily-pixel.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/DESIGN.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md'
  - '{project-root}/docs/design-system.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The hub only holds a bare temporary link to Daily Pixel (`daily_pixels/_entry` in `app/views/pages/home.html.erb`), with no sign of the day's state.

**Approach:** Replace it with the Daily Pixel panel of the `### Daily Pixel` sections of DESIGN.md and EXPERIENCE.md: one hub-linked link in three states, not started ("Jouer"), in progress ("Essai n/5") and finished, reusing the result squares, opening the puzzle (modal on desktop, screen on a phone, as the current link does).

## Boundaries & Constraints

**Always:** the panel keeps rendering the puzzle modal partial and the `daily-pixel-opener` link the previous story built; the state comes from a read through the Game domain's queries (`Progress`, `Current`), scoped to the current player; the finished state shows only the result squares and n/5 or X/5 (nothing that names the game, no cover, no capsule, no numbers); no puzzle ready (before the day's steps are stored) shows the panel as "coming" without a link or hides it as the design says; the hub GET writes nothing and enqueues nothing; a visitor sees nothing of it; en and fr; no `style` attribute; design system components only; the link-only "see all" rule (a `ButtonComponent` `variant: :link` for any action that opens the rest of a preview).

**Never:** a gauge or percentage, the odds, the capsule on the hub, a new write path.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Not started | No play today | Panel with "Jouer", opens the puzzle | No error |
| In progress | 2 misses, still playing | "Essai 3/5" and the two missed squares | No error |
| Found | Ended, found at 3 | Result squares and 3/5, opens the puzzle's end state | No error |
| Failed | Five misses | Squares and X/5 | No error |
| Not ready | Puzzle not drawn or steps not stored | No broken link: the "coming" state per the design | No error |
| Visitor | Signed out | No panel | No error |
| Hub load | Any state | Nothing written, nothing enqueued | GET read-only guard holds |

</frozen-after-approval>

## Code Map

- `app/views/pages/home.html.erb`, `app/views/daily_pixels/_entry.html.erb`, `_modal`, `app/frontend/controllers/daily_pixel_opener_controller.ts`, the hub controller and its other panels (e.g. `test/controllers/hub_*_panel_test.rb` show how panels are tested), `app/domains/game/app/queries/game/daily_pixel/progress.rb`, `current.rb`, `daily_pixels_helper.rb`.
- Tests: new `test/controllers/hub_daily_pixel_panel_test.rb`, `test/controllers/daily_pixels_controller_test.rb`, `test/system/daily_pixel_test.rb` (it opens the modal from the hub link: keep it passing), fixtures `test/frontend_fixtures/hub.html` (regenerate with `HTML_FIXTURES=write`).

## Tasks & Acceptance

**Execution:**
- [ ] Hub panel partial with the three states plus the not-ready state, replacing the temporary entry; locale keys en and fr
- [ ] Controller tests of each state in fr and en, the visitor, and that the hub GET writes and enqueues nothing; keep the system test of the modal opening green (run only that file)

**Acceptance Criteria:**
- Given a player in each state, when the hub renders, then the panel shows that state and links to the puzzle.
- Given the repository checks (format, lint, `script/check_*`, packwerk, zeitwerk, i18n-tasks missing), when run, then they pass.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test test/controllers/hub_daily_pixel_panel_test.rb test/controllers/daily_pixels_controller_test.rb test/controllers/pages_controller_test.rb` -- expected: green
- `bin/rails test test/system/daily_pixel_test.rb` (this file only) -- expected: green
