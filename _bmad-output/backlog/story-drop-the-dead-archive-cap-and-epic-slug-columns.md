---
id: story-drop-the-dead-archive-cap-and-epic-slug-columns
type: story
title: "The dead archive cap and roadmap epic slug columns are dropped"
parent: none
covers: []
after: []
assignee: ""
refined: false
hitl: false
risk: low
estimate: ""
---

# The dead archive cap and roadmap epic slug columns are dropped

## Description

Two groups of columns are written by no code and read by none. The first step of removing them is shipped: `Game::Market::Settings` and `Catalog::RoadmapMilestone` list them in `ignored_columns`, so the running application no longer knows them. This story is the second step, the drop, and it ships in the release after the one that carries the `ignored_columns` commit, never in the same release, so the previous version of the code, still running during the deploy, does not read a column that is gone.

- `game_market_settings`: `archive_cap_rare`, `archive_cap_window_days_rare`, `archive_cap_epic`, `archive_cap_window_days_epic`, `archive_cap_legendary`, `archive_cap_window_days_legendary`, with their six check constraints (`game_market_settings_archive_cap_<rarity>_check`, `game_market_settings_archive_cap_window_days_<rarity>_check`). The weekly purchase limit is now the constant `Game::Market::ArchiveCaps::WEEKLY_PURCHASES`.
- `catalog_roadmap_milestones`: `epic_slug`, nullable since the roadmap is edited whole in one form; its unique index is already gone.

## Acceptance Criteria

1. **The columns are gone**
   **Given** a database migrated from the repository after the change
   **When** `db/schema.rb` is regenerated from the migrations
   **Then** neither table has the columns above nor the six check constraints, and the diff of `db/schema.rb` holds only those removals

2. **The drop is safe during a deploy**
   **Given** the release carrying the `ignored_columns` commit is in production
   **When** the drop migration runs
   **Then** it uses `safety_assured` only where strong_migrations requires it for a column drop after `ignored_columns`, and the check constraints are removed before the columns

3. **The ignore lines leave with the columns**
   **Given** the columns no longer exist
   **When** the models load
   **Then** `Game::Market::Settings` and `Catalog::RoadmapMilestone` carry no `ignored_columns` for them, and the economy settings screen, `Game::Market::ChangeSettings` and the roadmap form still work

## Boundaries

- Must not ship in the same release as the `ignored_columns` commit.
- Not in scope: any other column of these tables, the weekly purchase limit itself.

## Notes

- Raised by the architecture audit of 2026-12-09; the architecture was amended to say the caps are a constant and the roadmap is staff data.
- Before writing the migration, grep `archive_cap` and `epic_slug` again: nothing outside `db/migrate` and `db/schema.rb` should name them.
- `Settings#successor` copies `attributes`, so a version created after the drop simply has fewer attributes; no fixture or test may pass `archive_cap_*`.
- Regenerate `db/schema.rb` on Postgres 18 from the migrations, as AGENTS.md describes.
