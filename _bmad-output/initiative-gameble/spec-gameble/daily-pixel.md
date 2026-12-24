# Daily Pixel (CAP-60)

These are the rules of the daily puzzle, taken from `../forge-daily-pixel/forge-daily-pixel.md` (hardened on 2026-12-14; it overrides GitHub issue 62) and from the mockups the author approved the same day (https://claude.ai/artifact/4DsR9ELzvbfTbKoj61eKZx).

## The puzzle

- There is one puzzle a day, the same for every player. A new one starts at the daily reset, the UTC day of the daily bonus (CAP-16).
- **Pool:** Légendaire and Épique cards of the published season.
  - Games whose main theme is Adult are excluded, because the puzzle shows its cover to every player whether they asked for it or not.
  - Games are drawn from a shuffled bag: no game repeats until the bag is empty.
  - Nothing is picked by hand, and nobody has to do anything for a day's puzzle to exist.
- **Image:**
  - Only the Paris clock (`Europe/Paris`, with daylight saving) makes the image clearer, so every player sees the same image at the same hour.
  - It stays at its most pixelated until 7:00, then gets clearer one step at a time until 21:00, when it is almost sharp.
  - After 21:00 the puzzle can still be played until the reset, at the floor odds.
  - A wrong answer never makes the image clearer.
- **Attempts:**
  - A player has five attempts.
  - An answer is a card picked from an autocomplete that searches the whole published catalog, every rarity and Adult included, so the list reveals nothing about the pool. Free text is not accepted.
  - A game already tried is not offered again.
  - A correct answer ends the player's game; so does a fifth wrong answer. Either way the game and its cover are revealed.
- **Progress** is kept on the server: a reload or a return later in the day resumes the game where the player left it.

## The reward

- A correct answer gives one **Pixel capsule** of 3 cards, drawn from the whole published pool. It goes to the special reserve (CAP-4), with its own origin name and colour.
- Five wrong answers give a Pixel capsule at the standard capsule's odds.
- **A hidden gauge sets the odds.**
  - It stays at the top until 7:00 Paris time, then slides linearly to the floor at 21:00.
  - Each wrong answer lowers it by another quarter of the range, so a correct fifth attempt is always at the floor.
- Each rarity's odds sit between two tables, according to the gauge:
  - at the top, no Commune and about 3 % Légendaire;
  - at the floor, the standard capsule's odds (`catalog-and-rarity.md`).
- The top odds are a setting. The Légendaire backlog indicator tells when to lower them (`market-economy.md`).
- The capsule is drawn with the odds in force at the moment of the correct answer.

| Moment | Gauge |
|---|---|
| Before 7:00, 1st attempt | top |
| 7:00, 3rd attempt | 50 % |
| 14:00, 1st attempt | 50 % |
| 14:00, 2nd attempt | 25 % |
| 21:00 or later, or 5th attempt | floor (standard capsule) |

## Leaks and cheating

- Answers will spread between players (Discord, private messages, alt accounts). This is accepted and watched, as with the duel capsule (CAP-42). There is no account-age rule.
- **The cover's address must never reach the page before the player's game ends.**
  - The server renders one pixelated image per sharpness step, in a job at the reset, and stores it (an exception to the Images constraint).
  - The server serves only the current step, under a neutral token for the puzzle.
  - No Steam address, appid or card id reaches the page until the player's game ends.

## Screens

- **Entry point:** a Daily Pixel panel on the hub (the Passerelle), and nowhere else. The whole panel is one link, a `hub-linked` panel whose title ends with the chevron.
  - **Not started:** a small pixelated image of the current step, "Jouer", the current Légendaire odds and the hour of the next step.
  - **In progress:** the same layout, with "Essai n/5" instead of "Jouer".
  - **Finished:** the result squares, the score with the Paris time of the correct answer, "Capsule Pixel gagnée" when the player found the game, on the same line as the squares with no mention of the special capsules, and a countdown to the next puzzle (author, 2026-12-23).
- **Desktop and tablet:** the puzzle opens in the app's wide `.modal` over the hub.
- **Phone:** the puzzle has a screen of its own.
- **While playing:**
  - the image, the hour and the time of the next step;
  - **Récompense actuelle**, with the five odds;
  - the answer field and the five attempts.
- **The gauge is never drawn.** Neither a bar nor a percentage shows it: the five odds are the only sign of it.
  - Their explanation sits in an "i" tooltip (`[data-tip]`): the odds hold until 7:00, fall until 21:00 and fall again with each wrong answer.
  - When an odd changes, its digits roll like a counter.
- **A wrong answer:**
  - the odds turn orange and their digits roll down;
  - the modal shakes;
  - on a phone, the screen shakes and the phone vibrates;
  - reduced motion turns off the roll and the shake.
- **When the player's game ends:**
  - the result, the game's name and the revealed cover;
  - the Pixel capsule, with the Légendaire odds it was drawn at;
  - the share block;
  - the community's numbers.
- **Share:**
  - The text holds the date, one coloured square per attempt, the score (n/5 and the Paris time of the correct answer, or a failure mark) and the puzzle's link.
  - It never names or shows the game, the cover or the capsule.
- **Community numbers:** shown only once the player's own game has ended. They count the players who found the game at 1, 2, 3, 4 or 5 attempts, and those who failed. There is no leaderboard.

## Rejected

- **A themed capsule** drawn from the answer's main theme, as issue 62 proposed: dropped for now to keep the draw simple. It may come later.
- **Adult answers and Adult capsules.**
- **A wrong answer making the image clearer:** the clock alone does it, so that players come back during the day.
- **The player's local time:** a player in a zone far to the west would get a puzzle Paris has already solved, so waiting would cost nothing.
- **5 % Légendaire at the top:** five times the daily bonus makes a leaked answer worth too much.
- **An account-age rule for the top odds.**
- **Pixelating the cover in the browser:** the cover's address would give the answer away.
- **A gauge bar or percentage on screen.**
- **A Play button inside the hub panel.**
