---
tracker_id: ""
key: ""
type: epic
title: "Menu themes"
parent: initiative-gameble
covers: [CAP-22]
after: []
assignee: ""
risk: medium
estimate: ""
estimate_basis: ""
status: done
---

# Menu themes

## Description

A player who completes a theme set at 100% (RPG, Adult, Souls-like and the others) unlocks that set's menu theme: their menus take the colours of the set's card back. A theme changes the accent colour, the panel lines and the primary button; only the player sees it. The set's back is still earned at its back tier, about half the set; the menu theme rewards finishing it.

## Outcome

For a collector who finishes a theme set: their menus wear that set's colours.

## Requirements

The line of CAP-22 (spec) on menu themes, as replaced by the author's decisions of 2026-12-07 (Notes). The rule "3, 10 and 25 sets" no longer holds. Each set back has two colours, a primary and a secondary, set in its pixel art design (epic-card-backs, R6).

- R1 (CAP-22): each of the 43 theme sets has one menu theme, named after the set. Hall of fame sets have none. The original colours are the default theme; every account has it.
- R2 (CAP-22): a menu theme unlocks when the player completes its theme set at 100%. It is read from the player's completed sets, not stored as an unlock (AD-25).
- R3 (CAP-22): a theme shows two hues and no third. The original colours are two families: the accent's (the grounds, the panels, the lines, the texts and the accent) and the button's (the primary button and the signal colours: success, gold, alert, danger). A theme gives every colour of the first exactly its accent hue and every colour of the second exactly its button hue; two colours of a theme are of one hue or of clearly different hues, never of close ones. Every light signal colour is one and the same colour, the success colour; the button's fill is its darker shade. Each colour keeps its own lightness, a colour near yellow excepted (R5). Rarity colours and their iridescence never change, nor the goals' ten colours.
- R4 (CAP-22): a theme's colour scheme is composed by hand for its genre, free of its set's back: an accent hue, a tint for the greys of the accent's family (grounds, panels, texts), from nearly grey to clearly coloured, and a button hue at least 90 degrees from the accent. The lines stay a dim shade of the accent whatever the tint. The 43 schemes are one table in the export script's folder, their accents spread around the whole colour wheel.
- R5 (CAP-22): a light colour whose hue is near yellow is lightened, so that a yellow accent or button is a yellow and not a mustard. A vivid colour is as vivid as its new hue allows, by at most a third more than in the original colours. The button keeps its dark text and lightens on hover.
- R6 (CAP-22): no two themes look the same: their accents or their buttons stand at least 25 degrees apart, and two themes whose accents and buttons are both within 40 degrees differ in tint by 0.6 at least. A test holds both over the whole table.
- R7 (CAP-22): every theme meets the contrast floor of `DESIGN.md`, Colors: the accent as text on each ground of the interface, the text on an accent fill and the text on the primary button reach 4.5:1. An automated check runs over the whole catalogue of themes.
- R8 (CAP-22): the player picks one active theme from the Moi screen, in a sheet built like the card back's. Each theme shows two swatches, its accent and its primary button, framed by its lines, then its name, the tile's only title, and "ACTIF", "Choisir" or, for a locked theme, the set's progress. A locked theme stays focusable and states its condition.
- R9 (CAP-22): the active theme applies to every screen the signed-in player sees. Nobody else sees it: not on their profile, not on another player's screen.

## Done when

1. Completing a theme set at 100% unlocks its menu theme; the 43 theme sets each have one, and every account has the default theme.
2. The player picks one active theme on the Moi screen; a locked theme states its condition.
3. The accent, the panel lines and the primary button take the theme's colours on every screen the player sees, and on nobody else's.
4. Every theme passes the automated contrast check.
5. All of it is live in production.

## Boundaries

The catalogue of menu themes in `Game`, the read of which themes a player has unlocked, the active theme, its picker and its application to the interface. Not profile titles (epic-profile-titles), not card backs or their art (epic-card-backs), not themes for hall of fame, franchise, studio or custom sets, not a theme shown to another player, not a change to rarity, tier or state colours, not animated themes.

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-22
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-25
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Colors and Card backs; EXPERIENCE.md, Profil et paramètres, row Menu theme picker
- mockup — https://claude.ai/artifact/BMbgkRa2NkyZyc6vHxbpRF, boards "Couleurs des dos de thème" and "Sélecteur, sur Moi"
- sibling — _bmad-output/initiative-gameble/tickets/epic-card-backs/epic-card-backs.md, the back catalogue and the back picker

## Notes

- Decision (2026-10-28, author): split out of epic-profile-titles because it needs refining; no stories until then.
- Decision (2026-10-28, author): a UX session settles the layout before the stories.
- Decision (2026-12-07, author): a menu theme per theme set, in the colours of the set's back, unlocked by completing the set at 100%. It replaces "completing 3, 10 and 25 sets unlocks a menu theme each".
- Decision (2026-12-07, author): R3 to R6 as written: the accent rule and its 18 exceptions, the panel lines following the accent, the primary button in the back's other colour with its two exceptions, identical-looking themes accepted, no theme for hall of fame sets.
- Source conflict: the spec line of CAP-22 and the rule of AD-25 still state the 3, 10 and 25 counts.
- Decision (2026-12-07, author): R1 and R2 win.
- Decision (2026-12-07, author): the spec line of CAP-22, AD-25, and the Menu theme picker entries of `DESIGN.md` and `EXPERIENCE.md` were amended to R1 to R9 the same day.
- Assumption: a set completed in any season unlocks its theme, and the theme stays unlocked afterwards.
- Assumption: themes are static; none is animated.
- Assumption: the picker is the sheet drawn on the mockup board "Sélecteur, sur Moi", opened from the Moi screen beside the card back.
- Assumption: the back office keeps the original colours.
- Open question: the hover and pressed shades of each theme's accent and primary button are not drawn. The export script derives them by one rule and refuses a shade under R7; the author judges them in entry 4.
- Open question: on the horror theme the red button may read as a destructive action, and its accent is the colour of danger button text. Judged on the real screens when the theme is applied.
- Open question: the mockup draws 9 of the 43 themes on a schematic screen; the others, and the duel and market screens, are first seen at build time.
- Decision (2026-12-07, author): the themes' colours are a generated stylesheet, derived from the two colours of each set back by an export script with a check mode, as the pixel art is. The script's exceptions table is the one constant AD-25 asks for; no second catalogue of colours exists in Ruby.
- Decision (2026-12-07): breakdown in six entries. Entry 1 is the tracer bullet: the choice, the column and the root attribute, proven end to end with the stylesheet by entry 3's system test. Entries 1 and 6 run side by side; entry 2 waits on 6, entry 3 on 1 and 2, the author's review (4) on 3, the sweep (5) on all.
- Decision (2026-12-07): the contract entries 1, 2 and 3 share: an element carrying `data-menu-theme="<theme key>"` takes that theme's colours; the root element carries it for the active theme and carries nothing for the default; `data-menu-theme="default"` restores the original colours on the picker's tile; the picker dispatches `gameble:menu-theme-chosen` and the chrome listener of entry 1 sets the root attribute.
- Assumption: the control border colour follows the accent with the panel lines.
- Assumption: the standard capsule's blue, the particle colours and the chart series are not the accent and keep their colours; the author settles it in entry 4.
- Assumption: the active menu theme is in the player's data export and in the notices that name the active card back.
- Open question: in the native apps the picker's sheet is its own document; entry 1 keeps the root attribute in step with each rendered page, which is not tried in the apps yet.
- Decision (2026-12-07, author): the breakdown is approved as written, and the epic keeps release 1.2.0 in the initiative's breakdown; the label does not matter.
- Decision (2026-12-07): entries 1, 6, 2 and 3 are built and integrated; one review pass ran over the four together, its verdicts in each plan's Review Triage Log.
- Open question: for the author's review (entry 4), beyond what the entry lists: the three themes whose accent is the bronze tier colour (third_person_shooter, survival, post_apocalyptic); the deck stat bars' middle band and the hub's standard capsule count badge, which follow the theme; the rays behind the standard capsule, which do not; the pale buttons' faint hover and the zombies theme's washed green hover; the "ACTIF" chip in the back picker's green rather than the theme's accent; the default theme's name, "Bleu d'origine"; the count of unlocked themes including the default one; the legal page's date moved to 7 December 2026 with its new sentence; one more read on every signed-in page.
- Decision (2026-12-07, author): the active menu theme is a column of the player's own row, a display setting like reduced motion, not a column of `game_player_states`: no page pays a query to read it. `Game::ChooseMenuTheme` checks the theme is held and writes it through `Accounts::UpdateSettings`; the check at each render is dropped, a complete set being lost only with the account. AD-25 is amended the same day. It closes two deferred findings of the review pass: the read on every Turbo frame answer and the second read on Moi.
- Decision (2026-12-07, author): after seeing the themes on the real screens, the pale buttons are refused. The colours are no longer the back's two colours as they are: a scheme is generated from the back's hue by a colour harmony (a triad for instance), from one colour of the back where needed. R4, R5 and R6 are rewritten; the 18 exceptions, the two lighter shades and the four green buttons are gone.
- Decision (2026-12-07, author): the picker's tile shows a sample of the theme's colours in place of the set's back.
- Assumption: the harmony is a triad unless the back's other colour stands within 30 degrees of a triad, a split complement or the complement; a hue within 20 degrees of the alert, danger text or success colours is never an accent; hues are turned in OKLCH so every theme has the weight of the original colours.
- Open question: a button in a dark yellow reads as mustard (rpg, mystery, puzzle, anime, visual_novel, adult), and a yellow accent as khaki (comedy, medieval); the author judges them on the real screens.
- Decision (2026-12-07, author): too many themes were identical; R6 no longer accepts look-alikes. Two themes look alike when both their accents and their buttons stand within 25 degrees of hue.
- Decision (2026-12-07, author): the tile's sample carries no words, so that it is not read as the theme's title.
- Decision (2026-12-07, author): a theme also tints the grounds and the panels, not only their borders; "not tinted grounds or panels" leaves the Boundaries. The capsule's ink keeps its colour.
- Decision (2026-12-07, author): the mustard button of the RPG theme stands out; no button takes a hue between 75 and 119 degrees.
- Decision (2026-12-07, author): every colour follows the theme, the card rarities excepted; the success green ("READY", a positive luck score) stood out beside a themed button. R3 is rewritten; the rule that kept an accent away from the alert, danger and success hues is gone, those colours turning with the theme.
- Assumption: the goals' ten colours stay as they are with the rarities: they tell goals apart, and a theme whose accent and button are close would press them together.
- Open question: with every colour turned, a danger is no longer red nor the picoin gold in each theme; colours written outside the tokens (the capsule's drawing, particles) and the pixel art pictures do not turn. The author judges on the real screens.
- Decision (2026-12-07, author): most themes were sad and brown; a theme may leave its back's colours to avoid it. R4 to R6 are rewritten: no brown accent or ground, no mustard button or alert, colours as vivid as their hue allows, schemes drifting from the back where needed; the analogous harmony is gone.
- Decision (2026-12-07, author): too many themes still looked alike and none had a yellow; "take more liberties". The schemes are no longer derived from the backs: each is composed by hand for its genre, with a ground of its own. R3 to R6 are rewritten; the harmonies, the drift from the back and the ban on yellows are gone.
- Open question: with the success green following the button, a positive score is red in the eight themes whose button is red; the author judges on the real screens.
- Decision (2026-12-07, author): three unrelated hues per theme (ground, accent, button) read as random, and the borders did not hold together as they do in the original colours, where "everything seems thought out"; a theme keeps one hue. R3, R4 and R6 are rewritten on the original colours' own structure: one family around the accent, one behind the button. The ground hue of a scheme is gone.
- Assumption: sixteen themes have nearly grey grounds (tint 0.4), among them every theme whose accent is an orange, a yellow or a lime, whose grounds would turn brown if tinted.
- Decision (2026-12-07, author): the signal colours stood out of the theme (a cyan bell count and a violet capsule count in a yellow theme). They are gathered around the button, at half their spread; a theme shows two hues.
- Decision (2026-12-07, author): hues that are close without being the same are a matching error; simplify and follow contrast, repetition, alignment and proximity. Four slightly different blues side by side in the top bar were "disgusting". R3 and R4 are rewritten: two exact hues per theme, at least 90 degrees apart, and one colour for every light signal.
- Open question: with one signal colour, a success, an alert and a danger are told apart by their words and icons only, in every theme but the default one; the author judges on the real screens.
- Decision (2026-12-07, author): the themes are accepted on staging as the two-hue model draws them; entry 4 is done. The open questions left to that review are closed by it: the hover and pressed shades, the horror theme's red button, the mustard and khaki themes (gone with the schemes composed by hand), a danger no longer red and the picoin gold turned, a positive score in a red button's hue, and success, alert and danger told apart by their words and icons only in every theme but the default one. The deck stat bars' middle band and the hub's capsule count badge follow the theme like every other colour.
- Decision (2026-12-07): the refactor sweep (entry 5) listed twelve deferred findings in its plan: five closed by a cleanup (one set progress read for both shelves of Moi, two missing picker tests, an unused export, the glossary entry), five that no longer hold or are settled by the author's acceptance, and two that are not cleanup and went to `deferred-work.md` (the sheet staying closed after a choice without script, the picker untried in the native apps).
- Open question: in the native apps the picker's sheet is its own document; choosing a theme there is still untried (see `deferred-work.md`).
- Decision (2026-12-07, author): entry 5 is done; every entry of the epic is done and the epic is closed.
