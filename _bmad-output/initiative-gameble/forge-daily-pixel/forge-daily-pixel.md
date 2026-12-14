# Daily Pixel — forged idea

Source: GitHub issue 62 (player idea). Hardened 2026-12-14. Where this file and the issue disagree, this file wins.

## Decisions

- **One puzzle a day, the same for everyone**, new at the daily reset (the UTC day of the daily bonus).
- **Pool:** Légendaire and Épique cards of the published season, drawn from a shuffled bag with no repeat until it runs out. Games whose main theme is Adult are excluded. No hand-kept list, no daily intervention.
- **Only the clock clears the image.** Everyone sees the same image at the same hour. It stays at its most pixelated until 7:00 Paris time, then clears step by step until 21:00, when it is almost sharp. After that it can still be played at the floor until the reset.
- **One gauge, never drawn:** the player sees only the capsule's five odds, and they change as the clock runs and at each miss (author, 2026-12-14 mockup review). The gauge:
  - It holds at the top until 7:00 Paris and slides linearly to the floor at 21:00.
  - Each wrong answer drops it a further quarter of the range, so the 5th attempt is always the floor.
- **Reward: one Pixel capsule of 3 cards** for a correct answer, drawn from the whole published pool.
  - Odds follow the gauge: from about 3% Légendaire with no Commune at the top, down to standard capsule odds at the floor.
  - The top is a tunable setting.
  - The capsule joins the existing special reserve with its own look.
  - Five misses give nothing.
- **Answers:**
  - Picked from an autocomplete over the whole published catalog, every rarity and Adult included, so it says nothing about the pool.
  - No free text.
  - A game already tried is no longer offered.
- **Anti-cheat:**
  - The server generates one pixelated image per step in a job at the reset, and serves only the current step under a neutral puzzle token.
  - No Steam address, appid or card id reaches the page before the player's game ends.
- **Leaks between players are accepted and watched**, as for the duel capsule: the Légendaire backlog indicator says when to lower the top.
- **Share:** the date, coloured squares, attempts and the Paris time of the find. Nothing about the game, cover or capsule.
- **Community stats** appear after one's own game: how many found it at 1 to 5 attempts, and how many failed. No leaderboard.
- **The puzzle opens in a modal over the hub**, the app's `.modal` dialog in its wide size, on desktop and tablet; a phone keeps a screen of its own. A wrong answer shakes the modal (the screen on a phone, which also vibrates) and rolls the odds digits down (author, 2026-12-14 mockup review).
- **Bridge panel** (the only entry point):
  - Available: shows the current gauge.
  - In progress: shows the gauge and the attempts left.
  - Done: shows the result and a countdown to the reset.
- **Progress** is kept server-side and survives a reload.

## Rejected

- **Themed capsule** (the issue's main-theme collection): dropped for now to keep the draw simple. It may come back later.
- **Adult answers and Adult capsules:** a puzzle shows its cover to everyone unasked.
- **A wrong answer clears the image** (the issue's mechanic): only the clock does, so that players come back during the day.
- **Per-player local time:** a player set far west would play a puzzle Paris has already solved, so waiting would cost nothing.
- **5% Légendaire at the top:** 5 times the daily bonus would make a leaked answer too valuable.
- **Account-age gate on the top odds:** a rule players would not understand, for a risk nobody has measured.
- **Pixelating in the browser:** the original cover's address gives the answer away.

## Watch

- This is a third free 3-card capsule a day, after the daily bonus and the duel capsule. Its effect on the Légendaire backlog was not simulated.
- The pool size of Légendaire + Épique per season is not checked on production. Assumed about 120 Légendaires plus several hundred Épiques.
- Pixelation steps and the exact top odds are left to visual testing and balancing.
