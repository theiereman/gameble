---
id: story-the-web-layer-and-tests-use-domains-through-their-public-paths
type: story
title: "The web layer and tests use domains through their public paths"
parent: none
covers: []
after: []
assignee: ""
refined: false
hitl: true
risk: low
estimate: ""
---

# The web layer and tests use domains through their public paths

The root `package_todo.yml` records code outside the five domains that reaches into their private constants.

## Done: the web layer, duel and deck code aside

Counted as constant and file pairs, `app/` went from 153 entries to 40, the whole file from 2445 to 2319.

- Limits, choice lists and pure value objects live in the Accounts and Catalog `app/values`; the models read them from there.
- Constants and reads of Game and Steam, whose public paths have no values folder, are published by queries.
- Writing help, published changes and the Steam reads are queries over the private clients.
- The presence job is enqueued through `Accounts::NoteLastSeen.later`.
- No public path was added or widened, and no allowance was added.

## Remaining in app/

- 38 entries are duel and deck code, left for the branch that rewrites it. That includes the deck size and policies shown on the how-it-works page, the duel and deck policies, the duel capsule count in the player stream and the friends list of the challenge sheet.
- 2 entries are `CustomSetPolicy` and `PackPolicy`. Each checks `record.is_a?` on the model it guards, so it has to name that class.

## Remaining outside app/

- `config/initializers/event_store.rb` composes the handlers: the composition root names them by design.
- `db/seeds*` write records directly. Moving them onto operations is a separate change, and some seeded states have no operation.

## Done: domain tests live in their packages (option 3, chosen by the author)

A domain's tests are in `app/domains/<domain>/test`, the job, model and rake task tests of its internals included, so they may use those internals. A test that reaches a domain its package does not depend on, or the web layer, is an integration test and stays in `test/domains/<domain>`. `bin/rails` sets `DEFAULT_TEST` so that `bin/rails test`, `bin/ci` and CI run both. Nothing is excluded from packwerk, no `package.yml` changed and no dependency violation is recorded.

Across all `package_todo.yml` files the entries went from 2333 to 1379.

## Remaining in the tests

- 227 entries from the tests inside the packages: other domains' internals.
- 206 from `test/domains` (30 integration tests), 473 from `test/controllers`, 126 from `test/system`, 107 from `test/support`, about 80 from the other folders of `test/`.
- Going further means publishing test builders per domain and converting tests over time (option 4).
