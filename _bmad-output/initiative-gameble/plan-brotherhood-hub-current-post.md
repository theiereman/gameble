---
title: 'Hub La Confrérie: the Current post entry gets the seat race gauge'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '88d673d3284d0a71a4c00f57e53665f9901b2017'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Hub.dc.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** On the hub, the panel's second entry, "Organigramme", is just an avatar and two lines, and the author finds it empty next to the Inventory entry above it with its gauge (artifact comment, 2026-12-14).

**Approach:**
- Rename the entry "Poste actuel" (en "Current post").
- When the viewer runs in the seat race, the entry follows the Inventory entry's layout:
  - a head with the viewer's season figure over the leader's;
  - a segmented gauge in gold, the colour of the Committee seat, lit by figure over leader;
  - the existing avatar, post and gap line, with the viewer's rank in gold on the right.
- Outside the race, the entry stays as it is today.

</frozen-after-approval>

## Implementation Notes

This is the oneshot route: about 40 lines.
- `pages/_brotherhood_panel.html.erb`: reads the leader and the viewer from `post.race.entries` (the first entry and the one marked `me`), and reuses `GaugeComponent` and `org_race_rank`.
- `brotherhood-panel.css`: lights the gauge in `--color-gold` and sets the rank in gold.
- Locale keys `pages.home.brotherhood.current_post` (replacing `org_chart`) and a spoken line for the figures.
- `hub_brotherhood_panel_test.rb`.

## Review Triage Log

Pass 1 (quick lens): 0 medium, 4 low, 0 false, 0 maybe-false.

- low, rejected — the mockup's gap line reads "du siège de Direction" while the code keeps `org_race_line` ("du 1er"); the intent keeps the existing gap line, the mockup wording was illustrative.
- low, rejected — the head's "2 / 5" has no unit; the service units are long ("PiCoins de chiffre d'affaires") and the gap line right under it names the unit, as the Inventory count names none.
- low, patched — tests now check the gauge, count and rank for the leader, and their absence below grade 3.
- low, patched — en `race_spoken` reads "the leader" instead of a calque of "le 1er".
