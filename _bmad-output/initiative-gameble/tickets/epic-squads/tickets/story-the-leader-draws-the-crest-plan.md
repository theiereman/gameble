---
title: 'The leader draws the crest'
type: feature
ticket: 5
created: '2026-12-17'
status: built
baseline_revision: 'aff55052339eacc807bf6d19d7332d2c95b817de'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - _bmad-output/initiative-gameble/ux-gameble/DESIGN.md
  - _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md
  - docs/design-system.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R5

**Problem:** Every squad wears the default crest: the leader has no way to compose one from the approved pieces (author, 2026-12-17; provisional, another version is being designed).

**Approach:** A `SetSquadCrest` operation, leader only, that accepts only keys of `Game::Squads::Crest`, and a crest editor page reached from RÉGLAGES' "Modifier le blason": a live preview and four radio pickers (FORME, MOTIF, COULEURS, ICÔNE) in one form that posts the choice, driven by one root Stimulus controller and its state module `app/frontend/lib/crest.ts`.

**Decision (author, 2026-12-17) — piece names:** French: shapes Écu, Rond, Hexagone, Losange, Bannière, Carré; patterns Uni, Rayures, Chevron, Damier, Pois, Diagonale; icons Fleur de lys, Aigle, Cerf, Tour, Couronne, Croix pattée, Épées croisées, Étoile; colours as the copy deck. English: Shield, Round, Hexagon, Diamond, Banner, Square; Plain, Stripes, Chevron, Checks, Dots, Diagonal; Lys flower, Eagle, Stag, Tower, Crown, Cross, Crossed swords, Star; colours as the copy deck. These replace the copy deck's mock names.

## Boundaries & Constraints

**Always:** The editor reads every option from `Game::Squads::Crest` constants and the generated pixel pieces, so swapping pieces touches only `script/pixel_art/crest.mjs` and the constants. Pickers are native radios visually hidden (never `display: none`), focus ring through `:has(:focus-visible)`, each group named by its heading with the current choice; the preview is the only crest that is an image, named by a sentence of the choices. No markup built in script, no `style` attribute; colours are `crest-swatch--<key>` classes. The form works without script (radios post, server redirects). Leaving with unsaved changes asks first through the existing `LeaveGuard`. Failure codes get `errors.game.<code>` in both locales by hand.

**Never:** No upload, no new token, no new piece; no rename or visibility form (no ticket builds them here); no war or Direction copy (55.7); no refactor sweep of the epic (54.10).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R5 | Leader saves | leader, valid five keys | squad's crest columns updated, `SquadCrestSet` published, redirect to RÉGLAGES with toast "Blason enregistré." | — |
| R5 | Key outside the constant | any field not in its constant | nothing changes | `Failure(:invalid_squad_crest)`; editor re-rendered 422 with the inline line, every choice kept |
| R5 | Not the leader | member or outsider | nothing changes | policy refuses the GET and the PATCH; operation returns `:not_leader` / `:not_in_squad` |
| R5 | Dissolved or unknown squad | token of dissolved squad | no editor | existing unavailable / gone-squad handling |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/squads/set_squad_visibility.rb` -- pattern to copy: `require_player`, validation step, `transaction { led_squad; update!; publish(..., stream_name:) }`.
- `app/domains/game/app/operations/game/squads/squad_steps.rb:48` -- `led_squad` (lock, `:not_leader`/`:not_in_squad`); `member_ids`.
- `app/domains/game/app/models/game/squads/crest.rb` -- `valid?`, `columns`, constants; reuse, do not duplicate lists.
- `app/domains/game/app/events/game/squad_visibility_changed.rb` -- empty event class pattern.
- `app/controllers/squad_leaderships_controller.rb` -- POST controller pattern (throttle, `SquadByToken`, authorize, flash toast, `redirect_to squad_settings_path, status: :see_other`, gone squad).
- `app/policies/squad_policy.rb` -- add `crest? = leader?`; tests in `test/policies/squad_policy_test.rb`.
- `config/routes.rb:247-259` -- squad routes with the token constraint.
- `app/views/squads/settings.html.erb` -- RÉGLAGES `squad__setting` rows; add the "Modifier le blason" row (leader only, `ButtonComponent variant: :link`).
- `app/components/crest_component.rb` -- preview rendering, `TALL_SHAPES` icon raise, `ShellHelper.pixel_source`.
- `app/frontend/controllers/custom_set_editor_controller.ts`, `app/frontend/lib/custom_set_editor.ts`, `lib/templates.ts` -- root controller + state module + template cloning model.
- `app/frontend/lib/leave_guard.ts` -- reuse as `deck_editor_controller.ts` does (`changed()`, `release()` before submit).
- `app/frontend/styles/segmented.css:28-59` -- hidden-radio and focus-ring selectors to mirror.
- `app/domains/game/test/support/squad_fixtures.rb` -- `build_squad_world`; `test/system/squad_page_test.rb` for the system test setup.

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/game/app/events/game/squad_crest_set.rb`, `app/domains/game/app/operations/game/squads/set_squad_crest.rb` -- event and operation (validate with `Crest.valid?`, update `Crest.columns`, publish with `squad_token`, crest keys, `player_ids`).
- [x] `app/domains/game/test/squads/set_squad_crest_test.rb` -- leader saves and the event is published; a key outside each constant refused; a member and an outsider refused.
- [x] `app/policies/squad_policy.rb`, `test/policies/squad_policy_test.rb` -- `crest?` leader only.
- [x] `config/routes.rb`, `app/controllers/squad_crests_controller.rb` -- `get/patch squads/:token/crest` (`squad_crest`); `edit` renders the editor with the current crest; `update` runs the operation, toast and redirect to RÉGLAGES, or re-renders 422 with the inline error and the submitted choices.
- [x] `app/views/squad_crests/edit.html.erb` (+ partials as needed), `app/views/squads/settings.html.erb` -- editor per DESIGN.md "Crest editor": preview panel (160px, 128 on phone; squad name; ENREGISTRER the one primary), four picker panels with option grids; one `<template>` per shape, per shape×pattern and per icon for the controller to clone; RÉGLAGES row "Modifier le blason" for the leader.
- [x] `app/frontend/lib/crest.ts`, `app/frontend/lib/crest.test.ts` -- state (current choice, saved choice, `hasChanges`, preview label sentence, which pieces to show).
- [x] `app/frontend/controllers/crest_editor_controller.ts`, `app/frontend/controllers/crest_editor_controller.test.ts` -- on change: redraw preview and pattern options from templates, swap swatch classes, set the icon raise for tall shapes, update headings and the preview's label; `LeaveGuard`; happy-dom test on a fixture written by `assert_html_fixture` from the controller test.
- [x] `app/frontend/styles/crest-editor.css` (+ import) -- layout and option grid per DESIGN.md; 320px and 200 % text.
- [x] `config/locales/en.yml`, `config/locales/fr.yml` -- editor copy, piece names, toast, inline failure, `errors.game.invalid_squad_crest`, leave prompt.
- [x] `test/controllers/squad_crests_controller_test.rb` -- leader GET/PATCH, member refused, invalid key 422 keeps choices, no `style` attribute, fixture write.
- [x] `test/system/squad_crest_editor_test.rb` -- leader draws a crest, saves, reads it on the squad page head; layout at a phone width.

**Acceptance Criteria:**
- R5: WHEN the leader opens "Modifier le blason", the editor shall preselect the squad's current crest.
- R5: WHEN an option is chosen, the preview and the pattern options shall redraw at once and nothing shall be saved before ENREGISTRER.
- R5: WHEN the leader leaves with unsaved changes, the system shall ask first, focus on the safe button.
- R5: WHEN the crest is saved, the squad page head and every crest beside a member's name shall show it.

## Implementation Notes

## Plan Change Log

## Review Triage Log

Pass 1 (quick lens): 6 findings — high 0, medium 1, low 3, false 2, maybe-false 0.

| Finding | Verdict | Route | Evidence / action |
|---|---|---|---|
| Editor page not exempt from the Turbo cache: Back after a save restores stale checked radios and the leave prompt fires on a saved crest | medium | patch | `decks/show.html.erb:1` exempts its LeaveGuard editor; added `turbo_exempts_page_from_cache` |
| 422 re-render starts with changes but `connect()` never arms LeaveGuard's back stop, so browser Back leaves silently | low | patch | `leave_guard.ts:35` pushes the back stop only from `changed()`; `connect()` now calls it when `hasChanges` |
| Leave prompt reads "Confirmer / Annuler" with focus on the dialog's close button, not "QUITTER / RESTER" with focus on RESTER | low | defer | The shared `#confirm-dialog` takes no labels or focus target; the deck editor has the same prompt; the close button keeps the player on the page, so one Enter never leaves. Changing it touches every confirmation |
| Preview frame is an empty `PanelComponent` layered behind the preview and Save, so the heading is not inside the `.panel` in the DOM | low | reject | Visually the heading, crest and Save sit inside the frame (screenshots at 1280 and 390 px); no `.panel` descendant rule is needed by this content; restructuring is more than a direct correction |
| Controller test repeats the policy's role decisions for a member and an outsider | low | patch | AGENTS.md test placement; trimmed to one non-leader member (wiring) plus the hidden settings link |
| No test that every crest beside a member's name shows the saved crest | false | reject | `CrestsOf` reads the crest columns live with no cache, and `squad_crest_beside_name_test.rb` covers the rendering; open pages refresh like `SquadVisibilityChanged`, outside this criterion |

## Design Notes

Templates, not hidden layers: the server renders one `<template>` per piece (6 shapes, 36 shape×pattern, 8 icons) from the same pixel files `CrestComponent` uses; the controller clones the chosen ones into the preview's three `<g>` and into each pattern option, and sets the `crest-swatch--<key>` class on each `<g>`. The icon raise for tall shapes is read from one data value the server renders from `CrestComponent::TALL_SHAPES`, so the rule lives once.

Names: the copy deck's piece names were mock assumptions; the editor uses the names decided in Intent.

## Verification

**Commands:**
- `bin/rails test app/domains/game/test/squads/set_squad_crest_test.rb test/policies/squad_policy_test.rb test/controllers/squad_crests_controller_test.rb` -- expected: green
- `HTML_FIXTURES=write bin/rails test test/controllers/squad_crests_controller_test.rb && npm run test:js` -- expected: green
- `bin/rails test test/system/squad_crest_editor_test.rb` -- expected: green
- `npm run lint:js && npm run lint:css && npm run format:check && bundle exec packwerk check && script/check_markup_apis && script/check_screen_boundaries && script/check_file_sizes && bin/rails zeitwerk:check` -- expected: clean

