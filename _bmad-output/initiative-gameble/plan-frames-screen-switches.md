---
title: 'Same-screen switches reload a frame, not the page: La Confrérie tabs, fortune register, feed, trades'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '2c71ca8c28d5e9ca694607f438a8fcf4bb7186de'
route: 'full'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 1
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/AGENTS.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Several controls that only change what the current screen shows still do a full Turbo Drive visit, which resets the scroll and repaints the page. The author's rule (2026-12-14) is that on the same screen a click reloads only the frame concerned, never the whole page.

**Approach:** Each of these controls targets a `turbo_frame_tag` that wraps the controls and what they change, with `turbo_action: "advance"` so the address follows. This is the pattern already used by `pioneer_rankings/show.html.erb:10-28` and `grand_inventories/_scopes.html.erb`. Links that leave the screen inside that frame keep `data-turbo-frame="_top"`.

## Boundaries & Constraints

**Always:** The address, back/forward and a direct load of the URL give the same screen as today. Focus and aria-current follow the control, as they do now. No markup is built in script, no `style` attribute is used, and every GET stays read-only.

**Never:** Don't touch the market, the library/collection filters, or `library/_pages` (other plans own them). Don't change the exchanges Market | Friends tabs or the pioneer "my place" link.

</frozen-after-approval>

## Code Map

- `app/views/grand_inventories/show.html.erb:8-36` -- `nav.tabs` (Inventaire | Organigramme) and `.tabs__panel`. Wrap both in one frame, e.g. `confrerie-tab`, `target: "_top"`; the tab links get `turbo_frame: "confrerie-tab", turbo_action: "advance"`. The week header stays outside. The inner `grand-inventory` frame stays nested. The `service_stars/sheet` render must still be in the frame when tab=chart (the org chart rows open it).
- `app/views/fortune_registers/show.html.erb:15-80` -- the period and sort `.segmented` switches (40-49) also change the overview panel (15-36). Wrap the whole register section in one frame; the switches target it with advance. Leave the numbered pagination (line 80) to the pages plan.
- `app/views/feeds/show.html.erb:14-23`, `feeds/_filters.html.erb:4`, `feeds/_types_sheet.html.erb:3`, `app/helpers/feed_helper.rb:40` (`feed_chip_link`) -- the all/friends tabs and the type chips. Wrap the controls and the feed list in one frame; give `feed_chip_link` the frame data. Check the feed's own controllers (`feed-newer`, live updates by stream) still find their targets after a frame swap.
- `app/views/trades/_list.html.erb:20-21` and `trades/_screen` -- a row opens `trade_path(token:)`, which renders the same list plus a board. Make the board a frame the rows target with advance, keeping the list in place. Board actions (forms, Turbo Streams) must keep working, and on a phone, where the board replaces the list, keep today's behaviour if the frame cannot do it cleanly (note it).
- System tests: one scroll-keeping check per screen in its existing system test file (`test/system/grand_inventory_test.rb`, the fortune register, feed and trades system tests), asserting `window.scrollY` is unchanged after the switch and the content changed. Use the `resize_to` window helper (teardown restores the size).

## Tasks & Acceptance

**Execution:**
- [x] The four screens above -- frame-target their switches.
- [x] Controller tests -- assert the `data-turbo-frame` / `data-turbo-action` attributes and that the frame id is in the response.
- [x] System tests -- the scroll-keeping checks.

**Acceptance Criteria:**
- Given a scrolled screen, when one of these switches is clicked, then only its frame changes, the scroll stays, and the address updates.
- Given the new address, when it is loaded directly or reached by back/forward, then it shows the same state.

## Verification

**Commands:**
- Do not run the test suites or system tests; write them. The coordinator runs everything once at the end.
- `npm run lint:js && npm run format:check && script/check_markup_apis && script/check_screen_boundaries && script/check_file_sizes` -- expected: clean

## Review Triage Log

- patch: focus fell to the body after a switch, so a `frame-focus` controller now puts it back on the current control (on the feed, the fortune register and the brotherhood tabs).
- patch: on desktop, the trades board loaded in its frame left the section in the list state and the title at "Trades". `trade-rows#boardShown` now switches to `trades--board` and sets the title.
- patch: `trade_rows_controller` had no happy-dom test; it now has one, on the fixture `trades_screen`.
- patch: `trade_rows_controller` carried a comment and its own copy of the breakpoint. The comment is removed and the breakpoint now lives in `lib/breakpoints.ts`.
- patch: the French frame id `confrerie-tab` is renamed to `brotherhood-tab`.
- note: if a desktop window shrinks to phone width after a trade opened in the frame, the top bar's phone back link and `exchanges/_tabs` `keep:` are missing. Below 900px a row still opens the trade in a full visit.
