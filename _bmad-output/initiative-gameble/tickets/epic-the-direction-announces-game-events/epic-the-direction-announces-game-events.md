---
tracker_id: ""
key: ""
type: epic
title: "The Direction announces game events"
parent: initiative-gameble
status: done
covers: []
after: []
assignee: ""
risk: medium
estimate: ""
estimate_basis: ""
---

# The Direction announces game events

## Description

When something happens in the game that the whole community should hear about (a season published, a market change, a record), the Direction's voice announces it: a model writes a short draft from the event's facts, staff read it and publish it into the exceptional communications, and a hand-written fallback shows when no key is set or the model fails. Staff messages always outrank generated ones.

## Outcome

For the players: an event is announced in the Brotherhood's voice the day it happens, not only in a feed line. For the author: a few announcements a day at the cost of a few euros a month, with no text reaching players that staff did not read.

## Requirements

- R1 — A client asks a Claude model for an announcement draft in French and English from a JSON of facts only (no player data), following a JSON schema; with no API key, an API failure or a refusal it gives nothing and the fallback text is used. The model is Haiku by default and changeable by configuration. (forge: global announcements; the existing `Accounts::ClaudeWriter` is the pattern)
- R2 — A game event that warrants an announcement enqueues a job after commit; the job asks for a draft and stores it unpublished; the handler never calls the model inside the transaction. (AGENTS.md rules)
- R3 — Staff see the drafts in the back office, edit and publish one into the exceptional communications; nothing generated reaches players unpublished, and staff are notified when a draft awaits their validation. (forge: staff first; author, 2026-12-16)
- R4 — Each triggering event has a hand-written fallback pair in French and English that staff can publish when no draft exists. (forge: fallback)
- R5 — A daily spend guard limits the number of generated drafts and can be switched off. (forge: cost, under 5 euros a month)

## Done when

1. Publishing a season creates one unpublished draft in French and English that staff can edit and publish.
2. With no API key the same event offers the fallback text and nothing breaks.
3. A published generated announcement shows on the hub in the slot, and a staff communication published later replaces it.
4. The spend guard stops drafts past its daily limit and a switch turns it off.

## Boundaries

Drafts from game facts, staff publication and the fallback. Not personal messages, not automatic publication without a staff reading, not a new scheduling screen.

## References

- input — _bmad-output/initiative-gameble/forge-ai-brotherhood-communications/forge-ai-brotherhood-communications.md
- constraint — _bmad-output/initiative-gameble/spec-gameble/brotherhood-tone.md
- input — app/domains/accounts/app/clients/accounts/claude_writer.rb (existing Claude client) and the back office announcements (app/controllers/back_office/announcements_controller.rb)

## Notes

- Decision (2026-12-16): Haiku writes the global announcements; the forge priced it around 1.35 dollars a month under 100 active players, and even Fable stays near 1.5 dollars a month for a few announcements a day.
- Decision (author, 2026-12-16): generated announcements are drafts that staff validate and publish, never published on their own, and staff get a notification that a draft awaits.
- Unknown: the list of events that trigger an announcement is not settled (season published, market changes, new mechanic, records); entry 2 starts with the season publication and the author adds the others.
