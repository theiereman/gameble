---
name: trim-copy
description: Cuts the superfluous text from a Gameble screen, mockup or branch (subtitles, leads, captions, hints, restated figures) against the Copy section of docs/design-system.md, after one confirmation, then rebalances the layout the cut leaves (holes, floating titles, stacked controls). Use when the user says "trim copy", "/trim-copy", "cut the useless text", "declutter this screen", "enlève les textes superflus", "trop de texte", or hands over a screen or mockup link asking for less text.
---

# Trim copy

Remove the text that does not help a player, with one round trip to the author: you propose, they confirm or keep a few, you apply.

## 1. Find the target

From the request, in this order:

- **A claude.ai artifact link or a local HTML file**: a mockup.
- **A screen** (a route, a controller, a view path, a screen's name such as "the squad page"): its views, partials and components, and every locale key they render.
- **Nothing named**: the text the current branch adds over `origin/develop`, from `git diff origin/develop...HEAD -- config/locales/en.yml` and the views it touched, plus uncommitted changes.

## 2. Gather every visible string

- **Code**: walk the screen's ERB, its partials and the `ViewComponent`s it renders, and resolve each `t(...)` (relative keys included) to its value in `config/locales/en.yml`. Note the key, the English value and where it renders. Include `data-tip`, `aria-label` only when it duplicates visible text, empty states, confirmations and flashes the screen raises.
- **Before shots**: capture every screen you audit as it stands now, at desktop (1400px) and phone (390px) width; step 6 compares against them. In code, a throwaway system test that signs in (`sign_in_browser` from `test/support/steam_sign_in.rb`), visits each screen and calls `page.save_screenshot` into the scratchpad, deleted once run; never commit it. On a mockup, read each artboard's screenshot.
- **Mockup**: read the document (`read_artifact` or the file) and list each text node a player would see. Read its comments too (`read_comments`): text the author retyped or asked for is theirs, and stays.

## 3. Judge each string

Read the Copy section of `docs/design-system.md`; it is the rule. For each string ask: **without it, what would the player fail to do, or get wrong?** Then give one verdict:

| Verdict | When |
| --- | --- |
| **cut** | Restates the heading, lists what the panel shows, names what a chart shows, explains an obvious control, reassures or sells, a figure no decision depends on, a label on a mockup variant. |
| **shorten** | Needed, but in more words or sentences than it takes. Give the shorter text in both languages. |
| **tip** | A rule a player needs rarely: move it into a `[data-tip]` on the label it concerns. |
| **keep** | Heading, control label, figure, an empty state's one line, error, irreversible consequence in a confirmation, legal text, text the author typed. |

Bias toward **cut**: the author prefers asking for a sentence back to deleting ten. Patterns the author already cut in this repo:

- the brotherhood org chart's member counts and totals, and a seat line under a title;
- a tutorial step of three rule sentences, now a title and one caption;
- size labels under three avatar variants in a mockup ("just show the three variants");
- subtitles of the shape "The latest entries of X, and Y." under a heading that already says X.

## 4. Propose once

Show the author one numbered table in their language, grouped by verdict, cut first. Add a **Mise en page** column wherever a cut changes the layout, saying what you will do about it, so the author judges text and balance together:

```
#  | Texte                                   | Où              | Verdict | Pourquoi              | Mise en page
1  | « Les dernières entrées du fil… »       | hub > Activité  | cut     | redit le titre        | —
2  | sous-titres des 17 tuiles               | tableau de bord | cut     | redisent le titre     | titre centré à côté de l'icône
3  | « Chaque thème complété débloque… »     | réglages        | tip     | règle rare            | « i » à côté du titre
```

Then ask a single question: apply everything, or which numbers to keep or change. Never apply before this answer. A mockup the author made public needs their go before you republish it, whatever the answer.

## 5. Apply

**Mockup**: one `edit_version` with every removal and the rebalancing of step 6 in the same version. Give the link back.

**Code**, for each verdict the author accepted:

- Remove the markup that rendered the text, and any wrapper or class it alone used (delete the CSS rule if nothing else uses it).
- Remove or rewrite the key in **both** `config/locales/en.yml` and `config/locales/fr.yml`, by hand; never `i18n-tasks normalize`. A key built at runtime (`t("x.#{kind}")`) is listed under `ignore_unused` in `config/i18n-tasks.yml`: drop its entry when the keys go, add one for a new dynamic key. Then `bundle exec i18n-tasks unused` and `missing` must both come back clean.
- `tip`: the "i" help button (`.help-button` with `data-tip` and a visually hidden copy, as the design system's tooltip row says), set beside its label or heading in a `.with-help` wrapper, never inside the heading itself, which would rename it for screen readers. The back office has the partial `back_office/_help`; elsewhere reuse the screen's existing help button before writing one.
- Update the tests that asserted the removed text (`grep -rn` the key and the English value in `test/`, `app/domains/*/test`, `app/frontend/test/`). Regenerate an HTML fixture the change affects with `HTML_FIXTURES=write bin/rails test <file>`; never hand-edit one.

## 6. Rebalance the layout

A text takes up room, and the blocks around it were sized and aligned for it. Cut it and leave the rest as is, and the screen shows holes and lopsided blocks. Rebalancing is part of the cut, not a follow-up. Take the after shots at the same widths as the before shots and compare them side by side, block by block:

- **What was aligned with the text now floats.** A title at the top of a box sized for a title and a subtitle, an icon twice the height of the one line beside it: centre it on the remaining content, or shrink the box.
- **Sizes kept for the removed line.** `min-height`, fixed heights, `grid-template-rows` and `grid-row: 1 / N` spans counted with that line: shrink or recount them.
- **Empty or near-empty containers.** A panel, a `<div>` or a row left with nothing, or with one word: remove it, or merge what is left into its neighbour (a heading alone in a wrapper loses the wrapper).
- **Doubled or missing spacing.** Two gaps that now meet, a margin that only separated the text, a heading that now sits right on a table with no space between them.
- **Siblings that no longer match.** One tile or card lost its line and its neighbours kept theirs: siblings keep one structure, so cut it in all or in none.
- **Hierarchy.** A screen that now opens straight on a table, or a heading followed directly by another heading: check against the Headings rules of `docs/design-system.md`.
- **A short line left alone in a wide panel.** It may belong beside the heading (as a figure or a tip) rather than in a panel of its own.
- **Controls stacked for no reason.** Once a hint under a field is gone, a row's field and buttons, or a screen's closing links, often fit on one line: put them in one flex row (`.action-row`). In a table a wrapping row stacks, because the column shrinks to its narrowest content; keep it unwrapped there.
- **Rows that no longer line up.** When an action is missing on some rows (your own row cannot be banned), put that action last so the others sit in the same place on every row. A refusal that only states the obvious ("you cannot ban yourself") is cut like any other text; the missing button already says it.
- **A table that overflows once its rows are on one line.** Win the width back from what carries nothing before you accept wrapping: a time where the date is enough (`local_time_tag(..., :date_year)`), a label longer than its confirmation needs ("+ VIP"), a placeholder the hidden label already says, a field wider than its usual input.
- **The same pattern on sibling screens.** A fix on one screen of a family (the moderation screens share their tables and their closing links) goes on all of them, or the screens stop matching.

Fix it in CSS with the existing tokens. A fix that only suits one breakpoint goes inside that breakpoint's media query, so the phone layout keeps its own rules. Never fill a hole with new text. Take the shots again until no block looks unbalanced at either width.

## 7. Verify and report

Run the controller and component tests of the screens, the vitest tests mounted on any fixture you regenerated, the system tests of the screens if there are any, `npm run lint:css` and `npx prettier --check` on changed CSS, and `script/check_file_sizes`.

Report in a few lines: how many texts went, what the layout needed, and which texts were kept at the author's word.
