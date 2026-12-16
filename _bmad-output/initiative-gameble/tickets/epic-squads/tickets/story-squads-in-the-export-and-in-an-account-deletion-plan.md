---
title: 'Squads in the export and in an account deletion'
type: 'feature'
ticket: '9'
created: '2026-12-16'
status: done
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-squads/epic-squads.md'
---

## Intent

**Problem:** The data export ignores the squad, its invitations and the text of the reports a player filed, and the delete dialog does not say what happens to a squad the player leads.

**Approach:** `Game::ExportOf` gains `squad` and `squad_invitations`, `Accounts::ExportOf` gains the subject and text of each filed report, `PlayerExport` writes them, and the dialog wording names the hand-over or dissolution.

## Implementation Notes

- `ReleasePlayer` already runs `RemovePlayerFromSquad` (through `DropFriendsAndTrades`) and deletes invitations on either side, exclusions and squad notices (entries 2 and 4); this entry adds a test that a released leader hands the squad over and leaves none of those rows.
- The export names the squad through `DisplayName` for its own member, lists invitations in both directions with the squad name and never the other player, and omits a dissolved squad.
- Deferred: roster rows, war capsules and thread entries belong to the war and thread entries.

## Review Triage Log

Quick pass by the builder: no blocking finding.
