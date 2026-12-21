---
title: 'Refactor sweep of the squads'
type: refactor
ticket: '10'
created: '2026-12-17'
status: built
baseline_revision: '6b7b59d542fe2266248e1d451875a9860bf82f9c'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
followup_review_recommended: false
context:
  - AGENTS.md
  - docs/design-system.md
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The squads epic was built in fourteen entries, and the squad wars and trade threads were stacked on it afterwards. The squad operations repeat the same lookups and checks, the controllers repeat the squad-not-found handling, and some helpers, query methods and CSS rules are dead or repeated. One deferred finding of the epic is already settled in the code.

**Approach:** Consolidate what is repeated, delete what is dead, close the settled deferred entry, and change nothing a player, a route, the copy, the schema or the markup contract can observe.

## Boundaries & Constraints

**Always:** Behaviour, HTML output, flash strings, statuses, failure codes, event payloads, lock order and query results stay as they are. Follow AGENTS.md: English only, no planning ids, no comments, packwerk privacy, no markup built in script, file size limits. Existing tests keep passing; edit a test only when it calls a method this sweep deletes.

**Never:** No new feature or behaviour change (the shared leave confirmation's QUITTER / RESTER labels and focus stay deferred). No change to migrations, `db/schema.rb`, routes or locale files. No squad-war code (`SquadWar*`, war views, `wars/`, `.squad__war*` CSS) or trade-thread code: those belong to epic-squad-wars and epic-trade-threads-and-the-staff-queue. No rename of `CrestComponent`'s `squad:` keyword (it reaches the wars views). Do not run test suites or checks (the coordinator runs them).

</intent-contract>

## Code Map

- `app/domains/game/app/operations/game/squads/squad_steps.rb` -- shared private steps; the home for the consolidated helpers.
- `create_squad.rb`, `rename_squad.rb` -- identical `valid_name` and `name.is_a?(String) ? name.strip : name`.
- `create_squad.rb`, `set_squad_visibility.rb` -- identical `valid_visibility`.
- `leave_squad.rb#own_squad`, `remove_player_from_squad.rb:11-12`, `squad_steps.rb#led_squad` -- the same "squad id of the player, then `Squad.lock.find_by`".
- `invite_to_squad.rb:27`, `hand_over_squad_leadership.rb:22`, `remove_from_squad.rb:27` -- the same `token.is_a?(String) ? Accounts::PlayerDirectory.call.find_by(token:) : nil`.
- `app/domains/game/app/queries/game/connections.rb:55` -- `squadmate_ids` public, no caller anywhere (keep the private `squadmate_ids_sql`).
- `app/controllers/squad_joins_controller.rb`, `squad_leaderships_controller.rb`, `squad_crests_controller.rb` -- three identical `gone_squad` (all `Game::Operation` subclasses, so every `failure_message(:squad_dissolved)` resolves to `errors.game.squad_dissolved`); `squad_crests_controller#unavailable_squad` equals the fallback of `squads_controller#load_squad`.
- `app/controllers/squad_crests_controller.rb` -- `CrestPieces.of(squad)` built twice per request, `submitted_crest` parsed twice in `update`.
- `app/controllers/squads_controller.rb:48-50` -- `founding_error` helper_method over an ivar, unlike its neighbours `@founding_name`, `@founding_visibility`.
- `app/helpers/squads_helper.rb:25` -- `squad_name_minimum` dead.
- `app/views/squads/index.html.erb:30` -- `squad_wins(squad)` runs `WarWins.of` per row while `Directory::Row#wins` holds the same count; `squads.members_count` written also in `_shell.html.erb:13`.
- `app/domains/game/app/queries/game/squads/crest_pieces.rb` -- `SHAPES`, `PATTERNS`, `ICONS` copies read only by `squad_crests/edit.html.erb` (`COLORS` stays, `_colors` reads it).
- `app/views/squad_crests/edit.html.erb`, `_picker.html.erb` -- `_picker` reads `@choice` while `_colors` takes `choice:`; edit line 26 rebuilds `crest_preview_layers[:shape]` (`crest_editor_helper.rb:15`).
- `app/domains/game/app/queries/game/squads/crests_of.rb`, `export_of.rb:133` -- the five crest columns spelled out again; `Crest.columns.keys` names them (inside `CrestsOf`, `Crest` is `CrestsOf::Crest`: write `Squads::Crest`).
- `app/domains/game/app/queries/game/squad_notices.rb#build` -- `token: squad.token` passed by two of three callers.
- `app/frontend/controllers/crest_editor_controller.ts:104,115-117`, `app/frontend/lib/crest.ts:11,21-23`, `app/frontend/lib/templates.ts:18` (`cloneFirstElement`).
- `app/frontend/styles/squad.css`, `crest-editor.css:196-204`, `supporter-badge.css:78-80`, `player-name.css:16`.
- `_bmad-output/initiative-gameble/deferred-work.md:375-377` -- the `Connections.scope/since` entry; settled by `ids_for_sql` and `squadmates_since`.

## Tasks & Acceptance

**Execution:**
- [x] `squad_steps.rb` + the six operations above -- move `valid_name`, `valid_visibility` into `SquadSteps`; add `stripped_name(name)`, `squad_of(player)` (the locked lookup, nil when none) used by `led_squad`, `LeaveSquad#own_squad` and `RemovePlayerFromSquad`; add `player_by_token(token)` used by the three token lookups -- one rule each.
- [x] `connections.rb` -- delete `squadmate_ids`.
- [x] `app/controllers/concerns/squad_lookup.rb` (new) + the four squad controllers -- `squad_by_token`, `redirect_gone_squad`, `render_unavailable_squad`, same strings and statuses; `SquadsController#load_squad` uses the render helper.
- [x] `squad_crests_controller.rb` -- build `saved` once and pass it to `show_editor`; one `submitted_crest` local in `update`.
- [x] `squads_controller.rb`, `squads/index.html.erb` -- read `@founding_error`; drop the helper_method.
- [x] `squads_helper.rb`, `squads/index.html.erb`, `squads/_shell.html.erb` -- delete `squad_name_minimum`; add `squad_members_count(count)`; the directory row reads `row.wins` through `squad_wins_count`, which `squad_wins` also uses.
- [x] `crest_pieces.rb`, `squad_crests/edit.html.erb`, `_picker.html.erb` -- `CHOICES[:shape]` etc., drop the three copies, pass `choice:` to `_picker`, use `crest_preview_layers[:shape]`.
- [x] `crests_of.rb`, `export_of.rb` -- read the crest columns through `Squads::Crest.columns.keys`.
- [x] `squad_notices.rb` -- default `token:` to the squad's token in `build`.
- [x] `crest_editor_controller.ts`, `lib/crest.ts` -- `cloneFirstElement`; one `templateKey(layer, key)`; `CREST_LAYERS` as the single list behind `CrestLayer` and `isCrestLayer`.
- [x] `squad.css` -- delete the dead `.squad__members`, `.squad__member`, `.squad__avatar`, `.squad__member-who`, `.squad__role` selectors and rules; drop the repeated `gap` and the needless `:last-child` entry of `.squad__hand-over-row`; one rule for `.squad__note, .squads__line`.
- [x] `crest-editor.css`, `supporter-badge.css` -- one phone rule for option and swatch; delete the redundant `min-width: 0`.
- [x] `deferred-work.md` -- remove the settled `Connections.scope/since` entry; keep the leave confirmation entry.

**Acceptance Criteria:**
- WHEN any squad screen, form or operation is used, the system shall answer with the same HTML, flash, status, failure code and event as at the baseline revision.
- WHEN the squad directory renders, the system shall show the same members and wins line without one wins query per row.
- WHEN a removed method or selector is searched in `app`, `lib`, `config` and `test`, no reference shall remain.

## Implementation Notes

- Scope came from the epic's build records (the plans of entries 1, 2, 4, 5 and 9 carry notes; the others are stubs), the epic's commits on `feature/squads` (944de6942 to 6b7b59d54, without the squad-wars and trade-thread commits stacked on the branch) and the two `deferred-work.md` entries whose plan is in this epic.
- Deferred entries: the `Connections.scope/since` one is settled in the code (`scope` reads `ids_for_sql`, friends and squadmates; `since` and `since_by_id` fall back to `squadmates_since`, dated by the later joining) and is removed. The shared leave confirmation one (QUITTER / RESTER, focus on RESTER) stays: it changes copy and focus of every confirmation, not cleanup.
- `SquadLookup#redirect_gone_squad` reads `Game::Operation.failure_message(:squad_dissolved)`: the three operations it replaces are `Game::Operation` subclasses, so the key and the string are the same.
- Left out on purpose, besides the Design Notes list: the dead `.squad__war-opponent` rule and the doubled `.squad__war` block of `squad.css` (squad-wars code), renaming `CrestsOf::Crest`, which hides `Squads::Crest` (a test names it), moving controllers to `helpers.squad_name` (consistency only), and the `back_office/reports_controller` default (another epic's report page).
- Files touched: the squad operations and `squad_steps.rb`, `connections.rb`, `crest_pieces.rb`, `crests_of.rb`, `export_of.rb`, `squad_notices.rb`, the new `squad_lookup.rb` concern and four squad controllers, `squads_helper.rb`, the crest editor and directory views, `crest_editor_controller.ts`, `lib/crest.ts`, `squad.css`, `crest-editor.css`, `supporter-badge.css`, `deferred-work.md`. No test edited.

## Plan Change Log

## Review Triage Log

### 2026-12-17 — Review pass
- verdicts: 1 findings — high 0, medium 0, low 1, false 0, maybe-false 0
- findings:
  - `[low]` `[patch]` The `squads.wins` key was written twice, inline in the directory row and inside `squad_wins` (the shell's caller), so a change to the wins line would have to find both — patched: `squad_wins_count(count)` holds the key, `squad_wins` and the directory row call it; output unchanged.

## Design Notes

Consolidate rather than keep repeating: every repeat named here is a copy of one rule (a name check, a lookup, a not-found answer), so a change to the rule would have to find every copy. Left as is on purpose: the hidden-radio and focus-ring rules of `crest-editor.css` beside `segmented.css` (sharing them needs a new class in the markup), the `crest.mjs` path helpers beside `export.mjs` (the generated SVG bytes would change), `Connections.since` and `among` (public, tested, named by the read concept), the squad policies without a controller yet, and the shell's member count differing between tabs (aligning it changes output).

## Verification

**Commands (left to the coordinator):**
- `bin/rails test app/domains/game/test/squads test/controllers/squads_controller_test.rb test/controllers/squad_crests_controller_test.rb app/domains/game/test/queries/game/connections_test.rb app/domains/game/test/bell_squad_lines_test.rb test/helpers/bell_helper_test.rb test/policies/squad_policy_test.rb` -- expected: green
- `HTML_FIXTURES=write bin/rails test test/controllers/squad_crests_controller_test.rb && npm run test:js` -- expected: green, fixture unchanged
- `bin/rails test test/system/squad_crest_editor_test.rb test/system/squad_page_test.rb test/system/squad_crest_beside_name_test.rb` -- expected: green
- `bin/ci` and `bin/rails zeitwerk:check` -- expected: pass

## Auto Run Result

Status: built

- Summary: behaviour-preserving sweep of the squads epic. The squad operations share their name and visibility checks, token lookup and locked squad lookup through `SquadSteps`; the squad controllers share the not-found answers through `SquadLookup`; dead code (`Connections.squadmate_ids`, `squad_name_minimum`, the `CrestPieces` constant copies, the member-list CSS left after the war screen took the roster) is deleted; the crest columns, the members and wins lines and the bell's squad token have one source each; the directory no longer runs one wins query per row; the settled `Connections.scope/since` deferred entry is removed.
- Files changed: see Implementation Notes.
- Review: one quick lens, 1 finding (low, patched). Nothing deferred, nothing rejected.
- Follow-up review recommended: false (one low patch).
- Verification: by inspection of the diff (each changed method compared with the code it replaces, packwerk public paths, CSS cascade); `ruby -c` on the changed Ruby files and prettier on the TypeScript by the implementer. The Verification commands were not run in this session: the coordinator runs them in this worktree.
- Residual risks: the crest editor's HTML fixture should come out unchanged under `HTML_FIXTURES=write`; if it does not, an editor view change altered markup.

