---
id: story-the-game-core-no-longer-calls-the-market
type: story
title: "The Game core no longer calls the market: the market answers the core's events"
parent: none
covers: []
after: [story-game-reads-catalog-through-its-relations]
assignee: ""
refined: false
hitl: true
risk: high
estimate: ""
---

# The Game core no longer calls the market: the market answers the core's events

## Description

The `Game` domain is about 17,000 lines, 5,300 of them the market (`Game::Market`). The core and the market depend on each other: about 20 core files call `Market::` directly (`buy_slot.rb`, `release_player.rb`, `accept_challenge.rb`, `handlers/achievements.rb`, …) while the market depends on the core. Packwerk cannot see this cycle because both live in one package.

Invert the core → market calls: the core operation publishes its one event as today, and market handlers subscribed to it do the market's part in the same transaction (handlers run inside the publishing operation's transaction, so atomicity is unchanged). After this ticket no file outside `game/market` references `Game::Market`, which makes the market a leaf and prepares moving it to its own package.

This is the second step of splitting `Game`; the first is `story-game-reads-catalog-through-its-relations`, the third `story-the-market-becomes-its-own-domain`.

## Acceptance Criteria

1. **No core file names the market**
   **Given** the `Game` domain after the change
   **When** searching for `Market::` outside `app/domains/game/app/*/game/market/`
   **Then** nothing is found, and a CI check keeps it that way
2. **Same outcomes, same transaction**
   **Given** each flow that called the market from the core (a ban, a deletion, a release, a slot purchase, a challenge accepted, the achievements)
   **When** it runs
   **Then** the market rows, wallets, ledger entries and notices end exactly as before, committed or rolled back with the core's rows
3. **Handlers stay within the rules**
   **Given** the new market handlers
   **When** they run
   **Then** they publish no event and write only what the architecture allows a handler to write; where a market step must publish today, the ticket records the decision taken with the author

## Boundaries

- Must not change: event names and payloads already stored in `event_store_events`, the lock order (bank lock sorted, then rows, then `Ledger.post` last), any player-visible behaviour.
- Not in scope: moving files to another package (next ticket), the duels (rewritten by the lanes duel; same treatment after it ships).

## Notes

- Raised by the whole-codebase review of 2026-12-09.
- Precedent: squads were kept as a namespace of `Game` to avoid a package cycle (architecture, squads decision). This ticket removes the cycle for the market instead of keeping it.
- Order the handler subscriptions explicitly where the market's part must run before or after another handler (`config/initializers/event_store.rb`), and pin that order with a test.
- Run when the market is quiet and not during the lanes duel build.
