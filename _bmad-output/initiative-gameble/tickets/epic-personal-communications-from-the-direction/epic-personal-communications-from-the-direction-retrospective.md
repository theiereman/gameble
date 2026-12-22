---
epic: epic-personal-communications-from-the-direction
date: 2026-12-22
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Personal communications from the Direction

## Epic summary

- Epic file: [epic-personal-communications-from-the-direction.md](epic-personal-communications-from-the-direction.md), Requirements R1 to R6 and five `Done when` criteria.
- Tickets, all done: 64.1 week facts, 64.2 situations, 64.3 template library, 64.4 seven-day choice, 64.5 hub window, 64.6 English and FAMILLE, 64.7 wider streak situations. In production since v1.7.1.
- The author's commit `b98a4552b` then moved the message into a staff memo not shown on phones.
- Evidence: epic file, `tickets.toml`, the seven plans, current code and locale files. No tests, server or migrations were run.

## Done when

1. Fourteen situations show their message with the right figures, in the player's language: **met on screens of 720px and more**. Both locales hold 239 templates over the 14 situations. Phones show nothing (`app/frontend/styles/hub-responsive.css:56`); private and bot players get the daily message by design.
2. Same mechanism not twice in 7 days: **met for recorded views** (`game/personal_message_choice.rb`). Once all of a situation's mechanisms are seen, the least recently seen returns (intended, 64.4).
3. No model on hub load: **met**, `game/hub_personal_message.rb` reads only the locale library.
4. A published staff communication takes its own windows: **met**, 06:00 and 18:00 against 12:00 for the personal one (`accounts/direction_communication.rb`).
5. Personal in one window of the day, the Direction's in the others: **met** in code (window 12:00 to 17:59 UTC).

## Open items

### Bug or risk in code

- The pick reads live week facts (`app/domains/game/app/queries/game/hub_personal_message.rb:9`). A player who sees a message at 12:05, then pulls a very rare card, gets a different one on reload, and the beacon records a second mechanism that day.

### Author decision

- The view history (and the folded notes) are not in the personal-data export (`app/models/player_export.rb`), and the privacy retention text does not state the 30-day purge.
- "Very rare" means epic or legendary (`player_week_facts.rb`, `VERY_RARE_FROM_TIER`), marked "to confirm" in 64.1; no explicit confirmation is recorded.

### Nice to have

- The listing rule is written both in `player_week_facts.rb:31-32` and in `Game::Fortune.listed`, so they could drift.
- At 12:00 the server still reads the week facts and picks a message for a phone, which never displays it (the beacon is not sent there, `service_note_controller.ts`).

## Since fixed or settled

- English library and FAMILLE register, and the personal messages as shipped: approved by the author (`pending-approvals.md`, "Settled on 2026-12-22", 64.6).
- Tone conflict on addressing players: `brotherhood-tone.md` amended with a hub exception (`b0ee6daec`).
- Beacon after midnight recorded in the wrong day (64.4): fixed, the beacon carries its window (`record_personal_message_seen.rb`, `shown_window`).
- Concurrent double beacon (64.4): fixed, `player.lock!` with the check inside the transaction.
- Streak thresholds: widened by 64.7 (broken streak 2 to 4 days, long streak 14).
- The "série" wording: kept by the author on 2026-12-16 (epic Notes).

## Action items

1. Decide whether the day's message should stay fixed once seen; if so, have the choice prefer the recorded view of the current window. Owner: author.
2. Decide on the export and the retention wording. Owner: author.
3. Note in the epic that the message is not shown on phones. Owner: author.

## Acceptance verdict

**accepted-with-open-items**. All five criteria are met by reading the code, the first within the author's later choice to show no note on phones. The open items are low or medium and none blocks.

## Open questions

- The rendering of each situation with real player figures was not observed.
