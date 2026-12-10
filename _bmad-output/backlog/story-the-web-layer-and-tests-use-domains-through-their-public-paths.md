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

## Test entries (about 2,200): option 3 chosen by the author

Most are in `test/domains` (1354) and `test/controllers` (471), which build records and assert on models. The author chose option 3 on 2026-12-10:

1. Keep them recorded. Nothing changes; the file stays long and hides a new violation among the old ones.
2. Exclude `test/**` from packwerk. The file shrinks to the real debt; tests may then use any internal.
3. Move each domain's tests inside its package (`app/domains/<domain>/test`). A domain's own tests become legitimate; the test runner, CI and paths change, and controller tests stay recorded.
4. Publish test builders per domain and convert tests over time. The strictest, and by far the most work.
