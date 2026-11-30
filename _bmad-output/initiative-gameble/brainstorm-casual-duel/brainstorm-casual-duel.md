---
title: Casual duel redesign — intent
date: 2026-11-30
status: ready for bmad-forge-idea, then bmad-spec
source: _bmad-output/initiative-gameble/brainstorm-casual-duel/.memlog.md
---

# Casual duel redesign — intent

## Why

- The alpha duel (12-card decks, 10 rounds, five percentile stats with two directions, hidden calls) shipped 2026-11-25 and is too complex. Even the author has no wish to play it.
- Building a deck is abstract: nobody knows which stats to aim for or what makes a good deck.
- In a duel, even the author cannot tell whose turn it is, which cards are whose, or what a stat means. The screen feels "pro gamer", but most players are collectors.
- A call rarely matters: the caller usually holds the better card, so a round feels decided before it is played, and players end up calling almost at random.
- **Persona Camille** opens gameble for the dopamine of a Légendaire and to pass the time instead of TikTok. She has no wish to engage further and no interest in lore. The duel must be almost as instinctive as opening a capsule, with about the depth of the market: visual, few actions, minimal friction to start, never a dashboard of stats.
- A loss must feel deserved, never pure luck. Every outcome keeps its juice. References: Clash Royale (deep yet easy in portrait), Balatro (feel and dopamine, toned down), Fallout's VATS (shown odds), XCOM (a known lethal shot makes the roll tense).

## Direction

**One duel game, one ruleset, three doors:**

1. **Friends / couch.** Two phones in the same room start at once (code or QR, no friend search), with a one-tap rematch using the same loadouts.
2. **Trade duel.** Stakes accepted by both players. This covers "quitte ou double" on a trade proposal (the receiver presses DUEL: a win takes the proposer's side for nothing, a loss gives away their own side) and staked challenges between friends. A **seum gauge per friendship** builds up across duels as a player loses to the same friend, and is spent at a chosen moment for better odds.
3. **Ranked ladder.** Same rules. The ladder rewards the long run, so skill shows over a season while a single duel keeps its surprise. The meta emerges from players only; the game never steers it with designed season themes.

The duel stops being a main pillar of the game. It becomes the friendly way to settle a disagreement over cards that two friends both want, and it gives a collection the stake it lacks today: once owned, a Légendaire is currently safe for good.

## Core rules (decided)

- **Loadout of 8 cards, hand of 4**, refilled after each card played. A card played is never reused, so timing is the skill.
- **Bounded duel:** if neither player reaches 0 life by the time both have played all 8 cards, the player with more life wins. **A KO must be the normal ending**; only a very poor player should fail to finish the opponent.
- **Two numbers per card, attack and defence**, derived from the card's Steam data. They must make sense to a player: a famous game reads as strong. The lead being explored: attack from popularity, defence from rating.
- A player attacks an opposing card on the board. **Overflow:** attack in excess of the target's defence hits the opponent's life.
- **Each target shows its hit chance and its fixed damage** before the shot (e.g. "Touche 35 % · 9 dégâts · K.-O."). **The hit roll is the only source of chance** in a duel.
- The chance and the damage have distinct shapes so they are never confused: the chance on a crosshair over the target, the damage as "−9" in the colour of the opposing life bar, and a K.-O. badge when the shot is lethal.
- **Life bars** replace the round score.
- **3 minutes at most** per duel.
- **Miracles stay possible:** odds are not bounded, so a 1 % shot can land and one-shot from full life.
- **Good players reduce chance through their choices:** card order, which card to sacrifice as a defender, saving the strong card for a low-defence target, and lining up likely shots. A good player takes 75 % shots where a poor one takes 40 %.
- Variance falls with length: life and damage are tuned so a duel holds about 6 to 8 shots.
- No gauge inside a duel for now. The comeback gauge is out.

## Loadouts (decided)

- **Default loadouts are filled from the player's own collection** and refreshed as it grows (for example "Les stars" for attack, "Les cultes" for defence, "L'équilibré"). A player starts a duel with zero setup.
- Customising works **one swap at a time on a default loadout**, never through an empty editor.
- **Strong cards cost more:** the cost follows attack and defence.
- No random deck draw, so a player who learns the game is set apart from one who plays at random.

## Screen and staging (decided)

- **Portrait, one hand**, with one or two controls (like chess.com). Drag-to-play is optional if another gesture gives the same juice.
- **The resting screen shows only the two life bars and the cards face to face.** The active side lights up and the other dims, so no turn label is needed. Numbers appear only once a card and a target are touched.
- **Impact staging:**
  - a short vibration and slow motion before the reveal;
  - the sound cuts just before impact;
  - CRT glitches at impact, as in the capsule opening;
  - the percentage spins like a roulette before landing;
  - a miss has its own dull thud and the card bounces back, never silence;
  - scoring escalates on screen, but less than in Balatro.
- **Last stand at 1 life:** red edge, heartbeat haptic, the music drops.
- **Reputation:** long shots that land (under 30 %) feed Le Chattomètre. The profile shows the duel record, "Plus beau coup" (the lowest-odds finishing hit) and the best comeback ("Victoire à 1 PV").

## Stakes and guards (decided)

- **This reverses the current spec constraint that nothing changes hands in a duel.** It also reverses the exclusion of card stakes from battle modes. Duels still mint no PiCoin.
- **Stakes are of equal rarity:** a Commune never fishes for a Légendaire. Both staked cards sit side by side as the visible pot. A staked card is locked for the duel, and the winner's new card arrives with the capsule-opening burst.
- **Both players must accept explicitly.** Refusal is free and silent.
- **Refusal is the protection.** There is no daily cap on staked duels and no cooldown.
- **Alt accounts:** accounts that the back-office ties together cannot stake against each other.
- **Protected cards:** a player marks favourite cards as never stakeable.
- **Before accepting, both players see each loadout's strength side by side**, so nobody stakes blind.

## Rejected

- Five percentile stats with two directions, and hidden calls: too much information, and choices end up random.
- Genre abilities (one ability per genre): too deep, and they lose the shown-odds feel.
- Hidden damage, or a cold-to-hot glow instead of a figure: superseded by shown chance and fixed, shown damage.
- "I cut, you choose" (the defender picks which of two cards attacks): too convoluted.
- Random deck draw.
- Odds bounded between 10 % and 90 %, a cap of half the life bar per hit, hidden streak smoothing: miracles are kept.
- A daily cap or cooldown on staked duels.
- A designed season meta.
- Separate casual and ranked rules.
- A head start for the loser on a rematch: unfair.
- A winner who imposes a trade, or any duel the other player cannot refuse.
- Stat trivia (it would go round in circles), and "defeat as discovery" (losing to a strong card does not make a casual player want it).
- Pure-luck or one-a-day formats (War, Wordle).

## Parked

- **Comeback gauge** (fills on a lost round, unlocks one reversal): only if the duel turns out too simple.
- **Flash duel** ("Duel éclair"): one card each, one shot, about 10 seconds, with an optional reflex boost for very fast picks.
- Arenas and the "coup de théâtre" reversal, and full-screen nostalgia art before a round: not carried into the chosen model.

## Open questions for the forge

- **Energy gauge:** should one exist, with cards costing energy by rarity and energy refilling each turn? It is still open, and it may be redundant with single-use cards.
- **The damage and chance formula:** how attack against defence produces the hit chance and the fixed damage, how overflow fits in, and how to map Steam data to attack and defence so the numbers make sense.
- **Loadout budget:** whether a loadout has a point budget, its size, and how card cost is computed.
- **Tuning life against damage by simulation** (as done on 2026-11-14), so a loadout's expected damage sits well above the opponent's life (around 1.5x), the KO is the normal ending, and a duel fits 6 to 8 shots and 3 minutes.
- **Seum gauge:** how strong it is. The author finds a full reversal overpowered; one lead is a small boost to one shot.
- **The legal angle of stakes:** cards changing hands on a chance outcome.
- **Where duels live in navigation:** stay in the tab bar or move into ÉCHANGES; and how much the deck editor still matters once default loadouts exist.
- **The rewrite of the current duel capabilities** in the spec, and the fate of the uncommitted spec and UX work for the deferred-duels beta: asynchronous duels between friends, the duel capsule reward, duel achievements and the duel record. That work was written for the old rules.
