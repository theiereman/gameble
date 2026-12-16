---
title: 'Messages in the export and in an account deletion'
type: 'feature'
ticket: '4'
created: '2026-12-16'
status: done
baseline_revision: '9b85ad192fdc14a9df2e6c495cf47fa54dcaac49'
route: 'full'
route_source: 'auto'
risk: 'low'
review: 'quick'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-trade-threads-and-the-staff-queue/epic-trade-threads-and-the-staff-queue.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R4

**Problem:** A player's trade messages are missing from their data export, and a hard delete of the player row would hit the messages' foreign key.

**Approach:** `Game::ExportOf` lists the messages the player wrote and `PlayerExport` writes them; `ReleasePlayer` deletes the player's messages and read pointers; the delete dialog names them.

## Boundaries & Constraints

**Always:** Only the player's own messages are exported, hidden ones included; the other player's thread and the conversation row stay. The delete dialog names every table that names a player, in both locales.

**Never:** Message reports and ban hiding (entry 3), the privacy notice wording (entry 8), the other player's messages.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R4-1 | Export | player wrote messages | listed oldest first with trade token, body, time; none by the other player | none |
| R4-2 | Deletion | player wrote messages and holds pointers | both gone; other player's messages still read | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/export_of.rb` -- `messages` section (`MessageRow`).
- `app/models/player_export.rb` -- `messages` key after `squadWars`.
- `app/domains/game/app/operations/game/release_player.rb` -- deletes `ConversationRead` and `Message` rows of the player.
- `config/locales/{en,fr}.yml` -- delete dialog note; `test/frontend_fixtures/delete_dialog.html` regenerated (it also picks up earlier squad wording drift).

## Tasks & Acceptance

**Execution:**
- [x] export query and section, release steps, dialog item in both locales, fixture
- [x] domain test of export and release; export section lists and dialog table list updated

**Acceptance Criteria:**
- R4: WHEN a player exports, the messages they wrote are listed and none by the other player.
- R4: WHEN a player's account is deleted, none of their messages or read pointers remain and the other player's messages still read.

## Implementation Notes

- [ASSUMPTION] Delete-dialog item: "your trade messages" / "vos messages d'échange", placed after the squad item.
- Export row: trade token, body, sentAt; the other player is not named, as for trades.

## Plan Change Log

## Review Triage Log

Quick pass by the builder: no blocking finding.

## Verification

- `bin/rails test app/domains/game/test/conversations/message_export_and_release_test.rb`
