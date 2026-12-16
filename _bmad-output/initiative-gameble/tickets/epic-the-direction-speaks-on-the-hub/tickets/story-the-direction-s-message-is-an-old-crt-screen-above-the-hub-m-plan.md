---
title: "The Direction's message is an old CRT screen above the hub menu that types itself on arrival"
type: feature
ticket: '5'
created: '2026-12-16'
status: built
baseline_revision: '873a67679cbd70d324b747d352b62630c5963a38'
route: full
route_source: pinned
risk: medium
review: thorough
review_source: pinned
lenses_ran: [blind-hunter, edge-case-hunter, verification-gap, intent-alignment]
review_loop_iteration: 0
followup_review_recommended: true
context:
  - _bmad-output/initiative-gameble/ux-gameble/mockups/direction-silhouette.html
  - docs/design-system.md
warnings: []
deferred:
  - summary: >-
      A refresh at the boundary that brings nothing (client clock ahead, Turbo skipping the refresh) is not retried for six hours.
    evidence: |-
      The break-up lifts after 5 s and the next timer is a window away; no server time reference.
    location: app/frontend/controllers/direction_screen_controller.ts
    severity: medium
  - summary: >-
      Exceptional communication text is bounded only by TextLimits, so a very long one can exceed seven lines and move the menu.
    evidence: |-
      min-height holds the longest daily message (7 lines at 340px); staff text has a larger cap.
    location: app/frontend/styles/direction-communication.css
    severity: medium
  - summary: >-
      A morph that swaps the message is not announced to assistive tech (static aria-label, no live region).
    evidence: |-
      The heading was removed by decision; the text changes silently.
    severity: low
  - summary: >-
      Daily and exceptional messages have no server-side seen history, so "new to the player" is remembered in local storage; the text flicker loop on the screen is kept from the mockup.
    evidence: |-
      Needs a seen record for those kinds to move the decision to the server.
    severity: low
---

<intent-contract>

## Intent

**Problem:** The Direction's message sits in the hub's right column as a titled quiet panel with a kind label. The author decided it should be the first block of the left column, above the menu, as an old CRT screen that types itself only when new to the player.

**Approach:** One server-rendered screen (envelope, the word Direction, the local time of the window start, the text) moved above the menu, styled as a CRT in CSS; a `direction-screen` Stimulus controller reveals the text by a CSS mask driven by custom properties, schedules a morph refresh at the next UTC window boundary plus up to 30 s, and thickens the interference by a class after a long absence.

## Boundaries & Constraints

**Always:** the server renders the HTML and a GET never writes; script builds no markup; storage only through `lib/storage.ts`; no `style` attribute in server HTML; reduced motion shows the final state; the panel keeps a fixed minimum height so the menu never moves.

**Never:** a title or kind label; a looping animation of the text; the generated announcements and the personal-message content (epics 63 and 64).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| M-1 | New personal message | no view of it in the day | `fresh` true, text typed once | none |
| M-2 | Already read personal message | a view exists in the day | `fresh` false, whole text | none |
| M-3 | Daily or exceptional message | window not yet shown in this browser | `fresh` true, typed, then remembered | storage unavailable: typed each load |
| M-4 | Window changes while open | UTC 00/06/12/18 plus 0-30 s | text breaks up, hub morph refresh, next message types | refresh brings nothing: break-up lifts after 5 s |
| M-5 | Tab back after more than 10 minutes | visibility returns | interference thickens 500 ms, no retyping | none |
| M-6 | Reduced motion | motion reduced | final state, no typing, no break-up | none |
| M-7 | Exceptional communication | active in its window | same screen, gold frame | none |

</intent-contract>

## Code Map

- `app/views/pages/_direction_communication.html.erb`, `app/views/pages/home.html.erb` -- the screen, now first child of `.hub`.
- `app/frontend/controllers/direction_screen_controller.ts`, `app/frontend/lib/direction_screen.ts` -- typing, window refresh, absence jolt.
- `app/frontend/styles/direction-communication.css`, `hub.css`, `hub-responsive.css` -- CRT look and the `direction` grid area, phone `order: -1`.
- `app/domains/accounts/app/queries/accounts/direction_communication.rb` -- `window_start`, `Message#exceptional?`; `app/domains/game/app/queries/game/hub_personal_message.rb` -- `seen`.
- `script/pixel_art/export.mjs` -- `envelope` pixel icon (generated svg).

## Tasks & Acceptance

**Execution:**
- [x] Server: window start, `exceptional?`, `seen`, `fresh` in `PagesController#home`; view and locale keys (`from`, `label`).
- [x] Frontend: lib with boundary arithmetic, controller, CSS, hub layout.
- [x] Tests: lib and controller vitest on the regenerated fixture, controller tests, hub system tests (desktop, narrow, phone, reduced motion).

**Acceptance Criteria:**
- WHEN the hub renders in a window, the screen shall be the first block before the menu with no title and no kind label.
- WHEN a personal message has no view in its day, the screen shall render `fresh` true, and false once viewed.
- WHEN the text types, the menu's top shall not change on a desktop, a narrow desktop and a phone.
- WHILE motion is reduced, the screen shall show the final state.

## Implementation Notes

- Daily and exceptional messages have no seen history on the server, so `fresh` is always true for them and the controller remembers the last shown window in local storage (`lib/storage.ts`); personal ones take the server's history.
- The state classes and the typing custom properties live on the elements and are kept through Turbo morphs by cancelling `turbo:before-morph-attribute` for `class` and `style`.
- The time shown is the 6-hour window start for every kind, through `local_time_tag`.
- Implemented directly by the build session, not by a separate subagent.

## Plan Change Log

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 24 findings — high 0, medium 4, low 6, false 3, maybe-false 0 (others merged duplicates)
- findings:
  - `[medium]` `[patch]` seven lines are needed for the longest real daily message, not six (verification-gap, edge-case) — system test with the longest daily message added, min-height 7lh and tighter padding so the menu stays in the first screen
  - `[low]` `[patch]` jolt overrides the break-up animation; classes survive disconnect — jolt skipped while breaking, classes removed on disconnect
  - `[low]` `[patch]` reduced motion checked only by class — mask-image none asserted; mis-indented assertion fixed
  - `[medium]` `[defer]` no retry when the boundary refresh brings nothing; clock skew
  - `[medium]` `[defer]` exceptional text length can exceed the reserved height
  - `[low]` `[defer]` no live region on message change; local storage instead of a server seen history for daily messages
  - `[low]` `[reject]` resize during typing, text-shadow clipped by mask, hidden-tab typing, coarse remembered key, locale in screen value, `exceptional?` prefix, extra history query, specificity of reduced-motion rules — cosmetic or unlikely, fix costs more than the harm
  - `[false]` `[reject]` screen before welcome panel is wrong placement — the ticket puts it first in the left column; looping flicker contradicts intent — the mockup keeps it

## Verification

**Commands:**
- `bin/rails test test/controllers/hub_direction_communication_test.rb test/controllers/pages_controller_test.rb` -- expected: green
- `bin/rails test test/system/hub_test.rb` -- expected: green
- `npx vitest run app/frontend/lib/direction_screen.test.ts app/frontend/controllers/direction_screen_controller.test.ts` -- expected: green

## Auto Run Result

Status: built

- Summary: the Direction's message is a CRT screen, first block of the hub's left column, typing on arrival, refreshing at window changes.
- Files: see the commit; server (PagesController, DirectionCommunication, HubPersonalMessage, view, locales), frontend (controller, lib, CSS, envelope pixel icon), tests and regenerated fixtures.
- Review: patches applied 3 (1 medium, 2 low), deferred 4, rejected as listed above.
- Follow-up review recommended: true, because the 7-line reserve does not cover long exceptional texts and the no-op refresh case is untested in a browser.
- Verification: vitest 13 + 13, hub system tests 8, controller tests, rubocop, zeitwerk, packwerk, check_* scripts, i18n-tasks, format/lint passed.
