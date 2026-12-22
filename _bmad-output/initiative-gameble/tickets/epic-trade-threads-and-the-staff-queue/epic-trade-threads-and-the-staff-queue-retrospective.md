---
epic: epic-trade-threads-and-the-staff-queue
date: 2026-12-22
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Trade threads and the staff queue

## Epic summary

- Epic file: [epic-trade-threads-and-the-staff-queue.md](epic-trade-threads-and-the-staff-queue.md), Requirements R1 to R5 and four `Done when` criteria.
- Eight tickets, all `done`, in production since v1.7.1 (2026-12-21). The release ticket (8) holds no record beyond the author's settlement of 2026-12-22.
- Reviews recorded: one quick pass by the builder on the six feature tickets, one quick lens on the sweep.
- Evidence: epic file, `tickets.toml`, the plans, `pending-approvals.md`, targeted reads of the current code. No tests, servers or staging checks were run.

## Done when

| # | State | Evidence (read, not run) |
|---|-------|--------------------------|
| 1 Live exchange; closed thread read-only | met | `post_message.rb:13-30`, `trades/_thread.html.erb`; `trade_thread_test.rb:35,69` |
| 2 Unread on the bell, cleared by reading | met, see item 1 | `unread_messages.rb`, `trade_thread_controller.ts:65-67` |
| 3 Report with text; ban hides | met | `message_for_report.rb`, `handlers/player_banned.rb`; `ban_hides_messages_test.rb` |
| 4 One live staff count, name settled from the list | met, in a different place | `staff_queue.rb`, `staff_queue_stream.rb`; `staff_queue_test.rb:22` |

The shape moved after the tickets: the staff count left the top bar for the player chip's badge, the Back-office line and a dashboard panel (`15ce7a4a2`); the phone fold and bottom sheet gave way to a panel under the board (`5a32b6a6b`); the 500 messages per thread became 250 per author (`post_message.rb:7`, `f37543950`). R5 and the thread-limit note in the epic file are stale.

## Open items

### Bug or risk in code

1. **A message can be marked read without being seen on a phone.** `markRead` asks only that the thread have a layout box (`trade_thread_controller.ts:65-67`, `lib/trade_thread.ts` `isShown`), not that it be on screen. The phone thread now sits under the board, so opening a trade can clear the bell line while the message is below the fold.
2. **A message received in a hidden tab can stay unread.** The read is sent on connect and on list mutations only (`trade_thread_controller.ts:24-30`); nothing listens for `visibilitychange`, so returning to the tab does not clear the bell line until another message or a reload.

Both come from reading the code and were not reproduced.

### Author decision

3. **Unreviewed strings and choices, built as `[ASSUMPTION]`:** the bell line for a message, the three report reasons offered for a message and its dialog copy, and "your trade messages" in the deletion dialog ([2](tickets/story-an-unread-message-lights-the-bell-until-the-thread-is-read-plan.md), [3](tickets/story-a-player-reports-a-message-and-a-ban-hides-a-message-plan.md), [4](tickets/story-messages-in-the-export-and-in-an-account-deletion-plan.md)). The layout plan's fold strings are gone with the fold; its unsent-message label remains.
4. **Staff cannot hide one message.** `hidden_by: "staff"` is read and tested but no application code writes it; only a ban hides messages. Within R3, to decide if moderation needs it.

### Nice to have

- `OpenTradeCount` and `OpenTradeCountsByFriend` repeat the "trades involving this player" relation instead of `Trade.involving` (`open_trade_count.rb:6`, `open_trade_counts_by_friend.rb:6`).
- The three report dialogs each repeat the modal shell, and `TradeSteps` is included whole for one lookup (sweep plan, left on purpose).

## Closed or settled since the plans

- BÊTA tag and first pairing of the release: settled 2026-12-22 (56.8).
- Sheet full height and title focus, not done in the layout ticket: moot, the sheet is gone (`5a32b6a6b`).
- Native top bar not reading the staff slot: moot, the slot is gone (`15ce7a4a2`).
- A banned author's message staying in an open thread until reload: a ban now sends a `trades` notice to counterparts (`player_stream.rb:229-231`), which refreshes the screen. Not observed.
- `trades_screen.html` to regenerate after the sweep: moot, the fixture was deleted with the screen's rebuild (`5a32b6a6b`).
- Privacy notice naming Anthropic: present (`en.yml:5784`). Operations runbook for threads: `docs/operations.md:79-88`.
- No `NOT VALID` check left: no `validate: false` in `db/schema.rb`.
- No device push for a message: decided, not an open item.

## Previous-retro follow-through

Not checked.

## Action items (proposals)

1. Mark a thread read only when its newest message is in the viewport and the page is visible, and try again when the page becomes visible; cover items 1 and 2 with vitest.
2. Author: review the strings of item 3 and decide item 4.
3. Bring R5 and the thread-limit note of the epic file level with what shipped, through `bmad-agent-po`.

## Acceptance verdict

**accepted-with-open-items.** The four criteria are met as far as the code and the tests present show. Two low-severity read-marking risks and two author points remain.

## Could not verify

No test run here; the two read-marking risks and the live removal of a banned author's message were not observed in a browser; the release rehearsal and full system run of ticket 8 are not recorded.

## Follow-up of 2026-12-22

Fixed: the thread is read once its last message is on screen, and again when the reader returns to a tab where a message arrived.
