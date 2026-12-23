# Design system

Every screen of Gameble follows these rules. Read this file before you build or restyle a screen. When a screen disagrees with it, the screen is wrong. Values live in `app/frontend/styles/tokens.css`. This file says how to use them.

The rules sit above the visual identity (console frame, pixel art, VT323 and JetBrains Mono, the colours in the tokens) and never change it. They only cover layout, hierarchy and the shared components.

## Principles

- **The essentials stand out, the rest is decor.** What the player has to read or act on (a count, a price, a balance, the main action) is the largest and brightest thing on the screen. Lore and flavour text is rare, short, small and muted. Prose follows the Copy section: none by default.
- **One shape per screen, whatever the state.** A new player and a regular see the same structure; only the values change. A counter shows `0`; it is never replaced by a welcome block.
- **"Go there" cue.** A link, a tile or a panel title that leads somewhere ends with the Lucide chevron-right (`chevron_icon`, `app/frontend/images/lucide/chevron-right.svg`), never a ▸ in the text or a pixel arrow. A pixel arrow is kept only where it is the control itself (previous/next, the phone back button), on what folds (its chevron turns), and on the hub menu entries.
- **On the same screen, a frame reloads, never the page.** A tab, a filter, a sort, a period or scope switch and "clear filters" change only what they concern: they target a `turbo_frame_tag` that wraps the controls and what they change, with `turbo_action: "advance"` so the address follows (`pioneer_rankings/show`, `grand_inventories/_scopes`). The scroll stays where it is. A full visit is only for going to another screen, for a page number (the next page starts at the top), or for a link that changes the screen's context rather than what it lists (the sell screen's "all cards").
- **Same job, same component.** Before you write a new class for a panel, a heading, a tile, tabs or a sort, use the shared component below.

## Page layout

- A screen's root takes one of three widths, always centred, never pinned to the left. Give the root `page page--wide`, `page page--regular` or `page page--reading` (`page.css`, widths `--page-width-*` in the tokens):

  | Width | Value | For |
  | --- | --- | --- |
  | wide | 1280px | grids and dashboards: Bridge, Market, Feed, Capsule, all cards, Trades (the rail of trades, the board and its thread) |
  | regular | 960px | Collection, Me, Settings, Friends, Achievements, sale and entrust flows |
  | reading | 720px | legal, how it works, season allocation, register, card detail |

- A screen's root never adds its own padding: `.main` already pads the page. Two paddings stacked make that screen narrower and lower than the others.
- Blocks on a screen are `--space-stack-page` apart (24px, 20px on a phone), laid out by `.page`'s `gap`, not with margins.
- Three breakpoints only: phone under 720px, tablet under 1180px, desktop. A component that adapts to its own width uses a container query, not a new media query.
- Spacing comes from the `--space-*` scale (2, 4, 8, 12, 16, 20, 24, 32px). Values such as 6, 10, 14 or 18px are off the scale. Colours come from `--color-*`; never write a hex or rgba value outside `tokens.css`.

## Screen name and top bar

- A screen shows no title at the top of its content. Its name is in the top bar, on every screen, on a phone too. Set `content_for :screen_title` on every screen. Keep a visually hidden `h1` for screen readers.
- The top bar shows the same elements on every screen:
  - desktop: rarity counter, capsule counter, PiCoin balance, bell, profile;
  - phone, one system on every screen: a back button when the screen has a parent, then the G, then the screen name, then the bell and profile. The back button is an arrow, never the G. The capsule count moves to a badge on the Capsule tab.
- The duel screen is the one screen with no tab bar and no back button (`content_for :no_tab_bar` and `:no_back`). Its name stays in the top bar, except on a phone while a duel is being played: the board hides the top bar and draws its own header (back, opponent, clock) so that it fits one screen.
- No screen hides, adds or replaces a counter. The Collection does not swap the counters for a unique-cards meter, and a sub-screen does not drop the rarity counter.

## Headings

- **A panel on its own carries its heading inside, at the top**, with any figure (`0 / 5`) or link aligned to the right. Examples: Goals, Invitations, the market's exchange preview.
- **A heading above panels only heads a group of several panels or tiles**, for example "In progress" and "My sets" in the Collection, or "All listings" in the Market. It uses the kicker style: `--font-kicker`, accent colour, uppercase.
- The two placements never mix for the same job.
- Both placements use one style: `--font-kicker`, accent colour, uppercase, `--tracking-kicker`. A panel's heading is never white, grey or another size.
- The hero and banner styles (`--font-hero`, `--font-banner`) are only for showcase screens: landing, roadmap, set album, public profile.

## Copy

A screen's text is its headings, its control labels, its figures, and the few sentences a player cannot do without. A new screen, panel or mockup starts with no prose at all: no subtitle, lead, intro, caption or hint. Add a sentence only when it passes the test below, or when the author asks for it. It is cheaper for the author to ask for a missing sentence than to cut ten.

- **The test:** without this text, what would the player fail to do, or get wrong? If the answer is "nothing", or "they would still guess", cut it.
- **Never write:**
  - a subtitle or lead that restates the heading or lists what the panel shows ("The latest entries of the activity feed, and the current season.");
  - a caption that names what a chart or table already shows;
  - a sentence that explains what a control plainly does ("Tap a card to add it or take it out.");
  - reassurance, praise or marketing ("Only you see it, in your menus.");
  - counts, totals or secondary figures no decision depends on (the org chart lost its member counts and totals for this reason);
  - several rule sentences where one does: a tutorial step is a title and one sentence;
  - labels on a mockup's variants (sizes, "phone", "desktop"): show the variants, don't name them.
- **A rule needed rarely** goes in a `[data-tip]` on the label it concerns, never in a paragraph under it.
- **The "i"** (`.help-button`) sits right after the heading or label it belongs to, in a `.with-help` row, centred vertically on the text. It is never inside the heading, which would rename the heading for screen readers.
- **Always keep:** control labels, figures, an empty state's one short line, errors, the consequence of an irreversible action in its confirmation, legal text, and any text the author typed in a mockup.
- **Cutting a text rebalances its screen.** Whatever was sized or aligned for the text is resized and realigned, controls left stacked go back on one line, and no hole is filled with new text.
- `/trim-copy` audits a screen, a mockup or a branch against these rules, cuts what fails them and rebalances the layout.

## Components

Some forms are plain CSS classes rather than components: use the class as written. The components marked *to build* do not exist yet. Build them before you restyle a screen that needs them, then use them everywhere.

| Component | Status | Rule |
| --- | --- | --- |
| `PanelComponent` | exists | The only way to draw a framed box. Use its heading slot and padding option (`padding: :compact` for 12px 16px) instead of a hand-made background and border. |
| `ButtonComponent` | exists | Every button. An action that opens the rest of a preview ("see all") is `variant: :link`: accent text, underlined, and a chevron on a link that goes somewhere (drawn by the stylesheet, never by hand). A link button is never muted grey; "Report" on its own is `variant: :danger_link`, the same link in red; beside other buttons it goes in the "…" menu (`reports/_menu`). `class:` positions the button in its layout (grid area, margin, alignment, width) and never changes its look: no colour, border, font or padding. A look that no option offers is a new option or variant, not a class. |
| `.page` | exists (`page.css`) | Screen root: `.page--wide`, `.page--regular` or `.page--reading`. A sidebar layout (360px column + content, stacked on a phone) stays on the screen's own grid for now. |
| `.staff-queue` | exists (`staff-queue.css`, `staff_queues/_panel`) | What awaits a staff decision, a `PanelComponent` that opens the back-office dashboard, its heading ("To review") inside at the top: one row per item, oldest first, with its kind, the name or message and its age; a squad name or reported set name row holds two small secondary buttons (keep the name, refuse the name), every other row a link that opens its back-office page; an empty queue says so in one line. The top bar has no staff slot (author, 2026-12-17): for staff, the player chip's one badge adds the queue's count to the invitations and rewards, and the player menu's Back-office line carries the count in the menu-item badge (orange, hidden at zero). 44px hit areas on a phone. No new token. |
| `SectionComponent` | to build | A group heading above several panels, with a right slot for a count or a see-all link. |
| `TileComponent` | to build | A clickable tile is one `<a>`: icon + title, a figure, optional art. Its title ends with the chevron-right (`chevron_icon`), the "Go there" cue. It never holds a button, a link or anything that looks like one. Tiles sit in an `auto-fit` grid (280px minimum), so "All my cards" and "All sets" share one row. |
| `.tabs` | exists (`tabs.css`) | A `nav.tabs` of `.tabs__tab` (current: `.tabs__tab--current`, with `aria-current="page"` on a link to another address or `aria-selected="true"` on a tab that switches panels in place; greyed: `.tabs__tab--disabled`), followed by a `.tabs__panel`. Tabs that are links to their own addresses (the squad page) wrap to two lines on a narrow screen and in large text, never scroll or clip. Tabs sit on the panel that holds the tab's content; the current tab merges into that panel. Inside the panel, cards and rows have no border of their own. |
| `SortComponent` | exists | `prefix:`, `label:`, `options:` (`label`, `href`, `current`). Sorting is one button in the filter row ("Sort: Ending soon ▾") that opens a menu and ticks the current option. Never a row of underlined links. |
| `FigureComponent` | to build | A number with its unit and label (`10 /60 unique cards`, Me stats, exchange figures). |
| `SegmentedComponent` | exists (`segmented.css`) | Two or three exclusive choices side by side (All / Friends, Français / English, This week / All time): a framed row, the chosen one filled with the accent. As a form field it is `SegmentedComponent` (native radios); as a filter or a switch between screens it is buttons or links with the same `.segmented` look (`aria-pressed` or `aria-current`). The phone's Market / Between friends switch (`exchanges/_tabs`) is this block, full width, above the screen. Never a second row of `.tabs` above a screen's own tabs. |
| Icon button | exists (`ButtonComponent`, `.button--icon`) | `icon:` with `tip:`: the button shows only its pixel icon, square and as tall as its neighbours; the tip is its tooltip and its accessible name. For an action repeated on every screen of a kind (goal, follow), beside other buttons. An album's actions are icons only, on one line with the count. On a phone only the goal and the main action (publish, share, follow) stay on that line: the others go, in words, into the "…" menu (`.friends__menu`), the destructive one last and red. |
| `[data-tip]` | exists (`tooltip.css`) | The one tooltip, the bubble on a revealed capsule card's buttons: put the text in `data-tip` on the host and the bubble shows above it on hover and keyboard focus (`data-tip-align="start"` at the left edge of a layout). Every hint, help or "i" info uses it; never a popover, a `title` attribute or a screen's own bubble. The bubble is not read aloud, so the host also carries the text for screen readers (`aria-label`, or `aria-describedby` to a visually hidden copy). |
| `.filter-row` | exists (`collection-filter-row.css`) | Every screen that filters a list (Collection, Market, the Archives' shop) draws the same shape at every width: the search field, then a row of pastilles, each opening a `BottomSheetComponent` that holds its group and a live result line, beside plain filter chips for on/off toggles. The form uses the `collection-filters` controller and reloads only the `collection-results` frame (`display: contents` in its page), so a sheet stays open while the list changes and a choice applies at once, with no Apply button. Never a fold of every filter or a screen's own filter layout. |
| Card grid | exists (`card.css`, `CardComponent size: :grid`) | A list of cards with facts below them draws the fluid card, sized by its slot (a size container capped at `--card-m-width`): two columns on a phone without overlapping, the same card on every screen. A fixed size is only for a card that stands alone. |
| `CrestComponent` | exists | A squad's crest: `squad:`, `size:` (16, 24, 32, 48, 96, 128 or 160 px wide, 9/8 as tall), `label:` only where the crest alone names the squad (the editor's preview). Decorative (`aria-hidden`) wherever the squad's name is visible beside it. It stacks the exported pieces (`crest-shape-*`, `crest-pattern-*`, `crest-icon-*` in `images/pixel/`, drawn by `script/pixel_art/crest.mjs`) and sets each colour by one `crest-swatch--<palette entry>` class from `crest.css`; the palette borrows existing colour tokens and a new entry is a new class there, never a style attribute or a hex. |
| War bar | exists (`wars/_bar`, `wars/_overall`, `war.css`) | The two-sided bar of a war, the player's squad first in `--color-lime`, the opponent in `--color-danger-text`, an inline SVG so no style attribute is needed. A front's bar has one segment per unit of both counters, past 40 units 20 segments in proportion, and is one `--color-panel-raised` block at 0 – 0. The average of the three fronts (12px, both percentages above it, no visible label) is the only war figure on the Pont; the fronts are read on the war screen. The bar is hidden from assistive technology; a visually hidden sentence reads the figures. On the Pont the whole panel is one link, with the chevron on its title and no button. |
| War duels history | exists (`duels/_history`, `.war__history`) | Under the war screen's rosters, the viewer's finished duels of this war, drawn as the duels screen's history (opponent, outcome stamp, one link per duel); absent until one has ended. The opposing rows carry no score line. |
| Member counters table | exists (`wars/_roster`, `war.css`) | A squad's members with their three war counters (DUELS, CAPSULES, MARCHÉ): a captioned `<table>` on a wide screen, the name cell as the row header, a list on a phone whose rows put the counters on a labelled second line ("Duels 2 · Capsules 70 · Marché 400"). Used by the war screen and the squad page; a viewer outside the squad gets the list without counters. Every row reads the same war figures as the Pont's panel. On the squad page a viewer in the squad gets each other member's cell as one link (`dialog_squad:`) opening the member dialog, their own row opening nothing; the member dialog follows the friend profile dialog's structure (author, 2026-12-17): the same `friends/_profile_dialog_shell` and `friend-profile__*` head and action rows, kicker "MEMBRE". |
| Squad row | exists (`squads/_join_row`, `squad.css`) | A squad offered to a player, in a `.squads__list`: the crest (32px, 48 on a profile), the name as a link to the squad page, one facts line (the friends in it, else members and wins), and at the right "Complète", "Privée" or a small secondary REJOINDRE that posts to the join route, aria-disabled and described by the private-profile line (`squads/_private_profile_line`) while the viewer's profile is private. The Pont's war panel for a player in no squad, the friends' squads panel and the public profile's squad panel use it; the directory draws the same row. The list narrows by a container query, never a media query. |
| Page in a sheet | exists (`bottom_sheet_page_link`, `BottomSheetComponent`) | A link to a GET page that also stands alone (the `sheet` layout outside a frame request: a service star) opens over the screen in a `BottomSheetComponent` holding an empty `turbo_frame` (`data-bottom-sheet-target="frame"`, `turbo:frame-load->bottom-sheet#arrive`); the link carries `bottom_sheet_page_link(sheet_id)`, and the loaded heading `data-bottom-sheet-arrival` takes the focus. In the native app the link opens the page itself. Never a second popover or modal for the same job. |
| `EmptyStateComponent` | exists | `line:`, and an `action` slot when there is one: one quiet line in place of a list that is empty. |
| `.dock` | exists (`dock.css`) | Add `dock` to the summary block. In a pick-then-confirm flow (entrust, sale), the summary and the confirm button float at the bottom of the screen over the grid, above the tab bar on a phone. The grid takes the full width. It is never a side column stuck to the top. It hovers `--dock-lift` above the bottom edge (never flush with it) and stays there while the grid scrolls; every screen with such a summary uses `.dock` or the same lift. The dock is wider than the content column (24px past each side, 8px on a phone) and casts a drop shadow, so it reads as floating over the content. Entrust and sale use the same dock. |
| `#confirm-dialog` | exists (`shell/_confirm_dialog.html.erb`, `lib/confirm_dialog.ts`) | The one yes-or-no confirmation, the modal of a deck's deletion: a button asks with `confirm:` (`data-turbo-confirm`), a script with `askConfirmation(message)`. Never `window.confirm`; only closing or reloading the tab keeps the browser's own prompt, which a page cannot replace. A confirmation that needs more than one sentence and Confirm / Cancel gets its own dialog built the same way. |

## Hotwire Native

Everything here is server-rendered HTML and CSS, so the native app needs nothing special. Keep the native rules in `native.css` working: a clickable tile is a single link, which avoids the stretched-link workaround, and the screen name stays in the top bar even when the native shell shows only the G.
