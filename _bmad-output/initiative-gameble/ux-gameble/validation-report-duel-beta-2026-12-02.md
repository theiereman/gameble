# Validation Report — gameble, duel beta update

- **DESIGN.md:** `_bmad-output/initiative-gameble/ux-gameble/DESIGN.md`
- **EXPERIENCE.md:** `_bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md`
- **Run at:** 2026-12-02
- **Reviewers:** `review-duel-beta-rubric-2026-12-02.md`, `review-duel-beta-accessibility-2026-12-02.md`, `review-duel-beta-coherence-2026-12-02.md`

## Overall verdict

The fast-path update replaced the Top Trump duel credibly: every token resolved, the flows' figures matched the formulas, and the core rules of `duel-rules.md` had a surface. Three kinds of problems stopped it being a clean contract. The new gesture, colours and card-face figures contradicted standing rules nobody had touched (the Drag and Esc primitives, the Colors roles, spec CAP-7). Top Trump states and motions survived outside the Duels section. The states around the drag, the stake and the deck editor were missing.

All three reviewers' findings are now fixed in the spines, with two exceptions. The live clock gap is accepted by the author for the beta. A handful of choices are left for the author or the mock variants. Two author decisions of 2026-12-02 shaped the fixes:
- nothing lengthens the 8 s live clock in the beta;
- an opponent's deck shows before a duel as its 8 cards sorted by cost, and a staked challenge adds a Challenge accepted step for the challenger.

## Category verdicts (rubric, before the fixes)

- Flow coverage — adequate → fixed (deck edit, practice, plain stake and long shot now in Flows 11 and 15)
- Token completeness — adequate → fixed (colour roles amended)
- Component coverage — thin → fixed (rows paired by name)
- State coverage — thin → fixed
- Visual reference coverage — adequate → fixed
- Bloat & overspecification — adequate → fixed (Duel row split, timings moved to Motion)
- Inheritance discipline — thin → fixed, with author items below
- Shape fit — adequate → fixed (height budget)

## Findings by severity

Outcome per finding: **fixed**, **rejected** (why), or **open** (left for the author or the mocks).

### Critical (0)

### High (15)

**[Rubric]** — The life colours break the Colors role rules (§ Colors)
- Outcome: **fixed**. A Duel life rule is added and the Lime, Gold and Danger rules name the duel's uses.
- The colours are bound by whose life is hit, from both shooters' views.
- Open: the two colours are to be picked in the mock variants. The alternative is accent against alert.

**[Rubric]** — Top Trump states and motion survive (§ State Patterns, Motion, Colors)
- Outcome: **fixed**. The rows are rewritten for shots, the face-up and drawn motions are replaced, and "a won round" is dropped.

**[Rubric]** — Drag interruptions have no rules (§ State Patterns)
- Outcome: **fixed**. Added Drag interrupted, Shot not delivered ("Envoi…") and the related focus rows.

**[Rubric]** — A staked copy can disappear before acceptance; a banned player's stake (§ State Patterns)
- Outcome: **fixed**. Added Stake no longer available and the "MISE DEMANDÉE" tag. The banned row gives the stake to the winner.

**[Rubric]** — ATQ and DEF are off the card face outside duel roles (§ DESIGN Card face)
- Outcome: **fixed**. They are on every face, per spec CAP-7 and CAP-39.
- Open: placement, size and fit at every size are to be mocked as variants.

**[Rubric]** — The challenger never sees the friend's deck before a staked duel (§ Duels)
- Outcome: **fixed**, by author decision: a new Challenge accepted step.

**[Rubric]** — The Drag and Esc primitives forbid the update's gesture (§ Interaction Primitives)
- Outcome: **fixed**. The Drag primitive lists its four places and their pick-up rules. Esc cancels a drag or aiming.

**[Accessibility H1]** — The 8 s live timer cannot be adjusted (WCAG 2.2.1)
- Outcome: **rejected** by the author for the beta: no deferred answer, no slow pace.
- The gap is recorded in the Accessibility Floor and Open questions. Deferred duels and practice are named as the ways to play without the clock.

**[Accessibility H2]** — The target overlay cannot hold its text at 320 px
- Outcome: **fixed**:
  - while aiming, the opponent's 4th card hides and the three targets share the row, about 90 px each;
  - each overlay holds the chance and two short lines;
  - the full figures go in the banner;
  - hand cards are sized from the column, not from `card-xs`.
- Open: confirm at 320 × 568, in landscape and at 200 % text in the mocks.

**[Accessibility H3]** — Focus has nowhere to go when its card leaves
- Outcome: **fixed**. Focus rows are added for a destroyed or moved card, a timeout during aiming and a closed sheet. The staging moves focus before it removes a node.

**[Coherence H1]** — Challenge received shows the challenger's queue order
- Outcome: **fixed**, by author decision: 8 cards sorted by cost, never in queue order.

**[Coherence H2]** — ATQ and DEF on every card face
- Outcome: **fixed**. Same fix as the rubric's card-face finding.

**[Coherence H3]** — Le Chattomètre's long shots have no surface
- Outcome: **fixed**:
  - a Duel long shots row in Le Chattomètre;
  - "Coup improbable !" in the banner;
  - Flow 11, shot 9.
- Open: how much a long shot moves the index (`[ASSUMPTION]`, to settle in architecture).

**[Coherence H4]** — The accessibility example breaks the formulas
- Outcome: **fixed**. Every accessible example now uses Flow 11's cards and checks out.

**[Coherence H5]** — Top Trump rules left in untouched sections
- Outcome: **fixed**:
  - the Esc rule;
  - the Motion rows;
  - the state rows;
  - the i18n "Duel labels" example;
  - the navigation's ALPHA tag (now ALPHA, then BÊTA);
  - the lime "won round".

### Medium (36)

**[Rubric] No flow edits a deck.** **Fixed.** Flow 11, step 1: Léa drags Quake into the front.

**[Rubric] No flow covers a plain stake.** **Fixed.** Flow 15, step 6 uses "AJOUTER UNE MISE".

**[Rubric] Gold used as a general accent.** **Fixed.**
- The Gold rule lists the duel's gold uses: the K.-O. badge, "K.-O. !", the pot, and the deferred duels approved on 2026-11-30.
- The reticle, the exposed frame and "Plus beau coup" are moved off gold. "QUITTE OU DOUBLE" moves to accent.

**[Rubric] Figure colours on the opponent's shot.** **Fixed.** A figure takes the colour of the life it hits.

**[Rubric] New rows not paired one to one.** **Fixed.** Every Duels entry now pairs by name across both spines. Stake, Seum gauge, Head-to-head and Challenge accepted get their own DESIGN entries.

**[Rubric] Names resolving to nothing or to several things.** **Fixed.**
- Sort becomes a Tabs and filters row.
- Phone sheet becomes "the Modal (a bottom sheet on the phone)".
- The Gauge is drawn inline.
- Segmented and Radio tiles become the settings' segmented groups.
- "see Capsule opening" now points to Motion, Capsule opening (Explosion A).

**[Rubric] The Friend profile's DUELS block is not drawn.** **Fixed.** A DUELS line is added to the Friend profile in both spines.

**[Rubric] Double-or-nothing on the trade side.** **Fixed.** "DUEL" goes into Trade waiting for the player, placed after ACCEPTER and before CONTRE-PROPOSER and REFUSER (`[ASSUMPTION: order]`).

**[Rubric] Deck editor error states lost.** **Fixed.** Added Deck change not saved, offline and two tabs, and the edit of a deck in a pending challenge.

**[Rubric] "No deck" written for the old model.** **Fixed.** It covers fewer than 8 cards with duel values, or none within 90.

**[Rubric] Double-or-nothing eligibility.** **Fixed.** DUEL is absent on an open request and between tied accounts. The PiCoin clause is dropped.

**[Rubric] Can the 4th hand card shoot?** **Fixed.** Any hand card can shoot. The player's 4th card is never dimmed.

**[Rubric] Refusal said to be silent, but the challenger reads "a décliné".** **Open.** The line stays `[ASSUMPTION]`, listed for the author.

**[Rubric] Deck editor's keyboard way points at VITRINE.** **Fixed.** It is now self-contained.

**[Rubric] Double announcements and missing focus rows.** **Fixed.**

**[Rubric] Duel row of 650 words.** **Fixed.** Split into five rows.

**[Rubric] No height budget.** **Fixed.**
- The board, from the header to the player's life, fits 320 × 568 in portrait and in landscape.
- FILE and JOURNAL sit under it.

**[Accessibility M1] Announcements come twice, stale and long.** **Fixed.**
- The banner is a non-live focus target.
- One sentence after the opponent's shot, and no seconds announced.
- Target names give the decision first.

**[Accessibility M2] No way out of aiming without a drag.** **Fixed.** An explicit aiming state: switch shooter, ANNULER, ANNULER LA VISÉE, Esc.

**[Accessibility M3] Dimming by opacity.** **Fixed.** Only the art dims; reasons are shown in text.

**[Accessibility M4] The 5 s undo toast.** **Fixed.** A persistent ANNULER sits beside the status line.

**[Accessibility M5] ◀ ▶ too small and lost at the ends.** **Fixed.** A full-width "◀ AVANCER / RECULER ▶" bar, 44 px tall, with `aria-disabled` at the ends.
- Out of scope: VITRINE's own missing buttons, which the Moi row already flags.

**[Accessibility M6] 60 s to read a staked live challenge.** **Partly rejected.** The extra time is part of the accepted clock gap. The non-rule part is fixed: each stake side is a heading over a list, each card named in order rarity, title, Prix moyen.

**[Accessibility M7] A finger picks up at once on the scroll axis.** **Fixed.**
- The board fits the viewport.
- A finger holds still when the page is zoomed.
- The page scrolls at the viewport's edge during a drag.

**[Accessibility M8] SEUM +20 semantics.** **Fixed.** A toggle with `aria-pressed`, placed before the hand, which can be turned off. Target names give both chances.
- Open: an automatic shot never spends it (`[ASSUMPTION]`, `duel-rules.md` is silent).

**[Coherence M1] The 4th card looks unplayable.** **Fixed.** As the rubric's 4th-card finding; the opponent's 4th reads "Hors de portée".

**[Coherence M2] Colours by type.** **Fixed.**

**[Coherence M3] Bot recipe.** **Fixed.** The line now reads "Deck tiré du catalogue".

**[Coherence M4] Double-or-nothing edge cases.** **Fixed.**

**[Coherence M5] No line when a win brings no capsule.** **Fixed.** "Pas de capsule : le jeu a joué un de vos coups."

**[Coherence M6] Flow 11 breaks shields first.** **Fixed.** Hugo plays "Gros calibres", a deck he edited to hold Hades back.

**[Coherence M7] Card-left notice on a game deck.** **Fixed.**
- Léa edits "Les cultes" in step 1.
- A rebuilt game deck gets no line.

**[Coherence M8] Two DUELS badge rules.** **Fixed.** One rule: the À VOUS DE JOUER count. Count badge, copy and navigation are updated.

**[Coherence M9] DÉFIER EN DUEL only for online friends.** **Fixed.** Offered for any friend who can duel.

**[Coherence M10] Stake no longer honoured.** **Fixed.** As the rubric's staked-copy finding.

**[Coherence M11] Tie reason revealed.** **Fixed.** No stake and no DUEL, with no reason given.

### Low (29)

**[Rubric] Practice, feedback and long shot not in a flow.** **Fixed**, in Flow 11.
- The feedback form already sits on the Duel result.

**[Rubric] Flows speak the tap model.** **Fixed.** They use the drag.

**[Rubric] Danger-text contrast not stated.** **Fixed.**

**[Rubric] "En jeu" has no visual; tag collision.** **Fixed.** "EN JEU" is drawn as the Reserved tag, which sits over the Deck tag.

**[Rubric] Capsule opening reference.** **Fixed.**

**[Rubric] Own exposed state; Card in a deck misses listings.** **Fixed.**

**[Rubric] The prototype's superseded gesture.** **Fixed.** The prototype's tap and colours are now marked as not carried over.

**[Rubric] Which Écrans des Duels boards hold.** **Fixed.** Board 10 holds; the rest are superseded.

**[Rubric] DESIGN carries behaviour and timings.** **Fixed.** The timings moved to Motion, with new rows: Duel aiming line, Duel impact, Deck editor drag.

**[Rubric] `sources` and CAP range; status final.** **Fixed**: `duel-rules.md` is added to both spines' sources, and the CAP range now reads CAP-39 to CAP-42, CAP-50 to CAP-54.
- **Rejected**: keeping a draft status. In Update mode, Finalize sets the status, and the open items list what still waits for the mocks.

**[Rubric] Copy deck gaps.** **Fixed.** English glosses added, the new strings and the one-card form.

**[Rubric] "Mise impossible…"** **Fixed.** Dropped.

**[Rubric] "Le bot joue un deck <recette>".** **Fixed.**

**[Accessibility L1] Life colours under two rules.** **Fixed.**

**[Accessibility L2] Stats inside the gradient.** **Fixed.** The text sits wholly where the veil reaches 92 %.

**[Accessibility L3] Reduced motion gaps.** **Fixed.**

**[Accessibility L4] The hand as a radio group.** **Fixed.** It is a toolbar with a roving tab stop.

**[Accessibility L5] Symbols read badly.** **Fixed.** "·", "−n" and "K.-O." are read as words.

**[Accessibility L6] Stake focus and names.** **Fixed.**

**[Accessibility L7] FILE thumbnails.** **Fixed.** They are inert; FILE is one line of text.

**[Coherence L1] Head-to-head wording and scope.** **Fixed**: `duel-rules.md` now says "Vous 7 – 4 Léo".
- **Open**: whether alpha duels count is left for the author.

**[Coherence L2] Achievement exceptions.** **Fixed.** One line under the table.

**[Coherence L3] Missing strings.** **Fixed.**

**[Coherence L4] Flow 15 copy and gaps.** **Fixed.**

**[Coherence L5] Flow 14 timing and copy.** **Fixed.** The push arrives that night, and the copy gets the "il reste <h> h" form.

**[Coherence L6] Deck list thumbnails.** **Fixed.** They show duel values in both spines.

**[Coherence L7] Duel values for a visitor.** **Fixed.** The face is everywhere; the DUEL block is on the card detail.

**[Coherence L8] Banned stake; seum emptied line.** **Fixed.**

**[Coherence L9] The player's own exposed state.** **Fixed.**

## Left for the author or the mocks

- **Mock variants:**
  - the card face's ATQ and DEF;
  - the duel board at 320 × 568 in portrait, in landscape and at 200 % text, aiming included;
  - the deck editor;
  - the two life colours.
- **Choices for the author:**
  - whether a refused challenge tells the challenger;
  - how a long shot moves Le Chattomètre;
  - whether an automatic shot may spend a full seum;
  - whether the head-to-head counts alpha duels;
  - the names "LANCER LE DUEL" and "MISE DEMANDÉE";
  - the live challenger's 30 s to launch a staked duel.
- **Accepted gap:** the live clock (WCAG 2.2.1), to revisit after the beta.

## Spec changes this needs (not made)

- `duel-rules.md`, Seum: whether an automatic shot spends a full gauge (the UX says no).
- `duel-rules.md`, Stakes: the challenger's launch step after the friend accepts a staked challenge, and its 48 hours in a deferred challenge.
- `duel-rules.md`, Reward and record: how a landed long shot feeds Le Chattomètre.

The one spec edit made is wording only: "Toi 7 – 4 Léo" became "Vous 7 – 4 Léo".

## Reviewer files

- `review-duel-beta-rubric-2026-12-02.md`
- `review-duel-beta-accessibility-2026-12-02.md`
- `review-duel-beta-coherence-2026-12-02.md`
