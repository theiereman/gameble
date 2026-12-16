---
title: 'The puzzle screen: modal on desktop, screen on phone'
type: 'feature'
ticket: '6'
created: '2026-12-15'
status: 'built'
baseline_revision: 'c2454b015445b097ee4d95e9adeaeebb910f62b8'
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

**Problem:** The puzzle exists as a plain page (`/daily-pixel`, answer field, attempt lines, reveal) with none of the designed experience: no modal, no clock, no odds, no motion, no end state with the capsule.

**Approach:** Build the screen as the `### Daily Pixel` sections of DESIGN.md and EXPERIENCE.md describe it: the wide `.modal` over the hub on desktop and tablet, its own screen on a phone, one root Stimulus controller with its state module in `app/frontend/lib/daily_pixel.ts`, server-rendered HTML only.

## Boundaries & Constraints

**Always:** the server renders every state and the controller clones `<template>`s; the root controller holds the state module and children talk to it by `dispatch` and outlets; the page chrome only through `gameble:*` events declared in `lib/events.ts`, storage only through `lib/storage.ts`; no `style` attribute in server HTML; the shared components of `docs/design-system.md`; a GET writes nothing; en and fr strings; reduced motion and a browser without `navigator.vibrate` degrade silently; no gauge, bar or percentage is drawn: the screen shows the hour, the next step's time, "Récompense actuelle" and its five odds (the odds the gauge gives now, from `Game::PixelOdds.at(Game::DailyPixel::Clock.gauge(now, date, misses))`), the i tooltip explaining the rule; digits roll as the hour passes and on a miss (odds roll 700 ms), the orange roll down on a miss, the 420 ms shake, vibration on a miss where the browser has it; the end state shows the result, the game's name and cover and the capsule with the Légendaire odds it was drawn at (`Progress#capsule_legendary_odds`), nothing before the end.

**Never:** the share text and community numbers (next story), the hub panel (later story), any Steam address, appid or card id before the game ends, a new JS dependency, markup built in script.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Desktop open | Hub link, viewport above the phone breakpoint | The puzzle in the wide modal over the hub, hub kept under it | No error |
| Phone open | Phone viewport | Its own screen with a back link to the hub | No error |
| Direct visit | GET of the puzzle page | The same screen, usable without the hub | No error |
| Playing | 2 misses, 14:00 Paris | Image of the step, hour and next step time, Récompense actuelle with its five odds at gauge now, three lines free | No error |
| Hour passes | Next step boundary reached while open | Image and digits change without reload | A failed refresh keeps the screen |
| Miss | A wrong pick | Line added with orange mark, digits roll, orange roll down, shake, vibration where available | Refused answer shows its message in the player's language |
| Reduced motion | prefers-reduced-motion | No roll, shake or vibration; state still changes | No error |
| No vibration | `navigator.vibrate` absent | Everything else unchanged | No error |
| Found | Correct pick | End state: result, name, cover, capsule granted with its Légendaire odds | No error |
| Failed | Fifth miss | End state: result, name, cover, no capsule | No error |
| Not ready | Puzzle not yet rendered | The "coming" message, no field | No error |

</frozen-after-approval>

## Code Map

- Existing: `app/controllers/daily_pixels_controller.rb`, `daily_pixel_answers_controller.rb`, `daily_pixel_searches_controller.rb`, `app/views/daily_pixels/`, `app/frontend/controllers/daily_pixel_search_controller.ts`, `app/frontend/styles/daily-pixel.css`, `app/domains/game/app/queries/game/daily_pixel/progress.rb`, `clock.rb`, `pixel_odds.rb`.
- How a modal loads over a screen (a lazy Turbo frame as the profile dialog) and how the hub keeps under it: study the profile dialog (`grep -rn "dialog\|modal" app/views app/frontend/controllers | head`), `docs/design-system.md` (`.modal`, tabs, tooltips), `app/frontend/lib/events.ts`, `lib/storage.ts`.
- A rich screen's pattern: a screen with one root controller and a `lib/<screen>.ts` state module (find one, e.g. the duel or booster screen).
- Tests: `test/controllers/daily_pixel*_test.rb`, `test/frontend_fixtures/` with `assert_html_fixture` (regenerate with `HTML_FIXTURES=write`), `app/frontend/test/` happy-dom mounts, one system test file `test/system/daily_pixel_test.rb`.

## Tasks & Acceptance

**Execution:**
- [ ] Server: the puzzle screen as a frame loadable in the modal and as a full page, the odds panel and clock from the domain, the end state with the capsule, locale keys en and fr
- [ ] Frontend: `lib/daily_pixel.ts` (state: step, odds, attempts, miss, reduced motion, vibrate) with vitest; root controller and children by outlets; modal open from the hub link on desktop and navigation on phone; CSS in the design system's terms
- [ ] Tests: vitest of the digit roll, the miss state, a browser without vibration and reduced motion on a server fixture; controller tests of each state; one system test that plays a miss then a correct answer in the desktop modal and on the phone screen, in fr and en (run only that file)

**Acceptance Criteria:**
- Given a desktop viewport, when the player opens Daily Pixel from the hub, then the puzzle appears in the wide modal over the hub.
- Given a miss, when it is answered, then the line, digits and odds change with the designed motion, or without it under reduced motion.
- Given the game ended, when the screen renders, then the game, cover and capsule with its Légendaire odds show, and before the end none of them is in the HTML.
- Given the repository checks (`npm run format:check`, `lint:css`, `lint:js`, `script/check_markup_apis`, `check_screen_boundaries`, `check_file_sizes`, packwerk, zeitwerk, i18n-tasks missing), when run, then they pass with no allowance grown.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Design Notes

- The odds shown are the ones the capsule would get now; the odds the capsule actually got come from the play after the grant.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test test/controllers/daily_pixel_answers_controller_test.rb test/controllers/daily_pixels_controller_test.rb app/domains/game/test/daily_pixel_answer_test.rb` -- expected: green
- `npx vitest run app/frontend` on the touched tests, `npm run format:check && npm run lint:css && npm run lint:js` -- expected: pass
- `bin/rails test test/system/daily_pixel_test.rb` (this file only) -- expected: green
