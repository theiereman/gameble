---
title: 'The active menu theme reaches every page'
type: 'feature'
ticket: '1'
created: '2026-12-07'
status: 'built'
baseline_revision: 'e1f83f9fd68ee91e4b0a6619fe73cf9ea0ebefbc'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A player who completed a theme set has no way to wear its menu theme: nothing stores the choice, nothing says which themes are held, and no page names the active theme for a stylesheet to answer.

**Approach:** Store the active theme on the player's state row, read the held themes from the player's `complete` set-tier rows, choose through one operation behind `PATCH personalization/theme`, and name the held active theme on the root element of every player page, kept in step in the browser by one chrome listener.

## Boundaries & Constraints

**Always:** a theme is held when the player has a `complete` row of `game_set_tiers` for a catalog set of kind `theme` whose key is one of `Game::CardBacks::THEME_KEYS`, in any season; a stored theme no longer held reads as the default; the root element carries `data-menu-theme="<key>"` only for a held active theme, and nothing for the default theme, a signed-out visitor or a back-office page; a GET writes nothing; no database id leaves the server; every string is in `en.yml` and `fr.yml`.

**Never:** a stylesheet, colour or token change (`app/frontend/styles/` is untouched); the picker UI; a stored unlock; a feed entry or handler for the choice; a theme shown to another player; `db/schema.rb` edited by hand.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Held theme chosen | complete `rpg` row, `PATCH theme=rpg` as JSON | `{ theme: "rpg", announcement }`, column `rpg`, one `Game::MenuThemeChosen`, pages of both layouts carry `data-menu-theme="rpg"` | No error expected |
| Empty choice | `PATCH theme=` | `{ theme: null, announcement }`, column null, event published, no root attribute | No error expected |
| Theme not held | no complete row, or another player's, forged `PATCH theme=horror` | nothing stored, no event | `422`, code `theme_locked` |
| Unknown key | `PATCH theme=not-a-theme` | nothing stored, no event | `422`, code `unknown_theme` |
| Visitor | signed out `PATCH` | nothing stored | redirect to sign in |
| Theme lost | column `rpg`, complete row gone | no root attribute, column unchanged | No error expected |
| Other pages | back-office page, another player, signed out | no root attribute | No error expected |
| Chosen in the browser | `gameble:menu-theme-chosen` with a key, then with `null` | root attribute set, then removed | No error expected |
| Page rendered by Turbo | `turbo:render` with the page naming a theme, then none | root attribute set, then removed | No error expected |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/choose_card_back.rb`, `app/controllers/card_backs_controller.rb`, `app/policies/card_back_policy.rb`, `app/controllers/concerns/personalization_refusal.rb` -- the shape to copy: `require_player`, `lock_bank`, `PlayerState.insert` then `update_all`, one event on the player's stream, JSON `{ key, announcement }`, refusals through `personalization_refused`.
- `app/domains/game/app/models/game/card_backs.rb` -- `THEME_KEYS`; `active_with_season` is the one-query read of a held active choice.
- `app/domains/game/app/queries/game/export_of.rb`, `app/models/player_export.rb`, `test/models/player_export_test.rb` (`SECTIONS` is compared in order) -- the data export.
- `app/views/layouts/application.html.erb`, `sheet.html.erb`, `turbo_rails/frame.html.erb`, `_head.html.erb` -- all three render `layouts/head`; the frame layout's root has only `lang`, and Turbo merges a frame response's head into the page on a promoted frame navigation.
- `app/frontend/lib/locale_return.ts` (`turbo:render` sets a root attribute), `app/frontend/lib/events.ts`, `app/frontend/entrypoints/application.ts`, `app/frontend/lib/turbo.ts` (`window.Turbo.cache.clear()`).
- `config/locales/en.yml`, `fr.yml` -- `errors.game.back_locked` and `unknown_back`, `personalizations.show`, and the three notices naming the active card back (account deletion note, legal deletion paragraph, legal stored activity line; `test/controllers/pages_controller_test.rb` compares the last two).
- `test/support/game_sets.rb` (`insert_set`), `test/support/steam_sign_in.rb`, `test/support/game_packs.rb` (`game_events`).
- Request tests that count a signed-in page's queries: `pages_controller_test.rb` (`PLAYER_HUB_QUERIES`), `library_controller_test.rb`, `library_set_test.rb`, `library_filter_row_test.rb`, `cards_controller_test.rb`, `public_profiles_controller_test.rb`.

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/20261207090000_add_active_menu_theme_to_game_player_states.rb` -- add the nullable string column -- expand only; the coordinator regenerates `db/schema.rb`.
- [x] `app/domains/game/app/queries/game/menu_themes.rb` -- `KEYS`, `DEFAULT`, `held(player)` and `active(player)` (one query, nil for the default) -- the read the operation, the layout, the export and the picker share.
- [x] `app/domains/game/app/operations/game/choose_menu_theme.rb`, `app/domains/game/app/events/game/menu_theme_chosen.rb` -- the choice, its two failures, one event.
- [x] `app/controllers/menu_themes_controller.rb`, `app/policies/menu_theme_policy.rb`, `config/routes.rb` -- `PATCH personalization/theme`.
- [x] `app/helpers/menu_themes_helper.rb`, `app/views/layouts/application.html.erb`, `sheet.html.erb`, `_head.html.erb` -- the root attribute and the page's `menu-theme` meta, read once per request.
- [x] `app/frontend/lib/menu_theme.ts`, `events.ts`, `entrypoints/application.ts` -- the event and the chrome listener.
- [x] `app/domains/game/app/queries/game/export_of.rb`, `app/models/player_export.rb` -- `menuTheme` in the export.
- [x] `config/locales/en.yml`, `fr.yml` -- the two errors, the two announcements, the three notices.
- [x] `test/domains/game/menu_themes_test.rb`, `choose_menu_theme_test.rb`, `test/controllers/menu_themes_controller_test.rb`, `app/frontend/lib/menu_theme.test.ts`, and the export, legal page and query-count tests above -- every matrix row.

**Acceptance Criteria:**
- Given a player whose active theme is `rpg`, when their data export is built, then it names `rpg`; a player on the default theme reads `default`.
- Given any signed-in page, when it is requested with GET, then no statement writes.
- Given the legal page and the account deletion dialog, when they are read in either locale, then they name the active menu theme beside the active card back.

## Implementation Notes

- Implemented directly, without the implementation subagent: this session is itself the build agent of the entry.
- The layout's read is one query on every page a signed-in player sees outside the back office, frame answers included. The request tests that count a signed-in page's queries were each raised by one, by reading them, not by running them: `PLAYER_HUB_QUERIES` 39 to 40; `library_controller_test.rb` 29 to 30 and 28 to 29 twice; `library_set_test.rb` 27 to 28 twice and 26 to 27; `library_filter_row_test.rb` 32 to 33; `cards_controller_test.rb` 24 to 25 twice, the frame answer 11 to 12, 26 to 27 twice; `public_profiles_controller_test.rb` 23 to 24 (the signed-in album), 39 to 40, 38 to 39, 34 to 35. A visitor's counts are unchanged.
- The legal page's text changed, so its date moved from 23 November to 7 December 2026 in both locales and in `pages_controller_test.rb`, as earlier changes to that page did.
- Reading the root attribute from the rendered page was ruled out: a promoted frame navigation fires `turbo:render` with a frame answer whose root is bare, which would take the theme off at every filter or page change.
- No suite was run in this session; the coordinator runs them in the main tree and regenerates `db/schema.rb`. Only `prettier --check` ran, on the four frontend files touched, and both locale files were parsed.
- Not done: `docs/glossary.md` has no entry for the menu theme; the stylesheet and the picker are other entries.

## Plan Change Log

## Review Triage Log

### 2026-12-07 — Review pass (one quick lens over the epic's four stories, after integration)
- verdicts: 4 findings — high 1, medium 1, low 2, false 0, maybe-false 0
- findings:
  - `[high]` `[patch]` `menu_theme.test.ts` built the page's meta with `innerHTML`, which `script/check_markup_apis` refuses, so `bin/ci` failed — the meta is now built with DOM calls.
  - `[medium]` `[patch]` Two page query counts (`library_goal_suggestions_test.rb`, `library_controller_test.rb`) missed the active menu theme's read; found by the full suite — raised by one.
  - `[low]` `[patch]` The account deletion dialog naming the active menu theme had no test — the phrase is asserted in both locales in `accounts_controller_test.rb`.
  - `[low]` `[defer]` The active theme's read also runs on every Turbo frame answer, since the frame layout renders the head; one indexed read, kept. For the sweep: skip it where a frame answer is never promoted to a page.

## Design Notes

Turbo replaces a page's head and body and never the root element's attributes (only `lang`), a cached snapshot keeps the live root, and a frame answer's root is bare. So the root attribute cannot be read from the page Turbo renders. The server therefore names the theme twice: on the root element, for the first paint, and in `<meta name="menu-theme">` of `layouts/head`, which Turbo carries with each page, cached or fresh. The listener copies the meta to the root on `turbo:render`. On `gameble:menu-theme-chosen` it sets the root, rewrites the current page's meta and clears Turbo's snapshot cache, so no page cached under the old theme comes back.

- Assumption: the meta is always rendered, empty for the default theme, so the listener never has to create it.
- Assumption: the empty choice is the PATCH parameter `theme` left blank; the JSON answer and the event's detail then carry `theme: null`.
- Assumption: without script the PATCH redirects to the Moi screen with no toast, as the card back does; the picker entry adds what reopens its sheet.
- Assumption: the announcement reads "Menu theme applied. Your menus now wear the colours of RPG." and, for the default, "Menu theme removed. Your menus are back to their original colours."; the theme's name is its set's name (`SetLabel.genre`).
- Assumption: the export holds one key, `menuTheme`, after `cardBacks`: the held active key, or `default`. Held themes are not listed: the export's `setTiers` already holds the `complete` rows they are read from.
- Assumption: the three notices naming the active card back are the account deletion note, the legal page's deletion paragraph and its stored activity line.
- Assumption: naming the active menu theme on the legal page is a change of that page, so its "last updated" date moves to the day of the change.
- Assumption: one more query on each signed-in page and frame answer is accepted; the column is on `game_player_states`, which no page already reads.
- Assumption: the choice takes the bank lock, as the card back's does, so it cannot race the account's deletion.
- Assumption: in the native apps the sheet is its own document: the event reaches that document only, and the screen under it and the other tabs take the theme at their next rendered page. Not tried in the apps.

## Verification

**Commands:**
- `bin/rails test test/domains/game/menu_themes_test.rb test/domains/game/choose_menu_theme_test.rb test/controllers/menu_themes_controller_test.rb test/models/player_export_test.rb test/domains/game/export_of_test.rb` -- expected: green
- `bin/rails test test/controllers/pages_controller_test.rb test/controllers/library_controller_test.rb test/controllers/library_set_test.rb test/controllers/library_filter_row_test.rb test/controllers/cards_controller_test.rb test/controllers/public_profiles_controller_test.rb` -- expected: green with the raised query counts
- `npx vitest run app/frontend/lib/menu_theme.test.ts` -- expected: green
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bundle exec i18n-tasks missing`, `npm run format:check`, `script/check_planning_references`, `script/check_file_sizes` -- expected: clean
