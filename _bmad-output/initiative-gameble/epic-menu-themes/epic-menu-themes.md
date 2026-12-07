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
- R3 (CAP-22): a theme sets the accent colour, the panel lines, which follow the accent, and the primary button. Rarity colours, tier colours, the picoin gold and the green that marks a success or an owned card never change.
- R4 (CAP-22): the accent is the back's primary colour. Where that colour is under 4.5:1 as text or is already a colour of the interface, the accent is the back's secondary colour. This holds for 18 themes:
  - under 4.5:1: metroidvania, pirates, strategy (dark blue); horror, racing, fighting, hack_and_slash (red);
  - the original accent blue: deckbuilder, simulation, open_world, vr;
  - the primary button's greens: farming, walking_simulator, zombies;
  - the grey of secondary text: city_builder, war;
  - a silver close to running text: medieval, idle.
- R5 (CAP-22): the primary button takes the back colour the accent does not use, and keeps the dark text it has today. Two exceptions:
  - the seven dark blue and red themes of R4 use a lighter shade of their primary colour, #4096cb and #df6964, on which the dark text reaches 5.6:1;
  - city_builder, war, medieval and idle keep the original green button: a grey or silver button reads as disabled.
- R6 (CAP-22): themes whose backs share colours look the same (the 43 backs have 16 primary colours). This is accepted; the picker tells them apart by the back and the name.
- R7 (CAP-22): every theme meets the contrast floor of `DESIGN.md`, Colors: the accent as text on each ground of the interface, the text on an accent fill and the text on the primary button reach 4.5:1. An automated check runs over the whole catalogue of themes.
- R8 (CAP-22): the player picks one active theme from the Moi screen, in a sheet built like the card back's. Each theme shows its set's back, its name, and "ACTIF", "Choisir" or, for a locked theme, the set's progress. A locked theme stays focusable and states its condition.
- R9 (CAP-22): the active theme applies to every screen the signed-in player sees. Nobody else sees it: not on their profile, not on another player's screen.

## Done when

1. Completing a theme set at 100% unlocks its menu theme; the 43 theme sets each have one, and every account has the default theme.
2. The player picks one active theme on the Moi screen; a locked theme states its condition.
3. The accent, the panel lines and the primary button take the theme's colours on every screen the player sees, and on nobody else's.
4. Every theme passes the automated contrast check.
5. All of it is live in production.

## Boundaries

The catalogue of menu themes in `Game`, the read of which themes a player has unlocked, the active theme, its picker and its application to the interface. Not profile titles (epic-profile-titles), not card backs or their art (epic-card-backs), not themes for hall of fame, franchise, studio or custom sets, not a theme shown to another player, not a change to rarity, tier or state colours, not tinted grounds or panels, not animated themes.

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-22
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-25
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Colors and Card backs; EXPERIENCE.md, Profil et paramètres, row Menu theme picker
- mockup — https://claude.ai/artifact/BMbgkRa2NkyZyc6vHxbpRF, boards "Couleurs des dos de thème" and "Sélecteur, sur Moi"
- sibling — _bmad-output/initiative-gameble/epic-card-backs/epic-card-backs.md, the back catalogue and the back picker

## Notes

- Decision (2026-10-28, author): split out of epic-profile-titles because it needs refining; no stories until then.
- Decision (2026-10-28, author): a UX session settles the layout before the stories.
- Decision (2026-12-07, author): a menu theme per theme set, in the colours of the set's back, unlocked by completing the set at 100%. It replaces "completing 3, 10 and 25 sets unlocks a menu theme each".
- Decision (2026-12-07, author): R3 to R6 as written: the accent rule and its 18 exceptions, the panel lines following the accent, the primary button in the back's other colour with its two exceptions, identical-looking themes accepted, no theme for hall of fame sets.
- Source conflict: the spec line of CAP-22 and the rule of AD-25 still state the 3, 10 and 25 counts.
- Decision (2026-12-07, author): R1 and R2 win.
- Unknown: the spec line and AD-25 are not amended yet; both are, to R1 and R2, before inception. `DESIGN.md` and `EXPERIENCE.md` (Menu theme picker) are updated from the mockup at the same time.
- Assumption: a set completed in any season unlocks its theme, and the theme stays unlocked afterwards.
- Assumption: themes are static; none is animated.
- Assumption: the picker is the sheet drawn on the mockup board "Sélecteur, sur Moi", opened from the Moi screen beside the card back.
- Assumption: the back office keeps the original colours.
- Open question: the hover and pressed shades of each theme's accent and primary button are not drawn; they must pass R7 too.
- Open question: on the horror theme the red button may read as a destructive action, and its accent is the colour of danger button text. Judged on the real screens when the theme is applied.
- Open question: the mockup draws 9 of the 43 themes on a schematic screen; the others, and the duel and market screens, are first seen at build time.
