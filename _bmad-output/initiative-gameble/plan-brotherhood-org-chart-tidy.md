---
title: 'La Confrérie Org chart: fewer figures, and Your post as one tile'
type: 'feature'
ticket: ''
created: '2026-12-14'
status: 'built'
baseline_revision: '0990c811bd385c70f239e3e2877e5e2469a99159'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context:
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Main.dc.html'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/brotherhood-screen/Phone.dc.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The author found the Org chart tab too busy (2026-12-14): the extra counts drown the hierarchy, and "Mes indicateurs" is a separate link.

**Approach:**
- Remove the "N membres actifs · N en poste" line under the heading.
- Remove the "N en poste" label and the season total from each service column. Grades stay a discreet subheading, and members' figures are bright and bold.
- Make the "Votre poste" block one clickable tile, a single `<a>` to the viewer's indicators, with its "Votre poste" kicker ending in the Lucide chevron-right (`chevron_icon`) like every clickable tile (author's decision, 2026-12-14). It replaces the "Mes indicateurs" link.

</frozen-after-approval>

## Implementation Notes

This is the oneshot route: about 40 lines across `_org_chart.html.erb`, `_org_service.html.erb`, `_org_place.html.erb`, `org-chart.css`, en/fr (drop `grand_inventories.org_chart.counts`, `posted` and `place.metrics` if unused), and the org chart controller and system tests. `OrgChart` keeps `active_count`, `posted_count` and column totals only while something reads them; otherwise they go.

Built: `_org_chart.html.erb` loses the counts line; `_org_service.html.erb` loses the posted label and the season total; `_org_place.html.erb` becomes one `link_to me_path` tile with `chevron_icon` after its kicker, and the "Mes indicateurs" button goes; `org-chart.css` drops the dead rules, gives the tile the same hover outline as the Inventory tiles, and makes members' figures bright and bold. Keys `org_chart.counts`, `posted` and `place.metrics` removed from en/fr. `Game::OrgChart` keeps `active_count`, `posted_count` and the column totals: its domain tests read them and the hub may want them back; removing them would reshape the query for no user gain.

Review patch: `Game::OrgChart` loses `Column#total` and `Column#posted` after all, with the `ServiceFigures.totals` query that fed them, since nothing displays them any more; `active_count` stays, it costs nothing.

## Review Triage Log

Pass 1 (quick lens): 2 medium, 2 low, 0 false, 0 maybe-false.

- medium, patched — the Your post tile had no accessible name saying where it leads once "Mes indicateurs" went; it now carries `aria-label` "Votre poste, <post> : voir mes indicateurs" (new key `place.link`).
- medium, patched — `OrgChart.call` still ran the season-wide `ServiceFigures.totals` for column totals nothing reads; removed with `Column#total` / `#posted`.
- low, patched — `.org-chart__head` and `.org-service__head` kept flex rules that only spaced the removed counts; deleted.
- low, patched — `id="org-place-heading"` was referenced only by a test; removed, the test selects `.org-place__kicker`.
