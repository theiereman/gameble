---
title: 'The deck list'
type: 'feature'
ticket: '49.5'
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
context: []
warnings: []
deferred:
  - summary: >-
      RenameDeck takes no lock on the player's other decks, so two concurrent renames to one name can save duplicates (pre-existing gap).
    evidence: |-
      free_deck_name reads names under only the one deck's lock; CreateDeck holds the bank lock.
    location: >-
      app/domains/game/app/operations/game/rename_deck.rb
    severity: low
---

<intent-contract>

## Intent

**Problem:** The Duels screen still lists decks as 12-slot drafts (name, n / 8 count, big covers); a new deck opens an empty editor; renaming to a taken name fails.

**Approach:** Rebuild the list on `EffectiveDeck` (cost n / 90, 8 thumbnails with ATQ and DEF, "Créé par le jeu", "À compléter · n / 8", the No deck message); "+ NOUVEAU DECK" opens a start picker (three recipes, "Copier <deck>") whose choice creates a stocked deck and opens its editor; a taken name gets a numeric suffix on create and rename.

## Boundaries & Constraints

**Always:** reads through domain queries, writes through `Game::CreateDeck` / `Game::RenameDeck`; one event per operation inside its transaction; a new deck is never empty (recipe start: the built 8 stored as the deck's own cards; copy: the source's effective places that are filled, source unchanged, name = source name); a new deck is created with `edited_at` set and `recipe` nil; a free name = the wanted name, else "<name> 2", "<name> 3"... (case-insensitive, base truncated to keep within `Deck::NAME_LIMIT`); room past the limit still goes through Slot purchase (existing `slot_offer`); every string in `en.yml` and `fr.yml`; no database id in HTML/URLs; ATQ/DEF thumbnails and cost figure `aria-hidden`, the row is one link named "<deck>, cost <n> of 90" (plus the incomplete state).

**Never:** touch the deck editor's views, TypeScript or CSS beyond what a broken test forces (the editor is rebuilt in 49.6); touch the duel board (`duel_controller.ts`, `lib/duel.ts`, duel CSS, `duels/_board*`); stage other sessions' files; add a migration.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| List | player with three untouched game decks | three rows: name, "Coût n / 90", 8 thumbnails each with ATQ left, DEF right, "Créé par le jeu" | none |
| Edited incomplete | edited deck, a place empty | row shows "À compléter · 7 / 8", cost of filled places | none |
| No deck | fewer than 8 games with duel values, or no 8 within 90 | the list shows the No deck sentence; recipe starts and copies of an empty deck are disabled (`aria-disabled`, reason read) | create refuses `:no_deck` |
| New from recipe | "Les stars" with a name taken | deck named "Les stars 2" holding the built 8, editor opens | none |
| Copy | "Copier Les stars" | "Les stars 2" with the same effective places | `:deck_not_found` for a foreign token; `:no_deck` for a copy with no filled place |
| Rename taken | rename to an existing name (case-insensitive) | saved as "<name> 2" and the response carries the saved name | empty / over 24 characters still refused |
| Past limit | deck count at the limit, slot purchasable | "+ NOUVEAU DECK" opens Slot purchase (unchanged) | create refuses `:too_many_decks` |

</intent-contract>

## Code Map

- `app/models/deck_list.rb`, `app/views/duels/_decks.html.erb`, `app/views/duels/_deck_row.html.erb` -- the list and its row (today covers by stored slots, count n / 8); `duels_controller#show` builds `DeckList`; `app/frontend/styles/duels.css` (`.deck-row*`, 355 lines; covers grid 4 columns, 6 at 1180px; 8 now).
- `app/domains/game/app/queries/game/player_decks.rb` -- `listing` returns stored slots; only `DeckList` reads it; rebuild it on `OwnedCandidates` + `EffectiveDeck.for` (game deck = `recipe` present and `edited_at` nil); `count`/`room_left?` stay.
- `app/domains/game/app/models/game/deck_builder.rb` (`Candidate#cost`, `BUDGET`, `SIZE`), `effective_deck.rb`, `queries/game/owned_candidates.rb` -- reuse; add `DeckBuilder.fieldable?(candidates)` (the 8 cheapest distinct games, one cheapest edition each, sum <= 90, at least 8 games) for the No deck state, avoiding a knapsack per page view.
- `app/domains/game/app/operations/game/create_deck.rb`, `rename_deck.rb`, `deck_steps.rb` (`deck_name_free`, `deck_published`, `locked_deck`; add the free-name step) -- `CreateDeck.call(player:, recipe: nil, copy: nil, name: nil)`; with neither recipe nor copy it keeps today's empty deck (used by many tests; the controller never takes that path); failures `no_deck`, `deck_not_found` (copy), `too_many_decks`; locale `errors.game.no_deck`.
- `app/controllers/decks_controller.rb`, `concerns/deck_changes.rb`, `app/views/decks/new.html.erb`, `config/routes.rb` (`resources :decks`), `app/policies/deck_policy.rb` -- `new` becomes the start picker (policy `new?` stays); `create` takes `params[:recipe]` or `params[:copy]` (token), answers HTML: redirect to `deck_path(token:)` on success, `redirect_refused(Game::CreateDeck, result, new_deck_path)` on failure; the first-change JSON create is unreachable now (new no longer renders the editor); leave `deck_editor*.ts` as is.
- `config/locales/{en,fr}.yml` -- `decks.game.*` names become fr "Les stars", "Les cultes", "L'équilibré" (en keep Stars/Cults/Balanced); new `duels.decks.*` keys (cost, made_by_game, incomplete, no_deck, spoken name) and `decks.start.*` (title, recipes, copy, reasons); never `i18n-tasks normalize`.
- `app/frontend/lib/deck_editor.ts` -- on a rename answer the editor already shows `name`; check the saved suffixed name replaces the typed one, fix only if it does not.
- Tests to adapt: `test/controllers/decks_controller_test.rb` (new editor tests, JSON create, `deck_name_taken` on rename), `test/system/deck_editor_test.rb` (visits `new_deck_path` to fill a first deck: create the deck first with `CreateDeck` and visit it), `test/domains/game/deck_operations_test.rb`, `test/domains/game/game_decks_test.rb` (names), `test/controllers/duels_controller_test.rb`, `test/system/duels_test.rb`, `test/system/capacity_slots_test.rb`; helpers `test/support/decks.rb` (`ranked_cards`, `rank`).

## Tasks & Acceptance

**Execution:**
- [ ] `deck_builder.rb`, `deck_steps.rb`, `create_deck.rb`, `rename_deck.rb`, `player_decks.rb` -- fieldable?, free name, recipe/copy creation, suffix on rename, effective listing -- domain side, with unit tests.
- [ ] `deck_list.rb`, `_decks.html.erb`, `_deck_row.html.erb`, `duels.css`, `decks_controller.rb`, `new.html.erb`, locales -- list, start picker, create by redirect, strings in en and fr.
- [ ] Adapt the tests above; add controller tests (picker, create recipe/copy/refusals, list rows, No deck) and one system test in French: lists the three game decks, creates the copy "Les stars 2", renames it, deletes it, and "+ NOUVEAU DECK" opens Slot purchase past the free limit.

**Acceptance Criteria:**
- Given a player with eight ranked games and the three game decks, when they open Duels, then each deck row shows its cost "Coût n / 90", eight thumbnails with ATQ and DEF, and "Créé par le jeu".
- Given the same player, when they pick "Copier Les stars" in the picker, then "Les stars 2" exists with the same cards and the editor opens on it.
- Given a deck named "Les stars 2", when it is renamed to "les stars", then it is saved as "les stars 3"-style free name, never refused as taken.
- Given a player with fewer than 8 ranked games, then Duels shows the No deck sentence and recipe starts are disabled.
- Given the free deck slots are full and a slot is purchasable, when "+ NOUVEAU DECK" is activated, then Slot purchase opens.

## Implementation Notes

Built as planned. The picker disables a choice with a plain `aria-disabled` button read by `#deck-start-reason`; `start_button` in `DuelsHelper` picks the button's options. The editor's first-change JSON create is unreachable and left in `deck_editor.ts`; the autofocus on the name field after a slot purchase no longer applies (the purchase lands on the picker). The editor test visits now create the deck first.

## Plan Change Log

## Review Triage Log

### 2026-12-02 - Review pass
- verdicts: 8 findings - high 0, medium 1, low 5, false 0, maybe-false 0 (2 pre-existing or dead-code notes)
- findings:
  - `[medium]` `patch` throttled create answered JSON to a form post - create moved to `throttle_player` (HTML redirect with alert), update keeps the JSON limiter.
  - `[low]` `defer` first-change JSON create left in `owned_deck`, `deck_editor.ts` - the editor is rebuilt in 49.6, which removes it.
  - `[low]` `patch` no unit test of `DeckBuilder.fieldable?` - test added (7 games, 8 over budget, cheapest edition per game).
  - `[low]` `reject` wrong reason line for a disabled copy of an empty deck - rare (a deck with no cards cannot be made through the UI), fix needs a per-button branch.
  - `[low]` `patch` double space when a truncated base ends in a space - `rstrip` added in `suffixed`.
  - `[low]` `defer` rename name race - `RenameDeck` locks only its deck; the old check had the same gap.
  - `[low]` `reject` candidates loaded twice per page view - one indexed query, negligible.
  - `[low]` `reject` stale `deck_name_taken` strings - the create-with-explicit-name path and the editor's codes still reference it until 49.6.

## Design Notes

A new deck from a recipe stores its cards (`edited_at` set) rather than staying a rebuilt game deck: the player's deck then keeps its cards while a game deck keeps following the collection. `fieldable?` is exact: a deck exists iff 8 distinct games exist and the 8 cheapest cost at most 90.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test`, `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `npm run test:js`, `npm run format:check`, `npm run lint:css`, `bundle exec i18n-tasks health`, `script/check_file_sizes`, `script/check_planning_references`, rubocop on touched files; system tests: `bin/rails test test/system/<file>.rb` for the touched files, one at a time.

**Working rules (shared checkout):** other sessions edit this checkout; never `git add` a directory, never `git stash`, `reset` or `checkout`; do not commit (the parent commits); do not touch `_bmad-output` docs other than this plan's Implementation Notes, `app/frontend/styles/announcement.css`, `app/helpers/announcements_helper.rb`, `app/views/shell/_announcement.html.erb`, `test/helpers/announcements_helper_test.rb`, the duel board files, or `git status` entries you did not create. `PARALLEL_WORKERS=4` for unit tests; never the whole system suite. Postgres: `docker compose up -d` (port 5433), `npm install` first.

## Auto Run Result

Built. The deck list shows cost n / 90, eight thumbnails with ATQ and DEF, "Cree par le jeu", "A completer" and the No deck sentence; "+ NOUVEAU DECK" opens a start picker (recipes, copies) that creates a stocked deck and opens its editor; taken names get a numeric suffix on create and rename. Review: 8 findings, 3 patched (create throttle as HTML, fieldable? test, rstrip), 2 deferred, 3 rejected. Verification: test/domains/game and test/controllers pass (4508 runs), full suite by the implementer had one failure fixed; system tests deck_editor, duels, capacity_slots pass one file at a time; rubocop, packwerk, format, file sizes, planning references clean. Residual: the editor's first-change create code is dead until 49.6; the duels page rebuilds game decks per view (about 1.2 s for 2,000 games, as the practice check already does).
