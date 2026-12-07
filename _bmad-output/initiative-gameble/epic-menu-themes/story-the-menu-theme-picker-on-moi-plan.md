---
title: 'The menu theme picker on Moi'
type: 'feature'
ticket: '3'
created: '2026-12-07'
status: 'built'
baseline_revision: '023936228acc5f096ba01c8404aaa13700158e3a'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: ['{project-root}/docs/design-system.md']
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A player who completed a theme set can store a menu theme and every page answers to it, but no screen lets them see the themes, which ones they hold, or pick one.

**Approach:** A Game query lists the default theme and the 43 themes with their state and a locked theme's set progress; the Moi screen's customize panel opens a "Menu theme" sheet, also served at `me/sheets/theme`, whose radio group of tiles each wears its own theme through `data-menu-theme`. Choosing an unlocked tile patches the existing controller by fetch and dispatches `gameble:menu-theme-chosen`, so the open screen is recoloured at once.

## Boundaries & Constraints

**Always:** the default theme is listed first, then `Game::MenuThemes::KEYS` in order; a tile carries `data-menu-theme` with its key (`default` for the default theme) and no colour is written in the picker's HTML or CSS; the picker dispatches the event and never touches the root element; a locked theme stays focusable, has its condition in its accessible name, shows it inline when chosen and sends nothing; a refusal shows the server's message; arrow keys never send a choice; every string is in `en.yml` and `fr.yml`; no `style` attribute, no markup built in script, no database id in the HTML.

**Never:** a change to `menu-themes.css`, `script/menu_themes/`, `tokens.css`, the operation or the controller of the choice, a migration or `db/schema.rb`; a theme shown to another player; a toast or a loader for the choice; a new variant of the bottom sheet.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| New account | nothing held, nothing chosen | default `active`, the 43 others `locked`, in the catalogue's order | No error expected |
| Held theme | complete `rpg` row | `rpg` `unlocked`, no progress read for it | No error expected |
| Chosen held theme | column `rpg`, complete row | `rpg` `active`, default `unlocked` | No error expected |
| Locked, set in the published season | 1 of 4 cards held | progress `held 1`, `total 4`; tile "RPG set · 1/4 cards" | No error expected |
| Locked, set absent from the season | no set of that key | no progress; tile "Set not in the current season" | No error expected |
| Unlocked tile chosen | click, Enter or Space | PATCH sent; checked mark moves, answer announced, event dispatched with the answer's `theme` | No error expected |
| Default tile chosen | click | PATCH with an empty `theme`; event with `theme: null` | No error expected |
| Locked tile chosen | click, Enter or Space | nothing sent; its condition shows in the tile and is announced | No error expected |
| Server refuses | 422 `{ error: { message } }` | checked mark stays; the message shows in the tile in the alert colour and is announced | A network failure shows the picker's own failure sentence |
| Arrow key on a tile | ArrowRight, ArrowDown, Home, End | focus moves to another tile, nothing sent | No error expected |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/menu_themes.rb` -- `held`, `active`, `KEYS`, `DEFAULT`, `SET_KIND`; used, not changed.
- `app/domains/game/app/queries/game/set_back_progress.rb` -- `call(player, back_keys)` keyed by `CardBacks.set_key("theme", key)`; `Progress#held`, `#total`. `card_back_shelf.rb` is the shape to copy (states first, progress for the locked ones only).
- `app/controllers/menu_themes_controller.rb` -- `PATCH personalization/theme`, JSON `{ theme, announcement }`, 422 `{ error: { code, message } }`, HTML redirect to Moi; not changed.
- `app/controllers/own_profiles_controller.rb`, `own_profile_sheets_controller.rb`, `app/views/own_profile_sheets/show.html.erb`, `config/routes.rb` (`me_sheet`, constraint `title|avatar|back`) -- where a sheet is loaded and served on its own.
- `app/views/own_profiles/show.html.erb`, `_customize.html.erb`, `_back_opener.html.erb`, `_title_opener.html.erb`, `_back_sheet.html.erb` -- the opener and sheet shapes; `bottom_sheet_opener(id, page:)`, `BottomSheetComponent` (its title is `#<id>-title`).
- `app/views/personalizations/_back_picker.html.erb`, `_back_tile.html.erb`, `_back_chip.html.erb` -- `button_to` per choice, `submit->…#choose` left out when `page`, the hidden `role=status` paragraph, the failure `<template>`, the "ACTIF" chip partial reused as is.
- `app/helpers/card_backs_helper.rb` (`card_back_image`), `personalizations_helper.rb` (`personalization_fraction`), `menu_themes_helper.rb` (`active_menu_theme`, memoised; `menu_theme_chosen`).
- `app/frontend/controllers/back_picker_controller.ts`, `lib/back_picker.ts` (`sendChoice`, `announce`), `lib/grid_keys.ts` (`columnsOf`, `nextIndex`), `lib/events.ts` (`dispatchGameble`), `controllers/me_controller.ts`, `lib/me.ts` -- the mechanisms to mirror or reuse. Controllers register by file name.
- `app/frontend/styles/back-picker.css` (`back-picker__art`, `__image`, `__chip--active`), `me.css` (`me-sheet`, `me-opener`, `me-choices__form`), `shell-controls.css` (`button button--link`), `entrypoints/application.css`.
- `test/controllers/own_profiles_controller_test.rb` asserts the root's exact `data-action`; `own_profile_sheets_controller_test.rb` lists the sheets; `test/system/me_page_test.rb` is the model for the system test (`assert_modal`, `open_sheet`).
- `#confirm-dialog .button--primary` is on every page: the primary button whose computed background the system test reads.

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/game/app/queries/game/menu_theme_shelf.rb` -- `call(player)`: rows `key`, `state`, `progress`, with `active?`, `locked?`, `default?`, `back` -- the listing.
- [x] `app/helpers/menu_themes_helper.rb` -- the theme's name and a locked theme's shown and spoken progress.
- [x] `app/views/personalizations/_theme_picker.html.erb`, `_theme_tile.html.erb`, `app/views/own_profiles/_theme_sheet.html.erb`, `_theme_opener.html.erb`, `_customize.html.erb`, `show.html.erb` -- the sheet, its radio group and its opener.
- [x] `app/controllers/own_profiles_controller.rb`, `own_profile_sheets_controller.rb`, `app/views/own_profile_sheets/show.html.erb`, `config/routes.rb` -- load the listing; serve `me/sheets/theme`.
- [x] `app/frontend/lib/menu_theme_picker.ts`, `controllers/menu_theme_picker_controller.ts`, `lib/me.ts`, `controllers/me_controller.ts` -- the choice, the event, the opener's name.
- [x] `app/frontend/styles/menu-theme-picker.css`, `entrypoints/application.css` -- the grid and the tile, drawn from tokens only.
- [x] `config/locales/en.yml`, `fr.yml` -- the picker's strings beside the card back's.
- [x] `test/domains/game/menu_theme_shelf_test.rb`, `test/system/menu_theme_picker_test.rb`, `app/frontend/lib/menu_theme_picker.test.ts`, `lib/me.test.ts`, `test/controllers/own_profiles_controller_test.rb`, `own_profile_sheets_controller_test.rb` -- the matrix, the entry's verify and the changed assertions.

**Acceptance Criteria:**
- Given a player with the `rpg` theme set complete, when they open the sheet from Moi and pick RPG, then its tile reads ACTIVE, the root element carries `data-menu-theme="rpg"` and a primary button's computed background is the theme's, before any navigation and after a reload.
- Given that player, when they pick the default theme, then the root element carries no `data-menu-theme`.
- Given a locked theme, when its tile is chosen, then nothing is stored and the tile states the set and the player's progress.
- Given the native app, when the Moi screen is rendered, then the theme opener leads to `me/sheets/theme`, which serves the sheet on its own.

## Implementation Notes

- Implemented directly, without the implementation subagent: this session is itself the build agent of the entry.
- One attribute carries the active mark: `aria-checked` on the tile's button. The stylesheet shows the "ACTIVE" chip or the "Choose" cue from it, so the script moves the mark by rewriting that attribute and clones no template.
- The Moi controller test asserted the root's exact `data-action`; the assertion now holds both actions. Edited by reading, not by running.
- The Moi screen reads the listing on every render, as it reads the card backs: two reads of the themes and one more read of the set progress.
- The tile's "Choose" cue is a `span` with the link button's classes, since a button cannot hold a button; the picker's stylesheet only takes its margin off.
- A locked theme's sentence for a set absent from the season is the back picker's own key, `personalizations.show.card_back.to_earn.set_absent`.
- No suite was run in this session: no Ruby, JavaScript or system test, no rubocop, packwerk, zeitwerk, i18n-tasks, stylelint or type check. The coordinator runs them in the main tree. Only these ran: `prettier --check` on the eight frontend files touched, `ruby -c` on the Ruby files, a compile of the seven templates, and a parse of both locale files.
- Matrix rows and their tests: the listing rows in `menu_theme_shelf_test.rb`; the tile's markup, the locked sentences and the sheet served on its own in the two controller tests; the choice, the default theme, the locked tile, the refusal, ArrowRight, Home and Enter in `menu_theme_picker_test.rb`; the answer, the refusal and the failure of the request in `menu_theme_picker.test.ts`. ArrowDown and End are covered only by the shared `grid_keys` tests, and the failure sentence of a network error only by the request's own test.
- Not done: without script the PATCH still redirects to Moi with the sheet closed; reopening it needs a flash set by the choice's controller, which this entry does not change. The mock's radio dot before the name is not drawn: the frame and the chip mark the active theme. The sample shows the accent only, not the primary button's colour. The picker was not tried in the native apps.

## Plan Change Log

## Review Triage Log

### 2026-12-07 — Review pass (one quick lens over the epic's four stories, after integration)
- verdicts: 3 findings — high 0, medium 0, low 3, false 0, maybe-false 0
- findings:
  - `[low]` `[defer]` No test shows the network failure sentence landing in the tile, nor Space choosing a theme — for the sweep.
  - `[low]` `[defer]` The Moi screen reads the active theme twice and the set back progress twice (once per shelf) — for the sweep: one progress read over both shelves, the shelf taking the helper's active theme.
  - `[low]` `[reject]` The 43 small back images load with the closed sheet — as the back sheet's do; lazy loading would make them appear late when the sheet opens.

## Design Notes

A tile is a `<button role="radio">` in a `role="radiogroup"` named by the sheet's title; an unlocked one is the submit of a `button_to` form, so the choice works without script, and a locked one is a plain button with `aria-disabled`. Its accessible name is its content: the name, then "Active", "Choose", or "Locked." with the set and the spoken progress; the sample is hidden from assistive technology.

- Assumption: arrow keys, Home and End move the focus between tiles and never choose; Enter, Space or a click chooses. Every tile stays a tab stop, as every back of the back picker and every title of the title sheet is: the title sheet's list is buttons, each pressed on purpose, and a choice per key press would be a server write per key press.
- Assumption: a locked theme's condition is one sentence under its progress, "Complete the RPG set at 100% to unlock this theme.", hidden until the tile is chosen and then announced; one note shows at a time.
- Assumption: a refusal shows in the tile that was chosen, where the player is looking, in the alert colour; the picker has no strip.
- Assumption: a locked theme's progress is the cards held over the set's size in the published season; a set absent from that season reads "Set not in the current season", the back picker's sentence.
- Assumption: the count of unlocked themes includes the default theme, over 44, as the mock draws "2/44".
- Assumption: "ACTIF" is the back picker's lime chip, reused as is: the green that marks a success never changes with a theme. The mock draws it in the theme's accent.
- Assumption: the default theme is named "Bleu d'origine" ("Original blue"), as on the mock.
- Assumption: the sample is a kicker and a filled chip in the accent, with the words "En cours" and "Tous" of the mock, beside the set's back at 40 × 60.
- Assumption: the opener reads "Thème de menu · vous seul" with the active theme's name and the menu icon in the accent, so the icon is recoloured with the screen; the name is rewritten from the picker's own event.
- Assumption: in the native apps the sheet's forms submit as the back picker's do there, and the answer refreshes the screen under the sheet; the event is not dispatched in that document.
- Assumption: the tiles sit in an `auto-fill` grid of 150px minimum: two columns on a phone, as the mock, more in the wide sheet.

## Verification

**Commands:**
- `bin/rails test test/domains/game/menu_theme_shelf_test.rb test/controllers/own_profiles_controller_test.rb test/controllers/own_profile_sheets_controller_test.rb` -- expected: green
- `bin/rails test test/system/menu_theme_picker_test.rb test/system/me_page_test.rb` -- expected: green
- `npx vitest run app/frontend/lib/menu_theme_picker.test.ts app/frontend/lib/me.test.ts` -- expected: green
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bundle exec i18n-tasks missing`, `bundle exec i18n-tasks unused`, `npm run format:check`, `npm run lint:css`, `script/check_planning_references`, `script/check_file_sizes` -- expected: clean
