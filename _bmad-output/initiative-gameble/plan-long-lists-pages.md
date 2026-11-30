---
title: 'Sets, titles, release notes and donors load page by page'
type: 'feature'
ticket: ''
created: '2026-11-30'
status: 'built'
baseline_revision: 'f7dd593e226157a4ae89b704cf6eb841869d1ced'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Four lists are sent whole: the grand inventory's full sets list (every set of the season, hidden behind a 2 + 3 preview), the profile titles sheet (one title per set and rank reached), the release notes history and the credits' donors.

**Approach:** Each list renders its first page and loads the next as the player nears the end, through the existing `next-page` controller and a turbo-stream answer.

## Boundaries & Constraints

**Always:** Reuse `next_page_controller.ts` / `lib/next_page.ts` and the `a[rel=next]` links pattern; the next link is a real anchor carrying `data-turbo-stream`. Today's order with a unique tiebreak. Counts read the full set (the grand inventory's complete-sets count). The sets preview is unchanged; only the full list pages. The titles sheet keeps "None" first and the worn title always visible and chosen, whatever page is loaded; a rank heading shows once, where its rank starts. The credits' Markdown answer keeps every donor. GET never writes; no database id in URLs, DOM or params; every string in `en.yml` and `fr.yml`; files under their size limits.

**Never:** No paging of any friends list or of the trades rail (author's decision). No change to what a list holds. No new pagination controller. No other screen. No planning ids in code.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First page | List longer than a page | One page plus a `rel=next` link | No error expected |
| Next page | Turbo-stream request | Rows appended once, links replaced or removed | No error expected |
| Sets on a phone | `?view=sets` under 720 px | The full list shows its first page and loads more on scroll | No error expected |
| Sets on desktop | "See all" opened | Same paging inside the revealed list | No error expected |
| Rank split | A page ends inside a rank | Next page continues without repeating the heading | No error expected |
| Worn title off page | Worn title would sit on a later page | Shown on its own above the list, not repeated in it | No error expected |
| Markdown credits | `Accept: text/markdown` | Every donor | No error expected |
| Bad page | Page past the end or not a number | Last or first page | No 500 |

</frozen-after-approval>

## Code Map

- `app/frontend/controllers/next_page_controller.ts`, `lib/next_page.ts` -- reuse. Patterns: `library_controller.rb#sets` + `library/sets.turbo_stream.erb` + `library/_pages.html.erb`; `brotherhood_sets_controller.rb:13` (pagy `:offset` over an Array); `decks/_pages.html.erb` (`data-turbo-stream` link).
- **Grand inventory sets** -- `grand_inventories_controller.rb` `show` :9, `load_set_rows` :55-61 (HTML only; Ruby sorts: complete `[-completed_at, set.id]`, open `[missing, -found/total, set.id]`), `queries/game/grand_inventory.rb:112` `set_progresses` (no ORDER). `views/grand_inventories/_sets.html.erb` :5-22 preview, :23-27 hidden `#grand-inventory-sets-all` (complete then closest, flat), :28-32 toggle, :6 count `complete.size`. `grand_inventory_controller.ts` `toggleSets` :59-66, `setsToggleTargetConnected` :23-26; `lib/grand_inventory.ts`; CSS `grand-inventory.css` ~:337-350 (phone sets tab forces the list visible). `show.turbo_stream.erb` already serves the cards grid (pagy `GRID_SIZE` :37, `#collection-slots`, `collection-pages`): give sets their own page param and stream branch or route.
- **Profile titles** -- `own_profiles_controller.rb#show` :8 (sheet inline in a `BottomSheetComponent`), `own_profile_sheets_controller.rb#show` → `load_title_sheet` :11-14 (`/me/sheets/title`, `page: true`), `queries/game/profile_titles.rb` :8-27 (SQL DISTINCT ON then Ruby sort `[-rank index, -season_number, kind, key]`), `game/active_profile_title.rb:3-5` (finds the worn title in the full list it is given: keep passing the full list), `game/choose_profile_title.rb:21` (server check on the full list, unchanged), `views/own_profiles/_title_sheet.html.erb` :8-15, `_title_choice.html.erb` (`button_to PATCH personalization_title_path` :8; worn title a close button :4; "None" first :6).
- **Release notes** -- `release_notes_controller.rb#index` :2-5, `accounts/release_notes.rb:25-29` (`published`: Ruby filter and `ReleaseVersion` sort), `views/release_notes/index.html.erb` :10-23.
- **Credits** -- `pages_controller.rb#credits` :44-48, `accounts/credit_donor.rb:9` (`order(:created_at, :id)`), `views/pages/credits.html.erb` :47-49 after static `Credits::BETA_TESTERS`, `concerns/markdown_negotiation.rb:41` (`render_markdown` renders the same template).
- Tests: `grand_inventories_controller_test.rb` :26, :117, :151; `test/system/grand_inventory_test.rb:28`; `grand_inventory.test.ts`; `test/domains/game/profile_titles_test.rb`; `own_profile_sheets_controller_test.rb` :11, :44, :51; `profile_titles_controller_test.rb`; `own_profiles_controller_test.rb`; `active_title_display_test.rb:41`; `test/system/me_page_test.rb` :102, :192; `release_notes_history_test.rb` :14, :40, :51, :62, :68; `test/domains/accounts/credit_donors_test.rb`; `pages_controller_test.rb:718`; `markdown_negotiation_test.rb`.

## Tasks & Acceptance

**Execution:**
- [x] `grand_inventories_controller.rb`, `_sets.html.erb` (+ stream branch), JS/CSS only if the revealed list needs it -- paged full sets list, preview and count unchanged
- [x] `own_profile_sheets_controller.rb`, `own_profiles_controller.rb`, `_title_sheet.html.erb`, `_title_choice.html.erb` (+ stream) -- paged titles, worn title on its own, headings once
- [x] `release_notes_controller.rb`, `release_notes/index.html.erb` (+ stream) -- paged notes
- [x] `pages_controller.rb#credits`, `credits.html.erb` (+ stream) -- paged donors in HTML, all in Markdown
- [x] `config/locales/en.yml`, `fr.yml` -- links labels, both files
- [x] Tests: rewrite those affected; cover every matrix row in controller tests; a system test scrolling the phone sets tab to page 2

**Acceptance Criteria:**
- Given a season with 300 sets, when the player opens the grand inventory, then the full sets list sends one page and the rest load on scroll, while the preview and the complete count are unchanged.
- Given a player with 200 titles wearing one from the last page, when they open the titles sheet, then the worn title shows at the top and can be kept.

## Design Notes

Page size 30 rows. Every list here is already a Ruby Array (sorted in Ruby) except donors (SQL order): slice with pagy `:offset`.

## Review Triage Log

Pass 1 (quick): high 0, medium 2, low 1, false 0, maybe-false 0.

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| `layouts/_list_more` duplicates `market/_row_pages` and `.list-more` duplicates the market and deck load-more classes | medium | patch | Same nav, link and hidden fallback; `market/_row_pages` now renders `layouts/_list_more`, `market.rows.more` dropped. |
| The titles sheet on Me scrolls inside `.bottom-sheet__body`, so the next page loads only once the link is truly visible | medium | patch | `next_page_controller.ts` observed with the window as root; it now takes the nearest `.bottom-sheet__body` as root. |
| `rel=next` links opened as HTML (new tab, Hotwire Native tap) show page N alone; `/inventory/sets` HTML drops `page`; a worn title on page 1 is missing from page N | low | defer | Same fallback as `decks/_pages` and `markets/_pages`; the automatic load is unaffected. |

## Implementation Notes

Integrated as 5ee0d0fe (constant scope fixed in `TitleSheetLoading`), review patches d0a8b14f. Controller and system tests of the lot green; full suite 6893 runs green.

## Verification

**Commands:**
- `bin/rails test` -- expected: green
- `bin/rails test test/system/grand_inventory_test.rb test/system/me_page_test.rb` -- expected: green
- `npm run test:js && npm run format:check && npm run lint:css` -- expected: green
- `bin/rails zeitwerk:check && bundle exec packwerk check && script/check_planning_references && script/check_file_sizes` -- expected: clean
