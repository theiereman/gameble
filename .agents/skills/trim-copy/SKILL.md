---
name: trim-copy
description: Cuts the superfluous text from a Gameble screen, mockup or branch (subtitles, leads, captions, hints, restated figures) against the Copy section of docs/design-system.md, after one confirmation. Use when the user says "trim copy", "/trim-copy", "cut the useless text", "declutter this screen", "enlève les textes superflus", "trop de texte", or hands over a screen or mockup link asking for less text.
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

Show the author one numbered table in their language, grouped by verdict, cut first:

```
#  | Texte                                   | Où              | Verdict  | Pourquoi
1  | « Les dernières entrées du fil… »       | hub > Activité  | cut      | redit le titre
2  | « Touche une carte pour l'ajouter… »    | deck builder    | cut      | le geste est évident
3  | « Chaque thème complété débloque… »     | réglages        | tip      | règle rare
```

Then ask a single question: apply everything, or which numbers to keep or change. Never apply before this answer. A mockup the author made public needs their go before you republish it, whatever the answer.

## 5. Apply

**Mockup**: one `edit_version` with every removal; remove the empty wrapper a removed text leaves (a `<p>` alone, a caption row) so no gap stays. Give the link back.

**Code**, for each verdict the author accepted:

- Remove the markup that rendered the text, and any wrapper or class it alone used (delete the CSS rule if nothing else uses it).
- Remove or rewrite the key in **both** `config/locales/en.yml` and `config/locales/fr.yml`, by hand; never `i18n-tasks normalize`. Then `bundle exec i18n-tasks unused` must list none of the keys you touched.
- `tip`: put the text on the label's `data-tip` with its screen-reader copy, as the design system's tooltip row says.
- Update the tests that asserted the removed text (`grep -rn` the key and the English value in `test/`, `app/domains/*/test`, `app/frontend/test/`). Regenerate an HTML fixture the change affects with `HTML_FIXTURES=write bin/rails test <file>`; never hand-edit one.
- Run the controller and component tests of the screen, `npm run lint:css` if CSS changed, and `script/check_file_sizes`.

Report in two lines: how many texts went, which were kept at the author's word.
