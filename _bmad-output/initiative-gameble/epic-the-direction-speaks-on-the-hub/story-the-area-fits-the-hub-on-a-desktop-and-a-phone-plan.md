---
title: 'The area fits the hub on a desktop and a phone'
type: 'feature'
ticket: 4
created: '2026-12-16'
status: done
baseline_revision: '4440c11ad'
route: 'full'
route_source: 'pinned'
review: 'quick'
review_source: 'pinned'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
warnings: []
deferred: []
---

## Intent

**Problem:** The Direction's area was built without being measured: nothing proves it stays readable, keeps the menu in the first screen or leaves the ticker alone. The hub fixture test also fails at some hours because the fixture embeds the window's message.

**Approach:** Measure the area in system tests at a desktop, a narrow desktop and a phone width, and adjust the panel only if a measure fails. Freeze the time in the fixture test.

## Code Map

- `app/views/pages/_direction_communication.html.erb`, `app/frontend/styles/direction-communication.css` -- the quiet panel with the kicker heading; unchanged when the measures pass.
- `app/frontend/styles/hub.css`, `hub-responsive.css` -- the area sits in the aside column from 1180px, under the menu from 720px, after the heading on a phone.
- `test/system/hub_test.rb` -- measures.
- `test/controllers/pages_controller_test.rb`, `test/frontend_fixtures/hub.html` -- the captured menu.

## Tasks & Acceptance

- [x] `test/system/hub_test.rb` -- measure the area and the menu at 1400, 900 and 390 widths.
- [x] `test/controllers/pages_controller_test.rb` -- freeze the time of the captured menu; regenerate the fixture.

**AC1:** Given a desktop, when the hub renders, then the area is readable and the whole menu ends inside the first screen.
**AC2:** Given a narrow desktop, when the hub renders, then the area sits under the menu and the menu ends inside the first screen.
**AC3:** Given a phone, when the hub renders, then the area follows the heading inside the first screen, nothing overflows sideways and the ticker markup is present.
**AC4:** Given any time of day, when the captured menu test runs, then it passes.

## Implementation Notes

- The measures passed with the 62.1 panel as built; no style change was needed.
- The fixture test now runs at a frozen 09:00 UTC.

## Auto Run Result

Built and verified; quick review found no defects.
