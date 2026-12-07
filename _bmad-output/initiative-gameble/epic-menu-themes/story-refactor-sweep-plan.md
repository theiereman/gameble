---
title: 'Refactor sweep of the menu themes'
type: 'refactor'
ticket: '5'
created: '2026-12-07'
status: 'built'
baseline_revision: '4fe6ce97d5a81d56aeb463e7bd6f62818608c53e'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The builds and the review pass of the menu themes left deferred findings, and the colour model was rewritten several times since, so some findings no longer hold and some leftovers remain.

**Approach:** List every deferred finding of the four build plans, close each one by a cleanup or record why it is declined or no longer holds, and change no behaviour a player sees.

</frozen-after-approval>

## Implementation Notes

One shot: under a hundred lines, cleanup only. The findings, from each plan's Review Triage Log and "Not done" notes, and what becomes of each:

1. Picker: no test shows the network failure sentence landing in the tile, nor Space choosing a theme — closed by two assertions in the picker's system test.
2. Moi reads the set back progress twice, once per shelf — closed: one read of every set's progress, handed to both shelves.
3. Moi reads the active theme twice — no longer holds: the active theme is a column of the player's row since 90f25f87, read with no query.
4. The active theme's read runs on every Turbo frame answer — no longer holds, for the same reason.
5. Six themes take an accent that is an interface colour — no longer holds: the schemes are composed from two hues since 94f42123, and the author accepted the themes on staging (2026-12-07).
6. The deck stat bars' middle band and the hub's capsule count badge follow the theme — closed by the author's acceptance: every colour follows the theme but the rarities.
7. `docs/glossary.md` has no entry for the menu theme — closed by an entry.
8. `displayable` is exported from `script/menu_themes/oklch.mjs` and used only there — closed, the export is removed.
9. Without script, choosing a theme redirects to Moi with the sheet closed — declined here: reopening the sheet is new behaviour, not cleanup; recorded in `deferred-work.md`.
10. The mock's radio dot before a theme's name is not drawn — declined: the frame and the "ACTIVE" chip mark the active theme, accepted with the themes.
11. The picker was not tried in the native apps — not a cleanup; recorded in `deferred-work.md`.
12. The tile's sample shows the accent only, not the primary button's colour — no longer holds: the tile draws both swatches since dbc27113, and the picker's system test reads the button's.

Files touched: `set_back_progress.rb`, `card_back_shelf.rb`, `menu_theme_shelf.rb` and `own_profiles_controller.rb` (the shared read), the two shelf tests, the picker's system test, `script/menu_themes/oklch.mjs`, `docs/glossary.md`, the epic's notes and `deferred-work.md`.

Verified on 2026-12-07: `bin/rails test` (6993 runs, 0 failures), the picker's system tests (4 runs), `bin/rails zeitwerk:check`, and every other step of `bin/ci` run one by one. `npm run test:js` passes its 1608 tests and still reports the unhandled error of `annonce_controller.test.ts`, which this epic did not cause. The first full run failed on a French sentence of the showcase's flip button, missing its narrow no-break space; fixed in its own commit, outside this entry.

## Plan Change Log

## Review Triage Log

### 2026-12-07 — Review pass (one quick lens)
- verdicts: 3 findings — high 0, medium 1, low 2, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` The card back shelf's new test did not prove the shelf drops the progress of an unlocked back: the unlocked back had no set in the season — the test now gives it one, asserts the shared read holds its progress and the row none, and fails when the filter is removed (tried once).
  - `[low]` `[patch]` The list of findings missed "the sample shows the accent only" from the picker's plan — added as item 12, which no longer holds.
  - `[low]` `[patch]` The glossary said a theme turns every colour but the rarities, while the goals' colours stay too — the entry names both.

## Verification

**Commands:**
- `bin/ci` -- expected: passes
- `npm run test:js` -- expected: every test passes
- `bin/rails zeitwerk:check` -- expected: passes
- `bin/rails test test/system/menu_theme_picker_test.rb` -- expected: passes
