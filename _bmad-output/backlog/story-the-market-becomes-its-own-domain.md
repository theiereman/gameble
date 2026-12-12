---
id: story-the-market-becomes-its-own-domain
type: story
title: "The market becomes its own domain, depending on Game, that packwerk checks"
parent: none
covers: []
after: [story-the-game-core-no-longer-calls-the-market]
assignee: ""
refined: false
hitl: true
risk: medium
estimate: ""
---

# The market becomes its own domain, depending on Game, that packwerk checks

## Description

Once the core no longer calls the market (`story-the-game-core-no-longer-calls-the-market`), move the market's code from `app/domains/game/` to a new package `app/domains/market/` whose `package.yml` declares `Market → Game, Catalog, Accounts`. Packwerk then refuses any new call from the core into the market, and the `Game` domain shrinks by about 5,300 lines.

Keep the `Game::Market::*` namespace: event type names such as `Game::Market::CardListed` are stored in `event_store_events` and read back (feed, achievements, export), so renaming them would break the history. Zeitwerk maps `app/domains/market/app/*/game/market/` to `Game::Market` like today.

This is the third step of splitting `Game`, after `story-game-reads-catalog-through-its-relations` and `story-the-game-core-no-longer-calls-the-market`.

## Acceptance Criteria

1. **The market lives in its own package**
   **Given** the repository after the change
   **When** `bundle exec packwerk check` and `packwerk validate` run
   **Then** both pass, `app/domains/market/package.yml` depends on Game, Catalog and Accounts, and no package depends on the market except the web layer
2. **Nothing else changes**
   **Given** the full test suite, `bin/rails zeitwerk:check` and the market system tests
   **When** they run
   **Then** they pass with no test edited except file moves, and every stored event still loads
3. **The architecture says so**
   **Given** the architecture's domain diagram and AGENTS.md's dependency rule
   **When** the ticket ships
   **Then** both name the Market domain and its dependencies

## Boundaries

- Must not change: constant names, event type names, table names (`game_market_*` stay as they are), routes, any behaviour.
- Not in scope: renaming tables or constants; the duels.

## Notes

- Raised by the whole-codebase review of 2026-12-09.
- `git mv` only, so history follows the files; one commit for the move, one for the package and documentation changes.
- Check the autoload paths and the packwerk `package_paths` / `packs.yml` for the new root, and the tests' folder (`test/domains/game/market` → `test/domains/market`, optional).
