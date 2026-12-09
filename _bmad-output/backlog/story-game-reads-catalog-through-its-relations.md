---
id: story-game-reads-catalog-through-its-relations
type: story
title: "Game reads the catalog through Catalog's relations, never by naming catalog tables in SQL"
parent: none
covers: []
after: []
assignee: ""
refined: false
hitl: false
risk: medium
estimate: ""
---

# Game reads the catalog through Catalog's relations, never by naming catalog tables in SQL

## Description

`Game` writes the names of Catalog's tables in raw SQL 359 times across 45 files (`catalog_card_seasons` alone about 210 times; also `catalog_seasons`, `catalog_cards`, `catalog_sets`, `catalog_set_tiers`, `catalog_set_memberships`, `catalog_card_texts`). Packwerk cannot see these reads, so Catalog's schema is an implicit public API: renaming a column or a table in Catalog breaks `Game` at run time only.

Catalog exposes composable relations (scopes on its models or query objects returning `ActiveRecord::Relation`, e.g. the published card seasons of a season with `id, card_id, rarity`), and `Game` builds its queries from them: as joins, as `IN (subquery)` or as a CTE built from `relation.to_sql`, so the SQL Game runs stays one statement and keeps its plan. The columns a Catalog relation selects become the contract; the table names stay Catalog's own.

`script/check_cross_domain_sql` (in CI since 2026-12-09) already refuses any new cross-domain table name; each batch lowers `config/cross_domain_sql.yml` with `--update` until it is empty.

First step of splitting `Game`; the next ones are `story-the-game-core-no-longer-calls-the-market` and `story-the-market-becomes-its-own-domain`.

## Acceptance Criteria

1. **No catalog table named in Game**
   **Given** the `Game` domain after the last batch
   **When** `script/check_cross_domain_sql` runs
   **Then** `config/cross_domain_sql.yml` lists no file
2. **Same results, same cost**
   **Given** each converted query
   **When** its tests run, and its plan is compared on a production-sized sample for the heavy ones (collection grid, grand inventory, held games, market copies, achievements)
   **Then** the rows are identical and the query count and plan are no worse
3. **Catalog owns its relations**
   **Given** the relations `Game` uses
   **When** reading Catalog
   **Then** each lives in Catalog's queries or models with a name a reader understands, and is tested in `test/domains/catalog`

## Boundaries

- Must not change: any result, the number of queries a screen runs, the tables' schema.
- Not in scope: `Game` reading Accounts' or Steam's tables (none named today), the core → market calls (next ticket).

## Notes

- Raised by the whole-codebase review of 2026-12-09.
- Batches, largest first, each its own commit: (1) the holdings readers: `held_games.rb`, `held_editions.rb`, `spare_copies.rb`, `reserved_copies.rb`, `owned_candidates.rb`; (2) sets and tiers: `set_tier.rb`, `set_showcases.rb`, `pack_set_tiers.rb`, `earned_set_backs.rb`, `sets_in_progress.rb`, `tier_counts.rb`, `rarity_legend.rb`; (3) collection and inventory: `collection_summary.rb`, `collection_tiles.rb`, `collection_states.rb`, `grand_inventory.rb`, `latest_gains.rb`, `best_cards.rb`; (4) the market: `entrustable_copies.rb`, `sellable_copies.rb`, `wanted_copies.rb`, `card_names.rb`, `collection_prices.rb`, `archive_offers.rb`, `wanted_table.rb`, the alt signals; (5) the rest: `achievement_progress.rb`, `export_of.rb`, the season allocation queries, `trade_suggestions/`, the models (`goal.rb`, `custom_set.rb`, `bot_deck.rb`, `copy_filter.rb`).
- Start with a few relations used by most files (published card seasons of a season with `card_id` and `rarity`; a set's members; a card's texts in a locale) and grow them as batches need.
