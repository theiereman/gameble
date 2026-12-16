---
title: 'A trade has a thread, and a message appears live'
type: 'feature'
ticket: '1'
created: '2026-12-16'
status: done
baseline_revision: '020b5f4d2573399cba63bb84da12f0ce63458905'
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
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/key-social-variants.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R1, R2

**Problem:** Two players with a trade cannot ask each other a question without sending new cards.

**Approach:** The thinnest path through every layer: three tables, `Participants`, `PostMessage`, a thread panel under the trade board, a message pushed to both players' private streams by a job after commit, a Pundit policy and a per-player rate limit.

## Boundaries & Constraints

**Always:** `PostMessage` is the only writer; it takes the trade row `FOR SHARE`, refuses a closed trade, needs a participant still connected to the other and in good standing, a trimmed body of 1 to 1,000 characters, and at most 500 messages per thread. It publishes one event inside its transaction; the broadcast is a job enqueued after commit. No database id in a URL, DOM id, JSON or stream name. A GET never writes. Both locales for every string; every failure code has `errors.game.<code>`.

**Never:** The bell line, the unread pointers' writer and `MarkConversationRead` (entry 2), message reports and ban hiding (entry 3), export and erasure (entry 4), the staff queue (entry 5), the two final layouts, the phone fold and sheet (entry 7). No push notification.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R1-1 | Post on an open trade | participant, body "hello" | row created, conversation created by the first message, event published | none |
| R1-2 | Closed trade | trade accepted, declined, cancelled or expired | nothing written | `:trade_not_open` |
| R1-3 | Long or empty body | 1,001 characters or blank | nothing written | `:message_too_long`, `:message_empty` |
| R1-4 | The 501st message | thread holds 500 | nothing written | `:thread_full` |
| R1-5 | Stranger | not a participant | nothing written | `:trade_not_found` |
| R1-6 | Connection ended | pair no longer connected | nothing written | `:not_connected` |
| R2-1 | Live delivery | message committed | both players' streams append the row once, after commit | none |
| R2-2 | Too fast | past the per-player limit | field keeps its text with a reason | refusal line with the wait |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/operations/game/conversations/post_message.rb` -- new writer; lock pattern of `TradeSteps#lock_trade`, locks nothing else.
- `app/domains/game/app/models/game/conversation.rb`, `message.rb`, `conversation_read.rb` -- rows; `app/domains/game/app/queries/game/conversations/participants.rb`, `trade_thread.rb` -- read side.
- `app/domains/game/app/events/game/message_posted.rb` -- event; `app/models/player_stream.rb` and `app/jobs/player_stream_job.rb` -- notice and the broadcast job after commit (`AfterCommitBatch`).
- `app/controllers/trade_messages_controller.rb`, `app/policies/trade_message_policy.rb`, `config/routes.rb` -- POST `trades/:token/messages`.
- `app/views/trades/_thread.html.erb`, `app/views/trade_messages/*`, `app/views/player_streams/_update.turbo_stream.erb`, `app/frontend/styles/trade-thread.css`, `app/frontend/controllers/trade_thread_controller.ts` -- panel under the board.
- `AGENTS.md`-checked scripts, `config/locales/{en,fr}.yml` -- `trades.thread.*`, `errors.game.*`.

## Tasks & Acceptance

**Execution:**
- [x] migrations and `db/schema.rb` -- three tables, each in its own migration
- [x] models, queries, operation, event, domain tests
- [x] stream notice, job rendering, controller, policy, route, view, style, Stimulus controller
- [x] locales, controller test, vitest test and fixture, system test of two sessions

**Acceptance Criteria:**
- R1: WHEN a participant posts on an open trade, the thread shows the message to both players; once the trade ends the field gives way to the closed line and the messages stay.
- R1: WHEN a third player asks for the thread or posts, the request is refused with not found.
- R2: WHEN one player posts, the other sees the row without a reload.

## Implementation Notes

- A closed trade refuses with the existing `trade_not_open`; the new codes are `message_empty`, `message_too_long`, `not_connected` and `thread_full`, each in both locales.
- The message is delivered by `PlayerStream` (a `message` notice per participant, batched until commit) and `PlayerStreamJob`, which appends the row, updates the count and, for the other player only, writes the announcement into the thread's own live region. The sender's POST answers with the same row (Turbo drops the duplicate by id), clears the field and confirms once.
- DOM ids carry the trade token (`thread-messages-<token>`), never an id; the `game_conversation_reads` table exists but nothing writes it yet (entry 2).
- The panel sits under the board inside the board frame (`trades__stage`); the desktop column and the phone fold are entry 7. A trade in a duel (`in_duel`) is read-only, as `Trade.in_progress` excludes it.
- Rate limit: 10 messages in 30 seconds per player, the wait in the refusal read from `TradeMessagesController::RATE_WINDOW`.

## Plan Change Log

## Review Triage Log

Quick pass by the builder: no blocking finding.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test <touched files>` -- expected: pass
- the checks listed in the ticket constraints -- expected: exit 0
