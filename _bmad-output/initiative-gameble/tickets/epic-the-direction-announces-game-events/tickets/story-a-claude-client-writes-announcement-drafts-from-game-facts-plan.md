---
title: 'A Claude client writes announcement drafts from game facts'
type: 'feature'
ticket: '1'
created: '2026-12-16'
status: built
baseline_revision: 'c301f29b8704055685eede1d6072245f48fea938'
route: 'full'
route_source: 'pinned'
review: 'quick'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: []
deferred:
  - summary: >-
      ANTHROPIC_ANNOUNCEMENT_MODEL is not passed to the containers by config/deploy.yml, so the model stays Haiku in production until it is.
    evidence: |-
      config/deploy.yml env lists only secrets and fixed clear values.
    location: >-
      config/deploy.yml
    severity: low
---

<intent-contract>

## Intent

**Problem:** The Direction cannot yet draft announcements of game events; a model must write them from the event's facts without ever seeing player data.

**Approach:** A client in the accounts domain, in the pattern of the existing Claude writer, asks a Haiku-class model for one French and one English draft from a facts hash, following a JSON schema and the exceptional communication's text length.

## Boundaries & Constraints

**Always:** Facts are plain data without player-shaped keys or values; the model is configurable; the system prompt carries the Brotherhood's tone rules; the client never raises into callers.

**Never:** Send player names, ids, tokens or any player data; call the network in tests; store or publish drafts (later tickets).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Valid draft | key set, plain facts, schema-valid answer within the limit | { french:, english: } cleaned | No error expected |
| No key | key unset | nil, API not called | None |
| Refusal or cut answer | stop reason other than end of turn | nil | Logged nothing |
| Invalid output | broken JSON, wrong shape, missing text | nil | Logged warning |
| Over limit | a text empty or over the limit | nil | None |
| Player-shaped facts | key or value naming a player, id, token, email, handle | nil, API not called | Logged warning |
| API failure | Anthropic error | nil | Logged warning |

</intent-contract>

## Code Map

- `app/domains/accounts/app/clients/accounts/claude_writer.rb` -- the pattern (schema output, nil on failure)
- `app/domains/accounts/app/models/accounts/exceptional_communication.rb` -- text length and cleaning
- `app/domains/accounts/test/support/claude_writer_stubs.rb` -- key and fake client stubs
- `config/initializers/anthropic.rb` -- key and model configuration

## Tasks & Acceptance

**Execution:**
- [x] `app/domains/accounts/app/values/accounts/announcement_facts.rb` -- validate and serialise the facts, refusing player-shaped data
- [x] `app/domains/accounts/app/clients/accounts/announcement_drafter.rb` -- ask the model, parse and bound the answer
- [x] `config/initializers/anthropic.rb`, `.env.example` -- the model setting, Haiku by default
- [x] `app/domains/accounts/test/announcement_drafter_test.rb` -- stubbed-API tests of the matrix

**Acceptance Criteria:**
- Given a key and plain facts, when a draft is asked, then French and English texts within the limit come back.
- Given no key, a refusal, an API failure, invalid or over-limit output, when a draft is asked, then nil comes back and nothing is raised.
- Given facts naming a player, when a draft is asked, then nothing is sent.

## Implementation Notes

Built directly by the parent run (no implementation subagent). The facts check lives in an accounts value so the later job can build facts through it.

## Plan Change Log

## Review Triage Log

### 2026-12-16 -- Review pass
- verdicts: 11 findings -- patched 5, deferred 1, rejected 5
- findings:
  - patch: NaN, deep arrays and invalid encoding could raise -- facts now reject them
  - patch: non-string answer values accepted -- answer must hold two strings
  - patch: silent nil on over-limit -- warning logged
  - patch: token heuristic rejected underscore codes -- alphanumeric only; test added
  - patch: model test depended on the environment -- sets the model; comments removed from new files; operations doc updated
  - defer: model env var not passed by deploy.yml
  - reject: key list over/under inclusive, key collision, stub shadowing, unrun checks -- strictness is intended; checks were run

## Auto Run Result

Client AnnouncementDrafter and AnnouncementFacts added with tests; all checks passed.

## Verification

**Commands:**
- `bin/rails test app/domains/accounts/test/announcement_drafter_test.rb` -- expected: pass
- `bundle exec rubocop`, `bin/rails zeitwerk:check`, `bundle exec packwerk check`, `script/check_*` -- expected: clean
