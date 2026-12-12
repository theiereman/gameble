# Social 1.5 accessibility review — 2026-12-02

Scope: the release 1.5 social additions of the working copy on 2026-12-02. In `EXPERIENCE.md`: the IA rows (54–57), Copy deck 201–208, Chrome's Staff queue (310), Échanges' Trade thread (503), the Amis squad section (521), Escouade et guerre (523–537), the State Patterns rows (807–817), the Floor's **Squads and wars** bullet (918–924), the Focus rows (1029–1036) and Responsive (1055–1056, 1072). In `DESIGN.md`: Colors' Duel life (669), Trade thread (1162), Staff queue (1003) and Escouade et guerre (1379–1392). The mock is `mockups/key-social-variants.html` (G1, W1 modified, S2, Annuaire, B1, T2). `docs/design-system.md` and the built `SegmentedComponent` / `BottomSheetComponent` were read only to see what a builder would reuse. Target: WCAG 2.2 AA, plus the house 44 px touch floor. Ratios are WCAG relative luminance from the frontmatter hexes.

## Verdict

**Ready to build once H1 and the semantics and focus mediums (M1–M7) are in the spines.** Colour holds. Every new text pair passes: `lime` 9.68 and `danger-text` 10.15 on `panel`, and 8.25 and 8.65 on `panel-raised`. The `alert` menu rows reach 6.45, `muted` captions 5.98 and message text 14.94. The front bar is hidden from assistive technology with both counters printed, and GAGNÉ / PERDU / ÉGALITÉ / Victoire / Défaite are words, so the 1.05:1 lime/danger-text pair never carries meaning alone. Only four things fail on contrast: the Nuit swatch (1.17), the option-cell borders (1.80), the dim no-squad rows (3.20) and the mock's dim placeholder (3.49). What blocks:
- On the phone the modal sheet makes the incoming-message live region inert, so incoming messages are never announced there.
- The war screen's two-sided figures, the member tables, the squad tabs and the row menus have no semantics a builder can follow, and no defined place to send focus.

No new motion needs its own reduced-motion rule.

## Findings

- **[high]** H1. On the phone, incoming thread messages will never be announced. The Floor promises a polite "Léa : <message>" while the open sheet shows the thread. But the sheet is a `<dialog>` opened with `showModal()` (Implementation notes, Dialogs and Esc; `BottomSheetComponent`), which makes everything outside it inert. The house habit is one status region "in the page from load", and a region placed that way is inside the inert part, so it stays silent while the sheet is open. The same thread markup also lives in the desktop column, which invites two regions, or none. (`EXPERIENCE.md` § Accessibility Floor, Trade thread, 922; § Échanges, Trade thread, 503; Implementation notes, 1304; WCAG 4.1.3.) *Fix:* say that the thread carries its own polite region, empty at load, inside the thread markup itself: inside the sheet's `<dialog>` on the phone and inside the column on desktop. Only the instance on screen posts. Each post appends a node, as the capsule region does. Add a system test that asserts the announcement with the sheet open.

- **[medium]** M1. Only the Pont's front rows have words for the two-sided figures. The Floor gives words only to the G1 rows ("Duels : votre escouade 7, Cellule Bêta-Test 4"). Other two-sided figures read as bare numbers:
  - The war head's "<a> – <b>" over "FRONTS GAGNÉS" reads "2 à 1, Fronts gagnés", without saying whose 2.
  - Each front panel's two large counters read "7 4", with only decorative crests between them in the mock.
  - A PALMARÈS row's "<a> – <b> fronts" also reads as bare numbers.

  Position and colour are the only cue to which figure is whose. (`DESIGN.md` § Escouade et guerre, War face-off head 1384, Front panel 1385, Squad page head/PALMARÈS 1387; `EXPERIENCE.md` 919, 530; WCAG 1.3.1, 1.4.1.) *Fix:* extend the Fronts bullet to every two-sided figure, through visually hidden text:
  - The head reads "Fronts gagnés : Les Pixels Errants 2, Cellule Bêta-Test 1".
  - A front panel reads "Duels, gagné : votre escouade 7, Cellule Bêta-Test 4", then its caption.
  - A PALMARÈS row reads "Victoire contre Cellule Bêta-Test, 2 fronts à 1, semaine du 7 décembre".
  - The visible figures are hidden from assistive technology.

- **[medium]** M2. The member counters lists have no table semantics. DESIGN calls it a "table" with "column heads", but draws "rows with no frame of their own", and the mock builds it as `ul > li.th` plus grid rows. A port reads "Max 2 70 400" with no column names. ADVERSAIRES adds a head-to-head and an action cell that have no column at all. (`DESIGN.md` § Member counters table 1386; `EXPERIENCE.md` 530, 532; WCAG 1.3.1.) *Fix:*
  - Desktop: a real `<table>` captioned by its kicker ("Votre escouade, 5 membres"), with `th scope="col"` for DUELS, CAPSULES and MARCHÉ (FRAIS MARCHÉ on the squad page) and visually hidden heads "Face-à-face" and "Action". The name cell is the row header, "Chef d'escouade" inside it.
  - Phone: keep the labelled second line ("Duels 2 · Capsules 70 · Marché 400").

- **[medium]** M3. The squad page's tabs have no semantics, and the house rules contradict each other:
  - "Tabs and filters" forbids `role="tab"` and `<nav>` and asks for `aria-pressed`.
  - `docs/design-system.md` defines the shared `.tabs` as `nav.tabs` with `[aria-selected=true]`, which is invalid on links.
  - Built tabs disagree: Grand Inventaire uses links with `aria-current`, the booster reserves use `role="tablist"`.

  Nothing says whether MEMBRES, PALMARÈS and RÉGLAGES are three addresses or one page, or where focus goes. (`EXPERIENCE.md` § Primitives, Tabs and filters 285, § Squad page 532; `DESIGN.md` 1387; WCAG 4.1.2, 2.4.3.) *Fix:* three addresses, the tabs as links in a `nav` named "Escouade" with `aria-current="page"`, as Grand Inventaire and the ÉCHANGES sub-tabs do. The current panel's kicker is an h2. Add the focus row "squad tab followed → that tab's h2". Correct the `.tabs` row of `docs/design-system.md` to match.

- **[medium]** M4. VISIBILITÉ applies with each arrow key. It is a `SegmentedComponent`, which is native radios, "applied at once". Arrow keys check the next radio, so moving through the group makes the squad PRIVÉE and drops it from the Annuaire. If the change submits and reloads, focus is lost too. (`EXPERIENCE.md` 532; `DESIGN.md` 1387; WCAG 3.2.2, 4.1.3.) *Fix:* either use two `aria-pressed` buttons that act only on Enter, Space or click, or keep the radios and save on `change` through a Turbo Stream that never replaces the group. In both cases, add a polite status line: "Escouade privée : elle n'apparaît plus dans l'annuaire." Add the focus row "VISIBILITÉ changed → stays on the choice".

- **[medium]** M5. The row menus invite a broken ARIA menu, and their names collide.
  - "Exclure and Passer le rôle are menu items" will be built as `role="menuitem"`, without the menu's arrow-key, Home/End and focus model.
  - The "⋯" is named "Actions pour <name>" here but "Plus d'actions pour <name>" on Friend rows, and both live on the Amis screen (squad section rows).
  - In the thread, every "⋯" on Léa's messages is "Actions pour Léa", and every item is "Signaler le message de Léa".

  (`EXPERIENCE.md` 923, 518, 521, 503, Copy deck 201, 206; WCAG 4.1.2, 3.2.4, 2.4.6.) *Fix:*
  - Build every "⋯" as the Friend row's: a native popover of plain buttons, `aria-expanded` on "⋯", Esc or a click outside closing it with focus back on "⋯".
  - Use one name pattern, "Plus d'actions pour <name>".
  - In the thread, add the time: "Plus d'actions sur le message de Léa de 21 h 04" and "Signaler le message de Léa de 21 h 04".

- **[medium]** M6. The Focus table leaves focus on `body` after several new steps:
  - "Passer le rôle" confirmed: the former leader loses every "⋯", so "the next member row's ⋯" does not exist.
  - "Exclure" or "Passer le rôle" cancelled: the opener is a menu item inside a closed popover.
  - Quitter confirmed: the page becomes the Annuaire.
  - "DÉFIER" on a war row once its sheet closes: the button is now the text "Défi envoyé".
  - REJOINDRE refused (seat taken).
  - "CRÉER UNE ESCOUADE", "Inviter" and its "INVITER".
  - The report dialog closed from a thread message.
  - The trade closing while the player types: the field is replaced by the closed line, and the text is lost.
  - The phone's VOTRE ESCOUADE | ADVERSAIRES switch.

  (`EXPERIENCE.md` § Focus after each step 1029–1036, Accessibility Floor Keyboard 905; WCAG 2.4.3.) *Fix:* add these rows:
  - "Passer le rôle confirmed → the MEMBRES heading; the status says '<name> est Chef d'escouade'".
  - "Exclure / Passer le rôle / Quitter cancelled → that row's ⋯".
  - "Quitter confirmed → the Annuaire's h1, the toast polite".
  - "War challenge sheet closed → that row's name cell (`tabindex=-1`), which reads 'Défi envoyé'".
  - "REJOINDRE refused → the refusal line (`tabindex=-1`)".
  - "CRÉER UNE ESCOUADE → the sheet's name field; created → the squad page's h1".
  - "Inviter → the sheet's title; INVITER → stays on it, now 'Invité'".
  - "Report closed → the message's ⋯".
  - "Thread closed while focused → the closed line, the unsent text kept and shown read-only under it".
  - "War list switched → stays on the switch".

- **[medium]** M7. Destructive confirmations take focus on their action button. Under the Modal rule, initial focus goes to the first control, and the Copy deck lists "EXCLURE", "PASSER LE RÔLE" and "QUITTER" before "ANNULER". One Enter then removes a member, who loses the war capsule, or hands over the role, and neither can be undone. (`EXPERIENCE.md` § Primitives, Modal 286; Copy deck 201; § State Patterns 811–812; WCAG 3.3.4 by analogy, 2.4.3.) *Fix:* these three dialogs open on their title, as the Archive purchase confirmation does, so the consequence sentence is read before any button.

- **[medium]** M8. A rate-limit refusal and a successful send are both silent. Focus stays in the field. The refusal appears under it but is neither tied to the field nor announced, and the Floor rules out announcing the player's own sends, so the only sign of a send is the field emptying. The refusal's "dans un instant" gives no wait. (`EXPERIENCE.md` 503, 922, 1035; Copy deck 206; WCAG 4.1.3, 3.3.1.) *Fix:*
  - On refusal, give the field `aria-invalid` and `aria-describedby` to the line, and post the line once in the thread's region (H1).
  - Say the wait in seconds, read from the setting: "Réessayez dans 10 secondes."
  - On success, post a short "Message envoyé." ("Message sent.") once.

- **[medium]** M9. The message field has no lasting visible label. The spines say the field is "Votre message". The mock draws that text as a placeholder in `dim`, at 3.49:1 on `input`, so the label disappears once typing starts. (`EXPERIENCE.md` 922; `DESIGN.md` Trade thread 1162; mock board 5; WCAG 3.3.2, 1.4.3.) *Fix:* give the field a visible label "Votre message" (or a visually hidden label plus a placeholder in `muted`, 6.52:1 on `input`). State whether it is a single-line input, where Enter sends, or a textarea, where Ctrl/Cmd+Enter sends.

- **[medium]** M10. The phone thread sheet collapses when the keyboard is up or the screen is short. The sheet pins its title and its field with ENVOYER, and scrolls the messages between them.
  - At 320 × 568 with the keyboard open (about 260 px), or in landscape (320 px tall), little or nothing is left for the messages, and the focused field can sit under the keyboard or the pinned title.
  - `showModal()` focuses the first focusable element, the oldest message's "⋯". That scrolls the list to the top, against "newest in view" and the Focus row "→ the sheet's title".

  (`EXPERIENCE.md` 503, 1034, 1055; `DESIGN.md` 1162; WCAG 2.4.11, 1.4.10, 2.4.3.) *Fix:*
  - The sheet goes full height while the field has focus, and the field stays above the keyboard (`interactive-widget=resizes-content` or `visualViewport`).
  - Below 560 CSS px of viewport height nothing pins, as with the Confier bars.
  - The sheet's title carries `tabindex="-1"` and `autofocus`.

- **[medium]** M11. The new screens overflow at 320 CSS px and with 200 % text. The mock sets `white-space: nowrap` on the scores, the fronts won, the segments and the figures, and the spines never say what wraps:
  - **G1 rows:** each puts the label and "1 380 – 1 410" with the PiCoin mark on one line, about 300 px at 200 % against 256 px.
  - **Face-off head:** three columns, so on the phone each squad name gets about 80 px, and an unbreakable long name overflows even at 100 % (name length is an open question).
  - **Phone tabs:** MEMBRES · PALMARÈS · RÉGLAGES need about 390 px at 200 %.
  - **"VOTRE ESCOUADE | ADVERSAIRES":** about 400 px at 200 %.
  - **GUERRE panel:** it cuts the opponent's name with an ellipsis, and the Floor allows no tooltip, so sighted users lose the name there.

  (`DESIGN.md` 1382–1385, 1387; `EXPERIENCE.md` 1056; WCAG 1.4.10, 1.4.4.) *Fix:*
  - Counters drop under their label when they don't fit.
  - The face-off head stacks on the phone: ours, the fronts won, theirs.
  - Squad names wrap (`overflow-wrap: anywhere`), never with an ellipsis.
  - The switch uses `SegmentedComponent`'s `vertical_on_phone` behaviour, or wraps.
  - The tabs wrap to two lines.
  - Mock the war screen and the squad page at 320 × 568 and at 200 % text before the build.

- **[medium]** M12. Several phone controls fall under the house 44 px floor. On the phone, these are below 44 px:
  - REJOINDRE, DÉFIER, GARDER LE NOM and REFUSER LE NOM are "small secondary buttons", 32 px tall, and the mock draws them at 32 px in the phone frames.
  - The two segmented groups (VOTRE ESCOUADE | ADVERSAIRES, PUBLIQUE | PRIVÉE) are drawn 32 px tall.
  - The thread's "⋯" has no size at all.

  AA 2.5.8 passes everywhere: the smallest target is a 32 px "⋯" on desktop. (`DESIGN.md` 1386, 1388, 1003, 1162; mock boards 2, 3; `EXPERIENCE.md` Touch 936; house floor.) *Fix:* on the phone, give these a hit area of `{spacing.touch-min}`, 8 px apart. Make the segments `{spacing.touch-min}` tall, as the Deferred duels groups are. The thread's "⋯" follows the squad's: 32 px drawn, 44 px hit area.

- **[medium]** M13. The crest pickers fail non-text contrast and hide their focus.
  - The Nuit swatch (#1b2838) is 1.17:1 on `panel`, and its 2 px `outline` inset is 1.14:1, so the control is practically invisible.
  - The option cells' 1 px `line` boundary is 1.80:1 on `panel`, where Colors requires `line-deep` (3.20:1) for radio squares.
  - With native radios hidden behind drawn cells, nothing says where the focus ring goes.

  (`DESIGN.md` § Crest editor 1389, Colors 661; `EXPERIENCE.md` 920; WCAG 1.4.11, 2.4.7.) *Fix:*
  - Frame every swatch and option cell with `{components.control-border.css}` (`line-deep`, 3.20:1).
  - Keep the radios visually hidden, never `display: none`, and draw `{components.focus-ring.css}` on the cell through `:has(:focus-visible)`.

- **[low]** L1. The crest choices are named for roles, not hues, and the current choice is never visible. Colours are named "Épique", "Alerte" and "Seum", and the preview reads "écu, bande, épique et légendaire, manette". That tells a blind or colour-blind leader nothing about the crest. With no visible names, a voice-control user has nothing to say. (`EXPERIENCE.md` Copy deck 204, 920; WCAG 1.1.1, 2.5.3 in spirit.) *Fix:* name the hues ("Gris", "Jade", "Bleu ciel", "Violet", "Or", "Lime", "Orange", "Bleu glacier", "Bleu profond", "Nuit"). Show the current choice in each panel heading ("COULEUR 1 · Violet"). Write the English names now, not at the build.

- **[low]** L2. The crest is read twice where it "stands alone". The Floor names it by the squad's name in head panels and Annuaire rows, but the name is printed beside it in both. A crest is inline SVG, and `alt=""` does not apply to it. (`EXPERIENCE.md` 920, 536; WCAG 1.1.1.) *Fix:* make the crest decorative (`aria-hidden="true"`) wherever its squad's name is visible, which is every listed place. Only the editor's preview is an image with a name.

- **[low]** L3. The no-squad state of the Pont panel uses `dim` for text. Labels and "0 – 0" are drawn in `dim`, 3.20:1 on `panel`, and the tracks are `panel-raised` (2.73:1 for dim on them), yet they stay exposed. Colors keeps `dim` for decoration. (`DESIGN.md` 1382; WCAG 1.4.3.) *Fix:* hide the greyed rows from assistive technology, since the quiet line carries the state, or draw them in `muted` (5.98).

- **[low]** L4. A member's read-only settings and a private player's REJOINDRE are disabled controls. "The same rows read-only" invites disabled radios, out of the tab order and below contrast. "Every REJOINDRE disabled" leaves the reason line unlinked to the buttons. (`EXPERIENCE.md` 532, 808; WCAG 1.3.1, 4.1.2.) *Fix:* read-only rows become plain text ("Visibilité : publique"). REJOINDRE becomes `aria-disabled`, stays focusable and points to the private line through `aria-describedby`, as DÉFIER does.

- **[low]** L5. The war screen's liveness is unspecified. The Pont panel is "as of the page's load", but nothing says whether the war screen's counters update live. Every capsule opened in either squad changes them, so a builder who adds `aria-live` makes them chatty. (`EXPERIENCE.md` 529–530; WCAG 4.1.3.) *Fix:* say that the war screen is also as of load. If it ever updates, it does so silently, with no live region, and never replaces a focused node.

- **[low]** L6. A long message is read in full, and arrivals while the sheet is closed go unannounced. "Léa : <message>" reads the whole text, whose length limit is unspecified. With the phone's sheet closed, nothing is announced and "MESSAGES (n)" changes silently. Its n is the total, not the unread count. (`EXPERIENCE.md` 503, 922; WCAG 4.1.3.) *Fix:*
  - Cap the announcement at about 100 characters, then "…".
  - While the sheet is closed, the fold reads "MESSAGES (4) · 1 NOUVEAU", named "Messages, 4, dont 1 nouveau", and one polite "Nouveau message de Léa" is posted per burst.
  - The fold is a button with `aria-haspopup="dialog"`, its chevron hidden.

- **[low]** L7. The desktop thread column may not scroll by keyboard. Its messages scroll inside it. When the other player has written nothing, the column holds no "⋯" and nothing focusable, so Safari cannot scroll it by keyboard, and auto-scrolling on arrival can pull away a player reading older messages. (`DESIGN.md` 1162; WCAG 2.1.1, 2.2.2 in spirit.) *Fix:* make the list a focusable region (`tabindex="0"`, named "Messages"). Scroll to a new message only when the player is already at the bottom.

- **[low]** L8. The crest names have no English yet, and user text has no language marking. The crest names are "English at the build", so they risk shipping without `en.yml` entries. Squad names and messages are user text in an unknown language. (`EXPERIENCE.md` Copy deck 204, Language 939; WCAG 3.1.2.) *Fix:* put the English names in the Copy deck now (see L1). Let user text inherit the page's `lang` and carry `dir="auto"`, and note that as an accepted limit.

- **[low]** L9. The new screens' headings are not named. Nothing names the h1 of Guerre, Blason or the squad page. The Amis squad section's head is "the kicker style", which is not a heading. (`EXPERIENCE.md` Floor Screens 906, 521, 530, 535; WCAG 1.3.1, 2.4.6.) *Fix:*
  - Guerre's h1: "Guerre : Les Pixels Errants contre Cellule Bêta-Test".
  - Blason's h1: "Blason de <squad>".
  - The squad page's h1: the squad's name.
  - The Amis section: an h2 with the squad's name.
  - MEMBRES, VOTRE ESCOUADE, ADVERSAIRES and each front: h2 or h3.

- **[low]** L10. The staff queue's greyed "0" falls below 4.5:1, and the 320 px top bar is unchecked. At 0 the control is greyed but still active, since it opens "Rien à traiter.", so its visible "0" in `disabled-text` (2.83:1 on `steam-bar`) fails. The open state is not exposed. The native top bar is checked at 360 px only. (`EXPERIENCE.md` 310, 1072; `DESIGN.md` 1003; WCAG 1.4.3, 4.1.2, 1.4.10.) *Fix:* draw the 0 in `muted` (5.94:1). Expose `aria-expanded`, as the player chip does. Check that back, G, counter, staff queue, bell and avatar keep 44 px targets 8 px apart at 320 px.

- **[low]** L11. The crest editor discards changes silently. Leaving it before ENREGISTRER throws away every choice with no warning, which a mistaken back gesture triggers easily. (`EXPERIENCE.md` 535; WCAG 3.3.4 in spirit.) *Fix:* with unsaved changes, back asks "Quitter sans enregistrer le blason ?" ("Leave without saving the crest?"), with "QUITTER" and "RESTER", focus on its title.
