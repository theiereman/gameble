---
title: 'An unread message lights the bell until the thread is read'
type: 'feature'
ticket: '2'
created: '2026-12-16'
status: in-review
baseline_revision: 'daa920d2f5382cb86b8cf0ee1e3f1df3af55d118'
route: 'full'
route_source: 'auto'
risk: 'medium'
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

**Traces:** R2

**Problem:** A player who is not looking at a trade's thread has no sign that the other player wrote.

**Approach:** The thread screen posts a read pointer; `BellItems` computes one line per thread from the pointers; a `conversations` notice on the private stream makes every open bell reload.

## Boundaries & Constraints

**Always:** The line counts the other participant's messages that are not hidden and have an id above the reader's pointer, on every device, hidden through `MarkBellRead` keys. A GET writes nothing; the pointer is written by a POST through an operation that publishes one event. No database id in a URL or DOM id.

**Never:** Message reports and ban hiding (entry 3), export and erasure of pointers (entry 4), the phone fold's unread count (entry 7), push notifications.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R2-1 | Unread message | other player wrote, pointer behind | one bell line with the count | none |
| R2-2 | Thread read | POST read | pointer at the newest shown message, line gone | none |
| R2-3 | Hidden message | `hidden_at` set | not counted | none |
| R2-4 | Stranger | not a participant | nothing written | not found |
| R2-5 | GET of the trade | page opened | no pointer written | none |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/conversations/mark_conversation_read.rb` -- the writer of `game_conversation_reads`, monotonic upsert, event `Game::ThreadRead`.
- `app/domains/game/app/queries/game/conversations/unread_messages.rb` -- count and newest message per thread past the pointer; `BellItems` gains `messages` (`MessageLine`).
- `app/models/player_stream.rb` -- `conversations` topic for the recipient of a message and for the reader of a thread.
- `app/controllers/trade_message_reads_controller.rb`, `app/policies/trade_message_read_policy.rb`, route `trades/:token/messages/read`.
- `app/helpers/bell_helper.rb` (`bell_message_line`), `app/frontend/controllers/trade_thread_controller.ts` (posts the read), `bell_controller.ts` and `lib/events.ts` (`gameble:conversations-updated`).

## Tasks & Acceptance

**Execution:**
- [x] operation, event, query, `BellItems` slot, helper line, locales
- [x] controller, policy, route, stream notices, thread posts the read, bell reloads
- [x] domain, controller, policy, stream, helper and vitest tests; fixtures regenerated

**Acceptance Criteria:**
- R2: WHEN the other player writes, the bell shows one line for the thread; WHEN the thread is read, the line goes on every device.
- R2: WHEN a message is hidden, it is not counted; WHEN a GET opens the trade, nothing is marked read.

## Implementation Notes

- Line key `message:<trade token>:<newest unread message token>`: a newer message changes the key, so a line the player dismissed from the bell returns for it.
- The pointer moves to the newest message shown to the reader and never back. A trade with no thread is read with no write and no event.
- The `message` notice of entry 1 now also carries `topic: "conversations"` for the recipient only; `ThreadRead` tells the reader's other devices.
- [ASSUMPTION] Strings: `shell.bell.message` "%{name} wrote to you on a trade." / "%{name} vous a écrit sur un échange." (the wording given in the design row); action reuses "See"/"Voir".

## Plan Change Log

## Review Triage Log

Quick pass by the builder: no blocking finding.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test <touched files>` -- expected: pass
- the checks listed in the ticket constraints -- expected: exit 0
