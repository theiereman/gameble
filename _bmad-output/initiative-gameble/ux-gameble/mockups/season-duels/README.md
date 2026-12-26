# Season duels: style and animations

Mockups of the season duels screens, validated by the author on 2026-12-26. Nothing here is built yet: they are the reference for the look and the motion, the rules of the duel do not change.

Every page is plain HTML with its images in `images/`: open it in a browser, or read its source for sizes, colours and durations. Only the fonts come from the network. The boards have a fixed size, given by the `style` of `<main class="scr">`.

| File | Screen |
| --- | --- |
| `Main`, `Combat` | The board, on the player's turn and while the cards strike |
| `Resultat` | End of the duel |
| `Cartes` | Cards and slots |
| `Hub`, `Editeur` | Duels screen and deck editor |
| `HubTel`, `EditeurTel`, `PlateauTel`, `ResultatTel` | The same on a phone |
| `Animations` | Placing, hit, destruction, points, end of the duel |

`Animations.html` is playable: drag a card to a free slot, or click the card then the slot; click a card on the table to make it strike; end the turn. The strip under the board belongs to the mockup only: it plays the points, a victory or a defeat, or starts again.

## Where each animation is, in `Animations.html`

| Moment | Methods |
| --- | --- |
| Strike: wind-up, blow, return | `blows` |
| Card hit | `hit`, `lose`, `syncFilter` |
| Card destroyed | `blocks`, `crumble`, `grainSheet` |
| Card placed | `lay`, `arrive`, `kindle` |
| Points | `through`, `points`, `notch`, `drawLead` |
| End of the duel | `finish` |
| Clock, shake, effect pixels | `tick`, `shake`, `paint` |

With reduced motion the effects are skipped and the values change at once. The turn logic in the page is only enough to chain the animations: do not port it.

## Settled

- A card that is hit: its image slips 12 px in the direction of the blow, 20 px on a kill, and settles in a third of a second.
- A destroyed card: blocks of mixed sizes fizz in 1 px grain, then leave as fine dust, in 680 ms.
- A placed card slams into its slot, then its image switches on from top to bottom. The rarer the card, the stronger the impact.
- Points: one grain per point flies to the score bar and pushes it one notch, from an empty column or from excess damage.
- End: the bar locks, the beaten side's cards crumble in turn, the result window opens like a tube switching on. A defeat shows no trophy and no capsule.

## Not covered

- Powers and family bonuses, which the animated board does not play.
- The animations on a phone.
- Safari and Firefox: the hit relies on an SVG displacement filter, tested in Chrome only.
