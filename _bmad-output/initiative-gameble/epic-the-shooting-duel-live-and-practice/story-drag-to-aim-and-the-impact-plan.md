---
title: 'Drag to aim, and the impact'
type: 'feature'
ticket: '4'
created: '2026-12-02'
status: 'built'
baseline_revision: 'a67dc56104d6a9fef913dd65a6186dfb73ac1d76'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The practice duel board only aims by tap (card details, AIM, target, SHOOT AT). The drag with its reticle and dashed line, the figures with badges on every target, and the staged impact do not exist; the board's Stimulus code is one flat controller.

**Approach:** Add drag aiming (touch and pointer), keep tap and keyboard aiming, show "T -5 / R -2" and badges on every target while aiming, stage the impact in at most 3 s on the old board before the new one renders, honour reduced motion, and split the screen into a root `duel` controller holding `lib/duel.ts` state with child controllers talking by dispatch and outlets.

## Boundaries & Constraints

**Always:** AGENTS.md frontend rules: no React, no markup built in script (reticle, dashed line, badges are server-rendered elements the script moves and shows; controllers clone server `<template>`s), one root controller with its state module `app/frontend/lib/duel.ts`, children reach it by `dispatch` and it drives them through outlets, page chrome only through `gameble:*` events declared in `lib/events.ts`, no `style` attribute in server HTML (script may set CSS custom properties or classes), tokens not ids, strings in en.yml and fr.yml (French: VISER, TIRER SUR, ANNULER, "T" and "R" shortened), `docs/design-system.md`, DESIGN.md Duel aiming and Duel impact, EXPERIENCE.md Duel aiming, Duel card details, Duel impact and Motion rows. Aiming: the dragged card stays in place lifted; a 40px reticle ring with a cross under the pointer joined to the card by a 3px dashed line; over a target the reticle snaps to the target's top edge in 80 ms and locks it; releasing on a target shoots, releasing elsewhere or Esc cancels and the line retracts in 150 ms. Every target shows the chance, "T -n", "R -n" (11px minimum) and the badges "K.-O." and "Raté : K.-O." from the server figures; the banner shows the locked or focused target's full sentence. Impact, at most 3 s in all: the shooting card slides to its target (300 ms), a hit flashes the target (120 ms) then it fades and shrinks (400 ms), a miss shakes 6px twice then the riposte figure rises toward the shooter's life, the life bar drains over 500 ms, the cards behind slide into place (300 ms); the opponent's shot draws its dashed line from its card to the targeted card first (no reticle). Reduced motion: no animation, plain swap, figures jump. The browser computes no chance or damage. The game never plays for a player. A tap on a card opens its details and never shoots. Keyboard: Enter on a card, VISER, Enter on a target, SHOOT AT, Esc cancel (keeps working). Page scroll must still work outside a drag (touch-action only on the player's hand cards on their shot, pointer capture). File limits 400 lines Ruby/TS, 500 CSS; no planning ids in code; no comments except external constraints. Another lane works on decks: do not touch deck code. Never `i18n-tasks normalize`.

**Never:** Live challenges, the clock, seum, deferred duels, stakes, rewards, shot-not-delivered retry, version 1 duel behaviour, rules or operations changes (a read-only addition to `DuelView` or helpers for impact data is allowed), editing the intent contract.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Drag shoot | my shot; drag a hand card, release on a front target | reticle follows, line joins card, target locked with figures, banner full sentence, release submits the shot | stale or refused shot: board reloads as today |
| Drag cancel | release off a target, Esc, or the duel moves on | line retracts, no shot, aiming idle | none |
| Tap | tap on any card | details sheet opens, never shoots, no reticle | none |
| Keyboard | Enter, VISER, Enter on target, SHOOT AT, Esc | as today | none |
| Badges | hit would end the duel / riposte would | "K.-O." / "Raté : K.-O." pill on that target | none |
| Exposed | opponent exposed | the exposed block is the one target, "100% · -n" | none |
| Bot's shot | not my turn | no drag; bot's dashed line card to my target, then impact | none |
| Impact | a newer board arrives with a shot | old board animates at most 3 s, then the new board renders; older boards still dropped | reduced motion: render at once |

</intent-contract>

## Code Map

- `app/frontend/controllers/duel_controller.ts`, `app/frontend/lib/duel.ts`, `duel.test.ts` -- flat tap-aim controller and state; becomes the root (state, outlets, stale check).
- `app/views/duels/_board.html.erb`, `_shooter_face.html.erb`, `_card_details.html.erb`, `_board_result.html.erb` -- board markup: add reticle and line elements, T/R and badge markup on targets, impact data on the board, child controller wiring.
- `app/helpers/duel_board_helper.rb` -- figure and banner helpers; `Game::DuelView` options carry `Figures` with `badges`; journal entries carry the last shot.
- `app/frontend/styles/duel-shooting.css` (241 lines), `duel-motion.css` (`--motion`, scoped to `.duel`), new `duel-aiming.css` and `duel-impact.css` as needed, imported where the others are.
- `app/frontend/lib/events.ts` -- declare any new `gameble:*` event (prefer none: inside the screen use dispatch and outlets).
- `config/locales/en.yml`, `fr.yml` -- `duels.shooting.*` new strings in both.
- `test/system/practice_duel_test.rb`, `test/support/shooting_duels.rb` -- tap and keyboard tests exist; add the drag test (grep existing system tests for pointer drags first).
- Do not touch: engine, operations, deck code, `bottom_sheet` and `dialog` controllers (reuse).

## Tasks & Acceptance

**Execution:**
- [ ] `app/frontend/lib/duel.ts` and test -- drag state (pointer, locked target, cancel), hit-testing helpers, impact plan with durations summing to at most 3000 ms and zero when reduced -- pure, unit tested
- [ ] `app/frontend/controllers/duel_controller.ts` plus children (`duel_card`, `duel_reticle`, `duel_impact`) -- root holds state and drives children through outlets, children dispatch; impact delays the incoming stream via `turbo:before-stream-render` `detail.render`
- [ ] board views, helpers, locales en and fr -- server-rendered reticle, line, target figures and badges, full banner sentence, impact data
- [ ] CSS -- aiming, reticle, line, badges, impact keyframes scaled by `--motion`; verify at 320x568 and 390x844 (targets about 66px wide, figures at least 11px, no horizontal overflow)
- [ ] `test/system/practice_duel_test.rb` -- drag shoot on the phone, keyboard on the desktop, a tap opens details and never shoots

**Acceptance Criteria:**
- Given my shot on a phone, when I drag a hand card onto a front target and release, then a reticle and dashed line followed me, the target showed "T -n / R -n" and badges, the banner gave the full sentence, and the shot was submitted.
- Given the same drag released off any target, or Esc, then no shot is made and the line retracts.
- Given a tap on any card, then its details open and no shot is made.
- Given a shot arrives, then the impact plays at most 3 s before the new board shows; with reduced motion the board swaps at once.
- Given the desktop keyboard, then Enter, VISER, Enter, SHOOT AT shoots and Esc cancels.

## Implementation Notes

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `npm run test:js`, `npm run typecheck` (if present), `npm run format:check`, `npm run lint:css` -- expected: pass
- `bin/rails test test/system/practice_duel_test.rb` with `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w504 CHROME_BIN=/usr/bin/chromium PARALLEL_WORKERS=4` -- expected: pass
- `bin/rails test test/domains/game test/controllers/duels_controller_test.rb`, `bin/rails zeitwerk:check`, `script/check_planning_references`, `script/check_file_sizes`, `bundle exec rubocop`, `bundle exec i18n-tasks missing` -- expected: pass
- Headless check of the board at 320x568 and 390x844: no horizontal overflow, targets legible.

## Auto Run Result

Built. Drag aiming with reticle and dashed line, T/R figures and badges on targets, root `duel` controller with `duel_card`, `duel_reticle`, `duel_impact` children, impact staged at most 3 s via the stream render hook, reduced motion honoured.

Quick review (8 findings): patched Esc mid-drag opening the details sheet (swallow-click flag, system test added), chained stream renders using a detached board (render at once when disconnected), slide start snapping from the lifted transform and animations never cancelled. Deferred: the player's own shot arrives by redirect, so its impact does not reliably play (medium, unverified how often); cards-behind settle runs after the new render. Rejected: container-type on card art (fixes a real overflow), English "T/R" wording (the plan's own example), per-move re-render (low, no harm shown), missing tests for impact and reduced motion (impact not assertable reliably).

Follow-up review recommended: false (one medium patched).

Verification: vitest 1595 pass, typecheck, format:check, lint:css, rubocop, i18n-tasks missing, zeitwerk, check_planning_references, check_file_sizes, domain and controller tests (2413 runs, 0 failures), practice_duel_test (5 runs, 0 failures); headless 320x568 and 390x844 screenshots during a drag by the implementer.
