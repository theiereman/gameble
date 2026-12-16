---
title: 'The contract release after the beta'
type: 'chore'
ticket: '9'
created: '2026-12-09'
status: done
baseline_revision: '84653ae3032d693846ad23d6c750f0b64bd77175'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['self-read']
review_loop_iteration: 0
followup_review_recommended: false
context: ['{project-root}/AGENTS.md']
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** The alpha left schema behind that nothing reads any more: the `game_duel_stats` and `game_feature_flags` tables, `game_duels.practice` and `bot_archetype`, `game_feed_entries.moves`, and the `duel_stats` feed kind with its rows, checks and index. The ticket text built here is the one amended on branch `feature/lanes-duel` (entry 9, AD-82 step 1), which replaces develop's.

**Approach:** Drop now only what production's code (tag `v1.4.9`) does not load: the two tables (no model at the tag), the `duel_stats` kind (its rows deleted by the migration, its checks swapped for ones without it, its index dropped), and swap `game_duels_version_2_check` for one that does not name `practice` or `bot_archetype`. The three columns stay one more release: `v1.4.9`'s `Game::Duel` and `Game::FeedEntry` load every column (no `ignored_columns`, `partial_inserts` off under `load_defaults 8.1`, so `Duel.create!` and `FeedEntry.create!` in `record_repost` insert them), so dropping them while the old container still serves during the deploy breaks those inserts. Develop's models ignore them now; their drop moves to the later contract release (AD-82 step 5).

## Boundaries & Constraints

**Always:** expand/contract per strong_migrations: checks added `NOT VALID` in one migration and validated in the next; indexes dropped concurrently in their own migration; every migration reversible (`down` restores the old shape; the row deletion's `down` restores no rows). Migration versions from `20261209100000`. A finished version-1 duel keeps `game_duel_rounds`, the draw orders, the scores and `forfeited_by`. `db/schema.rb` regenerated from migrations. No planning ids in code, tests or migrations.

**Never:** drop `practice`, `bot_archetype` or `moves` in this release; touch `game_duel_rounds`, `forfeited_by`, version-2 columns (`shooter`, lives, `shot_days`, seum); delete feed rows other than `duel_stats`; run anything against production (the count is the author's).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Leftover posts | `duel_stats` rows (with reactions) before migrating | rows deleted, reactions and reaction notices cascade, kind check then validates | none |
| Feed entry with no player | insert of any kind with `player_id` NULL after migrating | refused (`player_id` back to NOT NULL) | `ActiveRecord::NotNullViolation` |
| Old kind | insert of kind `duel_stats` after migrating | refused | `ActiveRecord::CheckViolation` |
| Version-2 duel | `rules_version: 2` duel, `practice` and `bot_archetype` left to defaults | accepted; the rest of the old version-2 rules still refused | check violation as before |
| Finished version-1 duel won by forfeit | finished v1 duel with `forfeited_by` | its result screen opens with score and "gave up" line | none |
| Rollback | migrations run down | old checks, index, tables and nullable `player_id` back | none |

</intent-contract>

## Code Map

- `db/schema.rb` -- current shapes: `game_duel_stats` (l.635, FK to `catalog_card_seasons`, 16 checks), `game_duels` checks (`game_duels_version_2_check`, `game_duels_bot_archetype_check`), `game_feature_flags`, `game_feed_entries` (`moves`, `index_game_feed_entries_one_duel_stats_per_week`, `game_feed_entries_duel_stats_check`, `_set_check`, `_kind_check`). Regenerate, never hand-edit.
- `db/migrate/20261115100000_create_game_duel_stats.rb`, `20261118140000_create_game_feature_flags.rb` -- original definitions to restore in `drop_table` blocks.
- `db/migrate/20261115160001_add_duel_stats_to_game_feed_entries.rb` -- the pre-duel_stats kind and set checks (and `player_id` was NOT NULL before it).
- `db/migrate/20261202120000_add_version_2_columns_to_duels.rb` l.75-80 -- source form of `game_duels_version_2_check`; `20261208100000`/`100001` -- the add-then-swap pattern; `20261027100001` -- the ignored-columns contract pattern.
- `app/domains/game/app/models/game/feed_entry.rb` -- `KINDS` lists `duel_stats`; add `self.ignored_columns += %w[moves]`.
- `app/domains/game/app/queries/game/feed_entries.rb` l.54 -- `.where.not(kind: "duel_stats")` to drop.
- `app/domains/game/app/models/game/duel.rb` -- add `self.ignored_columns += %w[practice bot_archetype]` (`practice?` and scope read `mode`, keep).
- `app/frontend/styles/feed-post.css` -- dead `.feed__entry--duel-stats`, `.feed__moves`, `.feed__move` rules and the header sentence about the weekly duel post.
- `test/controllers/feeds_controller_test.rb` l.146 (`KINDS - %w[set verdict duel_stats]`), l.814-824 (leftover post test, inserts `moves`).
- `test/domains/game/duel_version_2_schema_test.rb` -- uses `practice: true` (backfill test l.35-44, `refused { challenged(rules_version: 2, practice: true) }`).
- `test/controllers/duels_controller_test.rb` l.220 `finished_duel` helper -- reuse for the version-1 forfeit test.
- Keep: `duel_stats.*` locale keys and helpers (version-1 stat names on a finished duel), `DuelScreen#forfeited?`, `DuelAchievementMetrics` (`forfeited_by`).

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/20261209100000_delete_duel_stats_feed_entries.rb` -- `DELETE FROM game_feed_entries WHERE kind = 'duel_stats'` in `safety_assured`; empty `down` -- no deployed code writes the kind since 1.4.5, and the swap below needs the rows gone.
- [x] `db/migrate/20261209100001_add_feed_entry_checks_without_duel_stats.rb` -- add `NOT VALID` `game_feed_entries_kind_v2_check` (the seven kinds), `game_feed_entries_set_v2_check` (set check with `set OR verdict` only), `game_feed_entries_player_id_null` (`player_id IS NOT NULL`).
- [x] `db/migrate/20261209100002_swap_feed_entry_checks_without_duel_stats.rb` -- validate the three, remove `_kind_check`, `_set_check`, `_duel_stats_check`, `change_column_null :player_id, false`, remove the null check; explicit `down` restoring the old checks (validated) and nullable `player_id`.
- [x] `db/migrate/20261209100003_remove_one_duel_stats_per_week_index.rb` -- `disable_ddl_transaction!`, `remove_index ... algorithm: :concurrently` with its full definition for reversal.
- [x] `db/migrate/20261209100004_drop_game_duel_stats.rb`, `..100005_drop_game_feature_flags.rb` -- `drop_table` with the original block (columns, FK, unique index, checks) so `down` recreates them.
- [x] `db/migrate/20261209100006_add_game_duels_version_2_check_without_alpha_columns.rb` / `..100007_swap_...` -- `game_duels_version_2_shape_check` = old version-2 check minus `NOT practice AND bot_archetype IS NULL` (keeps `forfeited_by IS NULL`), `NOT VALID`; then validate it and remove `game_duels_version_2_check` (down re-adds it).
- [x] `app/domains/game/app/models/game/duel.rb`, `feed_entry.rb`, `queries/game/feed_entries.rb` -- ignored columns, `KINDS` without `duel_stats`, the `where.not` gone.
- [x] `app/frontend/styles/feed-post.css` -- remove the dead duel stats post rules and sentence.
- [x] tests -- update `feeds_controller_test.rb` (filter list; replace the leftover-post test by one that a `duel_stats` row and a player-less row are refused), `duel_version_2_schema_test.rb` (drop the backfill test and the `practice` refusal; assert a version-2 duel row no longer needs the alpha columns), new `test/domains/game/contracted_alpha_schema_test.rb` (tables gone, index gone, `Duel` and `FeedEntry` ignore their columns), `duels_controller_test.rb` (a finished version-1 duel won by forfeit opens with its score and the "gave up" line).
- [x] `db/schema.rb` -- regenerate from migrations (AGENTS.md command, `rm -f tmp/migrated_schema.rb` first).
- [x] `_bmad-output/initiative-gameble/tickets/epic-duel-beta-rewards-record-and-release/tickets/tickets.toml` -- entry 9 description, verify and `after = []` copied from `feature/lanes-duel`.
- [x] `_bmad-output/initiative-gameble/deferred-work.md` -- section: drop `game_duels.practice`, `bot_archetype` (with `game_duels_bot_archetype_check`) and `game_feed_entries.moves` in the next contract release, once a release with the `ignored_columns` is deployed; why.

**Acceptance Criteria:**
- Given the migrated schema, when `db/schema.rb` is regenerated from migrations, then it has no `game_duel_stats`, `game_feature_flags`, `duel_stats` kind, check or index, `player_id` is NOT NULL, and `game_duels_version_2_check` is replaced by a check naming neither `practice` nor `bot_archetype`.
- Given a database with `duel_stats` rows and their reactions, when the migrations run up then down then up, then each run succeeds and no `duel_stats` row is left.
- Given a finished version-1 duel won by forfeit, when its seat opens it, then the result shows its score and the forfeit line.

## Implementation Notes

- With `ignored_columns`, `Game::Duel.find` selects named columns instead of `*`, so `updated_at` matched `duel_view_test.rb`'s `/INSERT|UPDATE|DELETE/i`; the regex now takes word boundaries.
- The version-1 forfeit test plays three rounds with `start_duel`/`play_round` rather than `finished_duel`: a version-1 result reads its score from the rounds, not the stored scores.
- Rollback check: after `db:rollback STEP=8` the dumped schema equals the previous `db/schema.rb` byte for byte (header aside); re-running up with a fresh `duel_stats` row deletes it and dumps the same schema as the first run.

## Plan Change Log

## Review Triage Log

- Pass 1 (quick, one read of the whole diff by the builder; the author asked for fast tickets and a deeper pass over all the work later): 0 high, 0 medium, 0 low. Checked: the version-2 shape check keeps every clause of the old one but `NOT practice AND bot_archetype IS NULL`; each `down` restores the previous schema (dump identical after `db:rollback STEP=8`); the `duel_view_test.rb` regex change is caused by `ignored_columns` selecting `updated_at` by name, not a weakened assertion; `player_id` back to NOT NULL holds because the dropped duel stats check already required a player on every other kind.
- Verification: 182 runs on the touched files and 2810 runs over `test/domains/game`, `test/models`, `test/lib`, 0 failures; migrations up, down, up on a database holding a `duel_stats` row; schema regenerated from migrations equals `db/schema.rb`; packwerk, zeitwerk, planning references, file sizes, rubocop, stylelint and prettier clean.

## Auto Run Result

Status: built. Dropped: `game_duel_stats`, `game_feature_flags`, the `duel_stats` feed kind with its rows, checks and index; `game_duels_version_2_check` replaced by `game_duels_version_2_shape_check`. Deferred to the next contract release (deferred-work.md): `game_duels.practice`, `bot_archetype`, `game_feed_entries.moves`, now in `ignored_columns`.

## Design Notes

Why not drop the three columns now: Kamal boots the new container (its entrypoint runs `db:prepare`) while the old one still serves. `v1.4.9`'s models cached every column and insert all of them, so the old container's challenges and reposts would fail until the switch. With `ignored_columns` deployed first, the later drop is a plain `remove_column` under `safety_assured`, and no check needs replacing then (done here).

Release time (the author): before deploying, the read-only count of the rows the first migration deletes:
`bin/kamal app exec -d production --roles web --reuse 'bin/rails runner "puts Game::FeedEntry.where(kind: %(duel_stats)).count"'`

## Verification

**Commands:**
- `bin/rails test <touched test files>` with the worktree's own `DATABASE_URL`, `PARALLEL_WORKERS=4` -- pass
- migrations `db:migrate`, `db:rollback STEP=8`, `db:migrate` on the worktree DB with a seeded `duel_stats` row -- succeed
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `script/check_planning_references`, `script/check_file_sizes`, `bundle exec rubocop <changed files>`, `npm run lint:css`, `npm run format:check` -- clean

**Environment (this worktree):** prefix every Rails command with `DATABASE_URL=postgres://postgres:postgres@localhost:5433/gameble_test_w539 PARALLEL_WORKERS=4 CHROME_BIN=/usr/bin/chromium` (Postgres already runs on 5433; another build uses its own DB at the same time; create the DB with `db:create` if missing). `npm ci` is done. Never run the whole system suite or `bin/ci` (the machine runs out of memory). Do not commit, push or touch any other checkout; leave the changes uncommitted in this worktree. Use `/usr/bin/git` if a git command is rewritten; run git only inside this worktree, one plain command at a time.
