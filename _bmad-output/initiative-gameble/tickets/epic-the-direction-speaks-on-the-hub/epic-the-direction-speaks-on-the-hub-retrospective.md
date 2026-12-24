---
epic: epic-the-direction-speaks-on-the-hub
date: 2026-12-22
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: The Direction speaks on the hub

## Epic summary

- Epic file: [epic-the-direction-speaks-on-the-hub.md](epic-the-direction-speaks-on-the-hub.md), Requirements R1 to R6 and four `Done when` criteria.
- Tickets, all done: 62.1 window rotation, 62.2 the 80 messages, 62.3 exceptional communications, 62.4 fit on desktop and phone, 62.5 the CRT screen. In production since v1.7.1.
- After 62.5, the author's commit `b98a4552b` (2026-12-21) replaced the CRT screen with a numbered staff memo under the showcase, folded per player and not shown on phones.
- Evidence: epic file, `tickets.toml`, the five plans, current code. No tests, server or migrations were run.

## Done when

1. Same message in both languages, changes at the window start: **met** in code (`accounts/communication_rotation.rb`, `direction_communication.rb`, key taken from the time alone). The 12:00 window now carries the personal message for some players, by epic 64.
2. No repeat over a cycle, no repeat across cycles: **met** in code (`communication_rotation.rb`); both locales hold 80 daily keys.
3. Exceptional communication takes windows, repeats, then daily messages return: **met** in code (06:00 and 18:00 UTC, `exceptional_communication.rb`, `direction_communication.rb`).
4. Shows on desktop and phone without moving the menu, ticker untouched: **met on desktop only**. A phone shows no note (`app/frontend/styles/hub-responsive.css:56`, `test/system/hub_test.rb` "a phone shows no note"). The author's later commit supersedes the phone half. The menu position is no longer measured with the note.

R5's visible heading "Communiqué de la Direction" is now the section's accessible label; the visible title is "Note de service n° N" (`app/views/pages/_service_note.html.erb`).

## Open items

### Bug or risk in code

- The hub read loads every published exceptional communication and filters in Ruby (`app/domains/accounts/app/queries/accounts/exceptional_communications.rb:23-27`); rows are never deleted, so the cost of the 06:00 and 18:00 windows grows with history. Low.

### Author decision

- The epic Notes still mark "to confirm" the library in locale files, and that an exceptional communication takes 06:00 and 18:00 with a repeat as a day interval. Both are built that way; "Settled on 2026-12-22" does not mention them.
- Record in the epic that phones show no note (criterion 4 and R5 still say desktop and phone).

### Nice to have

- The back-office list does not show which communication is showing now or wins an overlap (`app/views/back_office/exceptional_communications/index.html.erb`).
- A change of message is not announced to assistive tech: the section has a static label and no live region (`_service_note.html.erb`).
- A window refresh that brings nothing is not retried before the next window (`app/frontend/controllers/service_note_controller.ts`, `windowChanged`).
- Dead `.direction-screen` rule left by the CRT screen (`app/frontend/styles/hub.css:31`).

## Since fixed or moot

- Clock-dependent hub fixture test: fixed, time frozen (`test/controllers/pages_controller_test.rb:135`).
- Long exceptional text moving the menu: moot, the note now sits under the showcase (`b98a4552b`).
- Local-storage "already seen" history for daily messages and the CRT typing: removed with the CRT screen (`b98a4552b`).
- The 40 added messages: accepted by the author on 2026-12-16 (epic Notes).

## Action items

1. Author: confirm or change the two assumptions, and note the phone decision in the epic. Owner: author.
2. Delete the dead CSS rule on the next hub change. Owner: orchestrator.

## Acceptance verdict

**accepted-with-open-items**. Criteria 1 to 3 are met by reading the code; criterion 4 holds on desktop and was narrowed by the author's own later change. Nothing open blocks.

## Open questions

- Rendering and layout were not observed in a browser.
