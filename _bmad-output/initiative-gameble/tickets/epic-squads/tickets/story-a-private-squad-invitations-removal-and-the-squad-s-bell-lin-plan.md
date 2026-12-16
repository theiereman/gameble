---
title: "A private squad, invitations, removal and the squad's bell lines"
type: 'feature'
ticket: '4'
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

**Problem:** A squad can only be public, a leader cannot remove a member, and the bell says nothing about a squad.

**Approach:** Add `game_squad_invitations`, `game_squad_exclusions` and `game_squad_notices` (expand only), the operations `SetSquadVisibility`, `InviteToSquad`, `AnswerSquadInvitation`, `RemoveFromSquad` and `ExpireInvitations` (a step of `SweepJob`), `JoinSquad` gaining `:removed_from_squad`, the policy actions, and the bell's squad lines.

## Implementation Notes

- `RemoveFromSquad` deletes the member row, writes the exclusion and the `removed` notice, then runs `Departure` before publishing, as `LeaveSquad` does. `InviteToSquad` clears the exclusion and writes the `invitation` notice; both write their notice in their own transaction.
- A seat taken (join, create, accept) voids the player's other pending invitations and, when it fills the squad, the squad's; a dissolved squad voids its own. Expired invitations are filtered on read and set by the sweep.
- The bell reads the notices through `Game::SquadNotices`: an invitation while pending and unexpired, a removal for 7 days, a name line for the leader while the name is flagged or confirmed. Keys are `squad-invitation`, `squad-removed` and `squad-name-hidden`, hidden through `MarkBellRead`.
- Deferred: nothing writes a `name_hidden` notice until the name review exists; no controller or screen answers an invitation or removes a member yet (operations and policies only); the war lines of the notices table belong to the war entries.

## Review Triage Log

Quick pass by the builder: no blocking finding.
