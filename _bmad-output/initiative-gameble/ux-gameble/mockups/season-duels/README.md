# Season duels: style and animations

Mockups of the season duels screens, validated by the author on 2026-12-26. Nothing here is built yet.

- Style: https://claude.ai/artifact/D4oadVt8We1CdHPBGaVQuL
- Animations, playable: https://claude.ai/artifact/QniAif7Mace9Thqv7tqp54

| File | Screen |
| --- | --- |
| `Main`, `Combat` | The board, on the player's turn and while the cards strike |
| `Resultat` | End of the duel |
| `Cartes` | Cards and slots |
| `Hub`, `Editeur` | Duels screen and deck editor |
| `HubTel`, `EditeurTel`, `PlateauTel`, `ResultatTel` | The same on a phone |
| `Animations` | Placing, hit, destruction, points, end of the duel |

The files hold the source of the artifact's boards. Images are served by the artifacts, so open the links to see them.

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
