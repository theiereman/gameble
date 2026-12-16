---
title: 'Squads exist: a player founds, joins, leaves and hands over a public squad'
type: 'feature'
ticket: '2'
created: '2026-12-16'
status: done
baseline_revision: '16eebed64a73ac2065fc8ac2725caa0025a3367c'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-squads/epic-squads.md'
---

## Intent

**Problem:** Squads have no tables or operations, so nothing can found, join, leave or lead one, and `Game::Connections` has no squadmates to read.

**Approach:** Add `game_squads`, `game_squad_members` and `game_player_states.squad_changed_at` (expand only), the crest and name-key rules as constants, the four operations with their events and failure codes, a Pundit policy, the squad world test support, and wire `Connections` to the members.

## Implementation Notes

- Operations live in `Game::Squads`: `CreateSquad`, `JoinSquad` (public squads), `LeaveSquad`, `HandOverSquadLeadership`, and `RemovePlayerFromSquad` (no event), which `ReleasePlayer` runs so a deleted player leaves their squad.
- Lock order: the player's account row `FOR SHARE`, the squad row, then the player's state row.
- Squad fixtures are built by `SquadFixtures#build_squad_world` (test support), not by global fixtures, so existing tests that count players and packs stay unchanged.
- Deferred to later entries: controller rate limits (no controller yet), `Departure` on leave (squadmates are not yet friends of the gates), `:removed_from_squad` (needs exclusions), `Connections.scope` and `since` for squadmates (entry 3).

## Review Triage Log

Quick pass by the builder: no blocking finding.
