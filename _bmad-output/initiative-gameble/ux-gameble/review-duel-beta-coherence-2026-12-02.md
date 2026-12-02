# Duel beta UX: coherence review (2026-12-02)

Scope: the uncommitted UX update for the redesigned duel (`EXPERIENCE.md` Duels, its Copy deck rows, Reserved tag, State Patterns, achievements 24 to 33, Accessibility Floor, Flows 11, 14 and 15; `DESIGN.md` Duels), checked against `spec-gameble/duel-rules.md`, `spec-gameble.md` CAP-7, CAP-11, CAP-39 to CAP-43 and CAP-49 to CAP-54, `achievements.md` "Duel achievements", and the decisions and fast-path assumptions at the end of `.memlog.md`. It also covers the spine sections the update did not touch that still mention duels.

## Verdict

**Fix before the author's sign-off.** The core rules come through correctly: front row of 3 and a hand of 4, the opponent's queue shown only as a count, the chance, damage, riposte and both K.-O. badges, exposed, the turn skipped with an empty hand, both end conditions, 8 s, 3 s staging, 60 s reconnection, automatic play, deferred deadlines and the 2-hour reminder, stakes and their reservations, double-or-nothing, seum, head-to-head, Plus beau coup and Victoire à 1 PV, decks and slots. Budget 90 and life 22/21 are used everywhere. Every flow number fits the formulas except one accessibility example. Five high findings remain:

1. Challenge received shows the challenger's queue order to the friend.
2. The card face drops ATQ and DEF everywhere outside the duel.
3. Le Chattomètre's long-shot feed has no surface.
4. One accessibility example breaks the formulas.
5. Top Trump interaction rules survive in sections the update did not touch.

Counts: critical 0, high 5, medium 11, low 9.

## Numbers checked

Flow 11 resolves to one consistent set of cards: Quake ATQ 7 / DEF 4; Portal 2 10/5; Half-Life 6/4; Doom ≤4/2; Celeste ≤5/4; Cave Story 2/3; Hades 10/5 (an Épique, so ATQ 10, which fits the 7-point riposte on Cave Story); Terraria 8/≤3; Hollow Knight 7+Terraria DEF/3; Dead Cells 2+Terraria DEF/5.

| Flow | Figures shown | Formula result |
|---|---|---|
| 11, shot 1 | 58 % · −2 · −6 | 7/12, 7−5, 10−4: correct |
| 11, shot 1 | 64 % · −3 · −2 | 7/11, 7−4, 6−4: correct |
| 11, shot 1 | 78 % · −5 · 0 | 7/9, 7−2, ≤4−4: correct |
| 11, shot 1 | Hugo 21 → 16 | correct |
| 11, shot 2 | 71 % · −6 · 0 | 10/14, 10−4: correct |
| 11, shot 2 | Léa 22 → 16 | correct |
| 11, shot 9 | 29 % · 0 · −7 | 2/7, 2−5→0, 10−3: correct |
| 11, shot 13 | 73 % · −5 · K.-O. vs 3 PV; Raté −7 · Raté K.-O. vs 6 PV | 8/11, 8−3: correct; both KOs above 50 % |
| 11, shot 13 | 62 % · −3 · K.-O.; Raté −2 | 8/13, 8−5: correct |
| 11 | Plus beau coup 29 % | correct (her lowest landed hit) |
| 14, step 4 | "Touché ! −4" on Quake | the shooter has ATQ 8: possible |
| 14, step 5 | exposed "100 % · −6 PV" against 3 PV | KO: correct |
| 15, step 6 | Terraria on Hades "62 % +20 · 82 % · −3 · K.-O." against 3 PV | 8/13, 8−5, seum stays under 100 %: correct, and the same values as Flow 11 |

Also correct: the chance range of 17 % to 91 % (1/6 and 10/11), the first shooter on 22 and the second on 21, and seum notches 1/3 then 3/3.

The figures outside the flows that fail are in H4 and M6.

## Findings

### High

**H1. Challenge received shows the challenger's deck in queue order, on every challenge, and only one way.**
- Location:
  - `EXPERIENCE.md`: Duels, Challenge received ("the challenger's deck as 8 small cards with their ATQ and DEF in queue order"); IA row Challenge received.
  - `DESIGN.md`: Duels, Challenge received.
  - Flow 11 step 3 (unstaked) and Flow 15 step 4.
- Spec:
  - duel-rules, A duel: "A player sees their own queue; of the opponent's they see only the count." The bot and the simulations "never see the hidden queue".
  - Stakes: "Before accepting, both players see the two stakes side by side … and both decks' ATQ and DEF."
- Problem: the friend learns the challenger's exact order before the first shot, and can pick a counter-deck. The challenger never sees the friend's deck. The spec asks for both decks, and only for a staked challenge.
- Fix:
  - Show the deck's cards in a neutral order (by ATQ, or as a summary), never in queue order.
  - Decide whether unstaked challenges show a deck at all.
  - For a staked challenge, give the challenger a look at the friend's chosen deck before the duel starts (or the spec's "both" needs the author's amendment). Mark it as an author decision.

**H2. ATQ and DEF are left off the card face outside duel roles.**
- Location:
  - `DESIGN.md`: Duels, "Duel stats on the card face" ("Elsewhere the card face stays as it is"; whether every face shows them is left to a `[NOTE FOR UX]`).
  - `EXPERIENCE.md`: Duels, Duel values ("It is not on the public card page").
  - Neither Card face section mentions ATQ and DEF.
- Spec:
  - CAP-7: "The card face shows the title, … card number, and its ATQ and DEF (CAP-39)."
  - CAP-39: "The card shows ATQ and DEF."
- Fix: put ATQ and DEF at the foot of every card face (the author's 2026-12-02 decision already places them there) and update the Card face sections of both spines. Otherwise record the conflict as an open question for the author to amend CAP-7. The variants mock can still choose size and placement.

**H3. Le Chattomètre's long-shot feed has no surface.**
- Location: `EXPERIENCE.md` Le Chattomètre, Fil d'activité, Duels and Copy deck; `DESIGN.md` Chattomètre. None mentions duel hits.
- Spec: CAP-42 and duel-rules, Reward and record: "Hits under 30 % that land feed Le Chattomètre."
- Fix: state what a landed hit under 30 % does: a feed entry, a contribution to the luck reading, or both. Write its copy and visibility (practice excluded, private profiles as in Le Chattomètre), and mention it in Flow 11 shot 9 (29 %).

**H4. An accessibility example breaks the formulas and contradicts Flow 11.**
- Location: `EXPERIENCE.md` Accessibility Floor, Duels.
- Spec: chance = ATQ/(ATQ+DEF); damage = max(0, ATQ−DEF); riposte = max(0, target ATQ − shooter DEF); DEF 1-5.
- Problem:
  - "Half-Life, ATQ 9, DEF 4 : 64 % de toucher. Touché : Hugo perd 5 PV. Raté : vous perdez 2 PV."
    - 64 % against DEF 4 means a shooter with ATQ 7, so the damage is 3, not 5.
    - A riposte of 2 from an ATQ 9 target needs shooter DEF 7, which is impossible.
    - Flow 11 gives Half-Life ATQ 6.
  - "Hugo tire avec Doom sur Quake : touché, vous perdez 4 PV": Doom needs ATQ 8, but Flow 11 caps Doom at ATQ 4.
- Fix: reuse Flow 11's cards. Write "Half-Life, ATQ 6, DEF 4 : 64 % de toucher. Touché : Hugo perd 3 PV. Raté : vous perdez 2 PV." and use another shooter for the 4-PV line, or "Portal 2 sur Celeste : touché, vous perdez 6 PV".

**H5. Top Trump rules survive in sections the update did not touch.**
- Location (`EXPERIENCE.md` unless noted):
  - Interaction Primitives, Esc: "clears the latest choice of the move in progress (direction, then stat, then card)".
  - Motion: "Duel card face up … The caller's card flips face up, then the answer's", and "Duel card drawn".
  - State Patterns:
    - Deferred challenge cancelled: "first call".
    - Deferred move past its deadline: "in the next round".
    - Move not delivered: "The button reads ENVOI…", but no button shoots by drag.
    - Waiting for the other move: "The round heading … ('Hugo répond…')", where the banner now says "<name> vise…".
  - Accessibility, i18n: "Duel labels … ('La plus ancienne', 'Oldest')".
  - Desktop and phone navigation: the "ALPHA tag".
  - `DESIGN.md` Colors, lime: "a won round's outcome word in a duel", where DESIGN Duels now gives "Touché !" in text-max.
- Spec: duel-rules (shots, no rounds or calls). The memlog's change entry says these surfaces are removed.
- Fix:
  - Esc cancels a drag or closes the card sheet and never leaves the duel.
  - Replace the two Motion rows with the impact staging (or point to DESIGN Duels, impact).
  - Reword the states with shot, banner and "<name> vise…".
  - Drop the stat-label example.
  - Navigation: "ALPHA, then BÊTA".
  - Drop the lime "won round" use.

### Medium

**M1. The player's 4th hand card looks unplayable.**
- Location: `EXPERIENCE.md` Duel (player's side, "the 4th waiting"); `DESIGN.md` Duel ("the waiting fourth 8px lower, at 60% opacity, with 'Attend'", for both hands).
- Spec: "The shooter drags one of their hand cards". CAP-41: "aims one hand card". Only targets are limited to the front.
- Fix: the 4th card differs only as a target. Dim it and label it on the opponent's side ("Hors de portée" or similar). On the player's side, keep it at full opacity and draggable, set apart without "Attend". Say in Comment ça marche that any hand card can shoot.

**M2. Damage and riposte are coloured by type, not by whose life they hit.**
- Location: `DESIGN.md` Duels, Life colours ("every riposte figure in lime, every damage figure in danger-text"); `EXPERIENCE.md` Duel ("the player sees the same chance, damage and riposte the opponent saw").
- Spec: the riposte shows "in the colour of the shooter's own life bar".
- Problem: on the opponent's shot, the riposte hits the opponent (a danger-text bar) but shows in lime, and "Touché" hits the player but shows in red.
- Fix: colour each figure by the life it hits. On the opponent's shot, Touché is lime and Raté is danger-text. State this for both shooters.

**M3. The practice bot plays a recipe the spec does not give it.**
- Location: `EXPERIENCE.md` Practice duel ("Le bot joue un deck <recette>"); `DESIGN.md` Practice duel ("the line naming the bot's recipe").
- Spec: CAP-50 and duel-rules: "Its deck is drawn from the current catalog within the budget and ordered by the best order rule for that deck."
- Fix: drop the recipe line, or name the order rule ("Deck tiré du catalogue · boucliers devant") if a line is wanted.

**M4. Double-or-nothing has wrong and missing edge cases.**
- Location: `EXPERIENCE.md` Double-or-nothing, State Patterns "Received proposal" (row at about line 681); `DESIGN.md` Double-or-nothing.
- Spec: CAP-11 ("with no currency"; the sender's side may be empty; at most 4 different cards per side) and CAP-53 (at least one card on each side).
- Problems:
  - "DUEL is absent when … the proposal holds PiCoins" describes a case that cannot happen.
  - Nothing removes DUEL from an open request whose sender side is empty.
  - The received-proposal state still lists only "ACCEPTER", "CONTRE-PROPOSER", "REFUSER".
  - DESIGN places DUEL "between ACCEPTER and REFUSER" and ignores CONTRE-PROPOSER.
- Fix:
  - Drop the PiCoin clause.
  - Make DUEL absent while either side is empty (and between tied accounts, see M11).
  - Add DUEL to the received-proposal state and fix its place among the four actions in both spines.
  - Say whether a counter-proposal received offers DUEL too.

**M5. No surface for a win that earns no capsule because the game played a move.**
- Location: `EXPERIENCE.md` Duel result and Copy deck. Flows 11 and 14 promise "a win would bring no capsule".
- Spec: Reward and record: a capsule is given "only if the game played none of the winner's moves".
- Fix: add a result line, for example "Pas de capsule : le jeu a joué un de vos coups.", to the Duel result row and the Copy deck.

**M6. Flow 11 breaks shields-first order.**
- Location: `EXPERIENCE.md` Flow 11, steps 4 and 6.
- Spec: game decks are "ordered shields first (highest DEF at the head of the queue)".
- Problem: Hugo plays the game deck "Les stars", which opens with Portal 2 (DEF 5), Half-Life (DEF 4) and Doom (DEF 2), yet Hades (DEF 5) only reaches his front at shot 9.
- Fix: make Hugo's deck one he edited (for example, he moved Hades to the back), or swap Hades for a DEF 2 card at shot 9 and refit Cave Story's figures.

**M7. Flow 11 shows a card-left notice on a deck the game rebuilds.**
- Location: `EXPERIENCE.md` Flow 11 failure path ("Quake a quitté Les cultes, remplacée par Braid.").
- Spec: the game rebuilds its three decks "when a challenge starts, until the player edits them".
- Problem: an unedited "Les cultes" would be rebuilt anyway, so the replacement notice belongs to an edited deck.
- Fix: have Léa make one edit in step 1, which also shows the editor, or move the notice onto an edited deck. Say in Défier un ami whether a rebuilt game deck gets a notice.

**M8. The DUELS badge has two definitions.**
- Location: `EXPERIENCE.md` Count badge and Copy deck "Duel and Échanges badges" ("a 1 while a duel in progress waits", "Duels, 1 duel en cours") against Turn notice ("count what waits in À VOUS DE JOUER: 'Duels, <n> à jouer'"); `DESIGN.md` Tab bar.
- Fix: keep one rule, the À VOUS DE JOUER count (live duel left, challenges received, deferred shots), and update the Count badge row, the badge copy and the navigation lines.

**M9. "DÉFIER EN DUEL" is offered only for online friends.**
- Location: `EXPERIENCE.md` IA row Défier un ami (edited in this diff: "on an online friend's row"), Public profile ("for an online friend").
- Spec: CAP-52: "A player challenges a friend, online or not, to a deferred duel."
- Problem: Défier un ami itself opens on DIFFÉRÉ "from a friend who is not online", so the button must exist for offline friends.
- Fix: show "DÉFIER EN DUEL" for every friend who can duel, opening on EN DIRECT or DIFFÉRÉ by presence.

**M10. No state for a stake that can no longer be honoured.**
- Location: `EXPERIENCE.md` State Patterns (nothing for stakes).
- Spec: Stakes: the friend's copies are reserved "when they accept"; "a staked copy is a free copy".
- Problem: between sending and accepting, the friend can trade, list or entrust a staked card. With double-or-nothing, the trade's sides can change.
- Fix: add a state: accepting refuses inline ("Une carte de la mise n'est plus disponible.") and the challenge is cancelled or returns to the challenger. Cover a deferred challenge too.

**M11. The tie refusal tells players the back-office tied their accounts.**
- Location: `EXPERIENCE.md` Stake ("Mise impossible entre ces comptes." `[ASSUMPTION]`), Flow 15 failure path.
- Spec: Stakes: "Accounts the back-office ties together cannot stake against each other." Elsewhere ties act silently (CAP-46's best order skips tied accounts, and Archive entrusting accounts are staff-only).
- Problem: a visible reason confirms an anti-abuse signal to the players it targets.
- Fix: leave "AJOUTER UNE MISE" and "DUEL" absent with no reason, or use a neutral reason. Have the author decide.

### Low

**L1. Head-to-head wording and scope.**
- Location: `EXPERIENCE.md` Head-to-head.
- Spec: "Toi 7 – 4 Léo"; CAP-42 "every finished duel against that friend".
- Notes:
  - The UX's "Vous 7 – 4 Léo" is right under Voice and Tone ("always 'vous', never 'tu'"). The spec's example should be aligned by the author, not the UX.
  - The UX counts only duels "under the rules in force", narrower than "every finished duel". Confirm which applies (alpha duels between the pair).

**L2. Achievements 29 and 33 omit the spec's exceptions.**
- Location: `EXPERIENCE.md` Achievement titles and conditions.
- Spec: achievements.md: "A card destroyed by an automatic shot does not count for Valuation Error, and a win in which the game played one of the winner's moves does not count for Certified Versatility." Also "over any number of duels".
- Fix: add one line under the table, without changing the approved titles.

**L3. Strings missing from the Copy deck.**
- Missing: "CAPSULE DE DUEL GAGNÉE", "Capsule de duel déjà gagnée aujourd'hui.", "Le bot joue un deck <recette>" (see M3), "Entraînement : ne compte pour rien.", "Connexion perdue… <s> s", and the opponent's skipped turn ("<name> passe : plus de carte en main.").
- Fix: add them to the Duel, Duel result and Deferred rows.

**L4. Flow 15 copy and gaps.**
- "<leur côté>" for one proposer should be "<son côté>".
- "gardez le vôtre", once filled with "Hades", leaves "le vôtre" pointing at nothing against two Rares. Use "gardez votre mise" or similar.
- Step 6 omits the Raté figure, which the spec says every target shows.
- Step 6 never says Hades is in that later duel's pot.

**L5. Flow 14 timing.**
- The push "il reste 23 h" arrives "Tuesday morning", but Inès shot on Monday evening with 1 day per move, so the push comes Monday evening.
- The copy "il reste <j> j <h> h" needs a form without days ("il reste 23 h").

**L6. Deck list thumbnails differ between the spines.**
- `DESIGN.md` Deck list says "8 covers", while `EXPERIENCE.md` says "with their ATQ and DEF" and DESIGN's own stats rule includes the deck list.
- Fix: align on thumbnails with stats.

**L7. Duel values visibility is unclear.**
- `EXPERIENCE.md` Duel values says "a visitor sees it" but also "It is not on the public card page", a visitor's only card view.
- Fix: say where a visitor sees it, or drop the clause.

**L8. Banned/deleted state and seum result lines.**
- State Patterns "Opponent banned or deleted" does not say a stake goes to the winner (spec: "a stake goes to the winner as in any duel").
- The Duel result does not tell a staked winner that their own seum gauge emptied.

**L9. The player's own exposed state is undescribed.**
- Exposed is drawn only for the opponent's side. The player's side, when exposed, should read "À découvert" too, and the opponent's targeting of it should be described ("100 % · −<n> PV", no riposte).

## Coverage of duel-rules surface rules (no finding)

These are represented and agree with the spec:
- the front row of 3, the hand of 4, and the own queue shown in full with the opponent's as a count;
- drag to shoot, with a non-drag VISER / TIRER SUR path (an accessible alternative to the spec's "drags");
- K.-O. and "Raté : K.-O." badges, told apart by words and colour;
- hits destroy the target, misses riposte, and the shooter's card is spent;
- the refill order, and the turn skipped with an empty hand;
- KO on one's own riposte, and the life-based end with draws;
- 8 s, 3 s staging under reduced motion, 60 s reconnection, the safe instinct auto-shot, and no forfeit;
- 1/2/3 days per move, the 48-hour cancellation, the 2-hour reminder, and opening the duel playing the last shot first;
- one live duel beside any number of deferred ones;
- the stake composer limits (4 different cards, at least one per side, cards only), with reservation at send and at accept, "En jeu", the pot and the burst, draws returning the stakes, and refusal free and silent;
- double-or-nothing payouts, with the trade staying open on refusal and closing at the start;
- seum notches, full at 3, +20 capped at 100, spent whole, emptied by a staked win, and shown before accepting;
- the capsule on the first UTC-day win, never in practice;
- the record under the rules in force, Plus beau coup and Victoires à 1 PV on the profile;
- "anonyme" for a banned or deleted opponent;
- three game decks with "Créé par le jeu" and rebuilds until edited, 5 decks with 4 and 5 bought, one-change editing (swap within budget or move), a new deck from a recipe or a copy, and the Deck tag with the card-left notice;
- a private player cannot duel, and the BÊTA banner and feedback appear.

What the export includes (decks, duel history, stakes) is not surfaced in the UX beyond the generic Export state. That is acceptable, since the spec puts it in the export's contents rather than on a screen.
