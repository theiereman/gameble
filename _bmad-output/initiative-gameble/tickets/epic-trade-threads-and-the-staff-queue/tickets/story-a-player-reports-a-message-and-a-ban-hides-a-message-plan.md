---
title: 'A player reports a message, and a ban hides a message'
type: 'feature'
ticket: '3'
created: '2026-12-16'
status: built
baseline_revision: 'c32c3090eba194e870297aa5de2308d3776a3e38'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: 'quick'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-trade-threads-and-the-staff-queue/epic-trade-threads-and-the-staff-queue.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R3

**Problem:** A player has no way to report an abusive message, and a banned author's words stay in the other player's thread.

**Approach:** A report from a message row, resolved by the server through `MessageForReport` and stored with the text as seen; a ban hides the author's messages, an unban gives back the ones the ban hid.

## Boundaries & Constraints

**Always:** The server fills in the reported player, the message token and the text; params carry only the reason. Only a participant of the thread reports the other player's shown message. A GET writes nothing. Hiding and revealing go through operations called by the ban and unban handlers.

**Never:** Export and erasure of messages (entry 4), the staff queue and its count (entry 5), the layouts (entry 7).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R3-1 | Report | participant, other player's message | report with kind `trade_message`, token, text and author | thanks line |
| R3-2 | Outsider or own message | not in the thread, or the author | nothing written | not found |
| R3-3 | Ban | author banned | their messages hidden by `ban`, the other player no longer sees them or counts them | none |
| R3-4 | Unban | author unbanned | messages hidden by `ban` shown again; staff-hidden ones stay hidden | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/conversations/message_for_report.rb` -- the subject of a report.
- `app/domains/game/app/operations/game/conversations/hide_messages_of_banned_player.rb`, `show_messages_of_unbanned_player.rb`; handlers `PlayerBanned` (one step more) and new `PlayerUnbanned`, subscribed in the `ban` section.
- `app/controllers/reports_controller.rb#message`, route `messages/:token/report`; `BanPlayer` already handles `trade_message` reports.
- `app/views/trade_messages/_message.html.erb`, `_report_menu.html.erb`, `app/views/reports/_message_dialog.html.erb`, locales.

## Tasks & Acceptance

**Execution:**
- [x] query, two operations, handlers, controller action, route
- [x] row menu and dialog, locales, fixture regenerated
- [x] domain, controller tests

**Acceptance Criteria:**
- R3: WHEN a participant reports the other player's message, a report carries its text and author.
- R3: WHEN the author is banned, the other player no longer sees their messages; WHEN unbanned, those the ban hid return.

## Implementation Notes

- [ASSUMPTION] Reasons offered for a message: cheating or abuse, harassment, other (the profile list without the username reason). Strings: "Report this message", "Why are you reporting this message?", "The moderation team will review this message. The author will not see who reported it.", row menu labels "More actions on %{name}'s message from %{time}" and "Report %{name}'s message from %{time}" (fr equivalents).
- The report ends on a redirect to the trade with the thanks line in a flash.
- A thread already open does not drop a hidden message live; it goes at the next load.

## Plan Change Log

## Review Triage Log

Quick pass by the builder: no blocking finding.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test <touched files>` -- expected: pass
- the checks listed in the ticket constraints -- expected: exit 0
