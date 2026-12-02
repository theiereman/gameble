---
title: Social for release 1.5 — forged idea
date: 2026-12-02
status: hardened, input for bmad-spec
source: .memlog.md in this folder
---

# Social 1.5 — forged idea

Reverses two out-of-scope lines of the spec: guilds (now squads) and free-text messages between players (now trade threads only).

## Squads

- A squad is a targeted action group inside the Brotherhood, not a rival faction. At most 5 members; one squad per player.
- Public (joined freely in one click while a seat is free) or private (joined only on the leader's invitation).
- The founder is the single leader (Chef d'escouade): only they remove a member; they can hand the role over. This is the roadmap's "dedicated status within the Brotherhood". The title shows like a job title; the Brotherhood never addresses a player by it.
- A private-profile player cannot join, and going private leaves the squad (they can neither duel nor trade).
- Identity: a free name and a crest composed from supplied pieces (shield, pattern, two palette colours, a pixel icon from `script/pixel_art`), chosen by the leader, no upload. Small beside the username (profile, feed, war), large on the squad page with its record (Palmarès).
- Members see per-member war stats so the squad can spot and remove idle members.

## Wars

- Every Monday the Brotherhood pairs squads automatically, two by two, for a week. A squad cannot refuse; there is no stake.
- Paired only with at least 2 active members (a bonus claimed in the last 30 days). Others skip the week and keep name, crest and record. A leftover squad skips the week.
- The roster is frozen at Monday's pairing: only those members count and receive the reward; a member who joins mid-week plays the next war; a member removed or leaving mid-war loses that war's reward.
- Won front by front, each front a raw counter compared with the opponent's; no averages or ratios. The squad winning most fronts wins.
  - **Duels:** duels won against the opposing squad. During the war, opposing members may duel without being friends. An unanswered challenge starts no duel and counts nothing. A war duel counts only if it ends before the war ends; the game warns when a challenge is sent too late.
  - **Capsules:** standard capsules opened (capped and time-refilled, so they cannot be hoarded). Special capsules do not count.
  - **Marché:** PiCoins paid to the Brotherhood in market fees (listing stamp and sale commission). Cannot be faked for free, destroys PiCoins. Rich squads winning it is accepted.
- A war always has a winner: a tie is broken by standard capsules opened, then market fees paid.
- Reward: one war capsule (special reserve) for every member of the winning squad, active or not. The loser gets nothing.

## Moderation

- Squad names are reportable like usernames.
- Every squad name is checked through the Claude API (the `anthropic` gem already serves back-office release notes). A suspicious name is hidden until the author confirms or dismisses the flag. If the check fails, the name stays visible and is queued for review.
- One staff indicator in the in-game top bar gathers every queue awaiting a human decision (squad names, username and profile reports, trade message reports). Names are confirmed or dismissed from the list; the rest opens the right back-office page.
- The legal page names Anthropic as a processor.

## Trade threads

- A free-text thread attached to a trade, written at any time without changing the cards; trades between friends only, as today.
- Moderation is the existing manual player report; a report made from a message carries it. No Claude check.
- Writable while the trade is open, readable and closed once it ends. Live through Turbo Streams broadcast by a job, unread through the bell, rate-limited, exported and erased with the account.
- The foundation for later chats.

## Words

- Interface: Escouade, Guerre, Chef d'escouade, Fronts (Duels, Capsules, Marché), Palmarès. Corporate jargon only in the Direction's voice; no Direction copy is approved yet.

## Rejected

- Raw totals with unbounded squads (biggest squad snowballs); per-member averages (abstract).
- A league of all squads; squad-to-squad challenges (a strong squad refuses forever).
- A trades front (a trade counts equally for both sides); market action counts (free to inflate); market purchases (too little volume).
- The game playing an absent player's war duel; drawn wars.
- Counting special capsules (hoarding).
- Reward only for contributors (squads police their own); applications to public squads.
- Image uploads for crests; Guilde and Clan as interface words.
- Preset trade messages; a note per proposal.

## Outside this forge

- Duels change for all players: the game never plays for a player; a missed move deadline in a started duel is a loss (`duel-rules.md`).

## Open

- Squad discussions and the squad's shared goal: set aside.
- Later: rare crest pieces for squads with many wins.
- At about 33 members, squads of 5 give at most 6 or 7 squads; whether enough form to pair each week is untested.
