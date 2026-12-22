---
tracker_id: ""
key: ""
type: epic
title: "Daily Pixel"
parent: initiative-gameble
status: done
covers: [CAP-60, CAP-4, CAP-16, CAP-14]
after: []
assignee: ""
risk: medium
estimate: ""
estimate_basis: ""
---

# Daily Pixel

## Description

Every day every player gets the same puzzle: recognize a Légendaire or Épique game from its pixelated cover in five attempts. The cover sharpens only with the Paris clock. A correct answer earns a Pixel capsule whose odds reward knowing games well and answering early. The rules are in the spec's `daily-pixel.md`. The idea came from GitHub issue 62 (by skyoraa) and was hardened in `forge-daily-pixel.md`, which overrides the issue.

## Outcome

Players come back to the hub several times a day to look at the puzzle. The signal is the spec's Daily Pixel success reading: the number of daily players, the share who find the game, and the Légendaire backlog four weeks after the epic ships.

## Requirements

- R1 (CAP-60): one puzzle a day, the same for every player, starting at the daily reset (the UTC day of CAP-16).
  - It is drawn from a shuffled bag of the published season's Légendaire and Épique games.
  - Games of the Adult main theme are excluded.
  - No game repeats until the bag is empty.
  - Nothing is done by hand.
- R2 (CAP-60; constraint Images): the server renders the cover's pixelated steps and serves only the current one, under a neutral token.
  - Steps follow the Paris clock: most pixelated until 7:00, sharper every 2 hours, almost sharp at 21:00.
  - No Steam address, appid or card id reaches the page before the player's game ends.
- R3 (CAP-60): a player has five attempts, each a card picked from an autocomplete over the whole published catalog, Adult included.
  - No free text is accepted, and a game already tried is not offered again.
  - Progress is kept on the server.
  - A correct answer or a fifth miss ends the game and reveals the game and its cover.
- R4 (CAP-60, CAP-4, CAP-16): a correct answer grants one Pixel capsule of 3 cards drawn from the whole published pool.
  - It waits in the special reserve, with its own origin name, colour and look.
  - Its odds sit between the top table (no Commune; Peu commune 65 %, Rare 25 %, Épique 7 %, Légendaire 3 %) and the standard odds, following a hidden gauge:
    - the gauge holds at the top until 7:00 Paris;
    - it falls linearly to the floor at 21:00;
    - each miss lowers it by another quarter of the range.
  - The capsule is drawn at the odds in force at the correct answer. Five misses give nothing.
  - The top odds are a setting, and the How it works page publishes them.
- R5 (CAP-60): the hub shows one Daily Pixel panel, the whole panel a single link, in three states.
  - Not started: a small current image, "Jouer", the current Légendaire odds and the hour of the next step.
  - In progress: "Essai n/5" in place of "Jouer".
  - Finished: the squares, the score with the Paris time of the find, "Capsule Pixel gagnée" when the game was found, and a countdown.
- R6 (CAP-60): the puzzle opens in the wide modal over the hub on desktop and tablet, and on its own screen on a phone.
  - It shows the image, the hour and the time of the next step, and "Récompense actuelle" with the five odds. No gauge is drawn; an "i" tooltip explains the odds.
  - The digits roll whenever an odd changes.
  - On a miss:
    - the odds turn orange and roll down;
    - the modal shakes;
    - on a phone, the screen shakes and the phone vibrates (no vibration where the browser has none).
  - Reduced motion turns these effects off.
  - The end state shows the result, the game's name and cover, and the capsule with the Légendaire odds it was drawn at.
- R7 (CAP-60): a spoiler-free share text, and community numbers shown only after the player's own game ends. There is no leaderboard.
  - The share text holds the date, one coloured square per attempt, n/5 with the Paris time or a failure mark, and the link.
  - The community numbers count the players who found the game at 1 to 5 attempts, and those who failed.
- R8 (CAP-60, CAP-14): the author can read each day's figures: players, finders and failures. Attempts and Pixel capsules are in the player's data export, and an account deletion handles them.

## Done when

1. Over two consecutive days every player gets the same puzzle, with no hand intervention, and never an Adult game.
2. A player answers correctly before 7:00 on the first attempt and gets a Pixel capsule at the top odds in the special reserve. Another player misses five times and gets nothing.
3. Neither the page nor any image response carries the cover's Steam address, appid or card id before the player's game ends.
4. The hub panel, the desktop modal, the phone screen, the share text and the community numbers behave as `daily-pixel.md` says, in French and English.
5. Shipped to production in release 1.6.x.

## Boundaries

What this epic covers:
- the daily puzzle and its images;
- the attempts;
- the `pixel` pack kind and its grant;
- the hub panel, the puzzle screen, the share text and the community numbers;
- the author's daily figures.

What it does not cover:
- a capsule themed on the answer (later, `later-roadmap.md`);
- a leaderboard;
- an account-age rule;
- the player's local time;
- changes to any other pack's odds.

## References

- parent — _bmad-output/initiative-gameble/initiative-gameble.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-60, CAP-4, CAP-16, CAP-14
- spec — _bmad-output/initiative-gameble/spec-gameble/daily-pixel.md
- constraint — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, Constraints: Images, Before the market opens (published odds)
- economy — _bmad-output/initiative-gameble/spec-gameble/market-economy.md, Known limits (Pixel capsule)
- architecture — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-7, AD-17, AD-39, AD-76; entry 1 adds the Daily Pixel decisions
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md (Capsule origins) and EXPERIENCE.md, updated by entry 1
- mockups — https://claude.ai/artifact/4DsR9ELzvbfTbKoj61eKZx (Main: desktop modal; Phone: phone screen; Bridge: hub panel in three states), approved by the author on 2026-12-14
- source — _bmad-output/initiative-gameble/forge-daily-pixel/forge-daily-pixel.md (overrides https://github.com/theiereman/gameble/issues/62)

## Notes

- Decision (2026-12-14, author): release 1.6.x; the 1.5.0 placement of issue 62 (2026-10-30) no longer stands.
- Decision (2026-12-15, author): entry 4 no longer waits for the war pack kind (55.11), which supersedes the 2026-12-14 decision that it come after. The `pixel` kind extends the kind check, fortune columns and reserve lists as they stand, and 55.11 adds `war` beside it when it is built. The order only avoided two stories editing the same lists.
- Decision (2026-12-14): entry 1 (design and decisions) is kept, because builders need the settled colour and the architecture rulings, not only the mockups.
- Decision (2026-12-14):
  - The tracer bullet is entry 2: the reset job, the stored steps and the served current step.
  - Entry 4 runs alongside entries 2 and 3, and entry 9 alongside entries 6 to 8.
  - The squares are built once, in entry 7, and the hub panel (entry 8) reuses them.
- Source conflict: AD-17 bans stored image-derived data except the share preview image (AD-39), while CAP-60 stores the pixelated steps. The spec's Images constraint already allows this; entry 1 carries the architecture update.
- Open question: whether Steam's terms allow store art in a derived, stored image. The author checks this in entry 1, before release.
- Open question: the Pixel capsule's colour and emblem. The mockup's pink (#ff6ec7) is unconfirmed; entry 1 settles it.
- Unknown: the pool size per season (Légendaire plus Épique, Adult excluded) has not been measured on production. It sets how many days pass before a game repeats. Entry 2 waits on it.
- Unknown, settled by entry 1:
  - where the puzzle lives (the pixelating art code is private to Catalog);
  - 8 or 9 stored images;
  - where the top-odds setting lives;
  - how the capsule stores the odds it was drawn at, which the end state and bank healing need;
  - what happens to the bag when a new season is published.
- Decision (2026-12-15, author, entry 1): the puzzle lives in Game and its images in Catalog (AD-83); 9 image steps, not the mockup's 8 (AD-84); the top odds are a constant in code, lowered by a release (AD-85); each season has its own bag (AD-83); the Pixel capsule is mint green with a 2 × 2 checker (`DESIGN.md`, Capsule origins). The mockup's pink and its "netteté n/8" are superseded.
- Open before release (author): Steam's terms on stored derived art; the pool size on production; the grid sides tuned on real covers.
- Waits on epic 55: nothing any more. Story 55.11 must add `war` to lists that already hold `pixel`.
