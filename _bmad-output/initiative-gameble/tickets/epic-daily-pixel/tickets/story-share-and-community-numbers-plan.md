---
title: 'Share and community numbers'
type: 'feature'
ticket: '7'
created: '2026-12-15'
status: 'built'
baseline_revision: '5da2bb69c239eba25a6da0cbdaab1a64c999cffd'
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
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A finished game shows its result but offers no way to share it and none of the day's community numbers.

**Approach:** Once a player's own game has ended, the puzzle screen builds the result squares, offers a spoiler-free share text through the existing share controller, and shows the day's numbers (found at 1 to 5 attempts, failed). Use the `### Daily Pixel` sections of DESIGN.md and EXPERIENCE.md for the squares, copy and layout.

## Boundaries & Constraints

**Always:** the numbers come from a read-only query of the Game domain over the day's plays (counts only, no player identity, no token, no id); they appear only to a player whose game has ended (and never in the HTML before); the share text holds the date, the result line (attempts as squares and n/5 or X/5) and the site address, and no game name, cover, studio, year, rarity or capsule; share goes through the existing share Stimulus controller and its patterns (find how other screens share: clipboard / Web Share), nothing new in browser storage; en and fr; server renders all HTML; a GET writes nothing; server HTML has no `style` attribute and no markup is built in script.

**Never:** the hub panel, the back-office figures, a new share endpoint that writes, any hint of the capsule or game in the share text.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Found at 3 | Game ended, 2 misses then right | Squares for the lines (misses then the hit), "3/5", share offered | No error |
| Failed | Five misses | Squares all missed, "X/5", share offered | No error |
| Playing | Game not ended | No share, no numbers anywhere in the HTML | No error |
| Numbers | After the end | Players who found at 1, 2, 3, 4 or 5 attempts and who failed, today's puzzle only | Zero counts show 0 |
| Alone | Only this player played | The numbers show this player's own result | No error |
| Share text | Either result | Date, result line, address; fr and en; no game name, cover or capsule | No error |
| Other days | A previous puzzle's plays | Never counted in today's numbers | No error |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/daily_pixel/progress.rb`, `current.rb`, `models/game/pixel_play.rb`; add a read-only query beside them (e.g. `Game::DailyPixel::DayNumbers`).
- `app/views/daily_pixels/` (the end state partial), the share Stimulus controller (`grep -rn "share" app/frontend/controllers app/views | head`), `config/locales/{en,fr}.yml`, `app/frontend/styles/daily-pixel.css`.
- Tests: `test/controllers/daily_pixels_controller_test.rb`, `app/domains/game/test/daily_pixel_answer_test.rb` or a new domain test, fixtures `test/frontend_fixtures/` (regenerate with `HTML_FIXTURES=write`).

## Tasks & Acceptance

**Execution:**
- [ ] Domain query of the day's numbers; `Progress` carries the result squares data
- [ ] End state: result squares, share control, numbers; locale keys en and fr
- [ ] Controller tests: the share text carries no game name, cover or capsule, the numbers are absent before the end and present after, in fr and en; a domain test of the counts incl. other days and zero

**Acceptance Criteria:**
- Given an ended game, when the screen renders, then the squares, the share and the numbers show; given a playing game, none is in the HTML.
- Given the repository checks (`npm run format:check`, `lint:css`, `lint:js`, `script/check_markup_apis`, `check_screen_boundaries`, `check_file_sizes`, packwerk, zeitwerk, i18n-tasks missing), when run, then they pass.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test test/controllers/daily_pixels_controller_test.rb app/domains/game/test/daily_pixel_answer_test.rb` -- expected: green
- `npx vitest run` on touched tests, `npm run format:check && npm run lint:css && npm run lint:js`, `bundle exec packwerk check && bin/rails zeitwerk:check` -- expected: pass
