# Squads and squad wars

Referenced by CAP-55, CAP-56, CAP-58. Source: `../forge-social-1-5/forge-social-1-5.md` (author, 2026-12-02).

## Squads

- A squad is a targeted action group inside the Brotherhood, not a rival faction. At most 5 members; a player belongs to one squad at most.
- **Public:** anyone joins in one click while a seat is free; the leader removes after the fact. **Private:** joined only on the leader's invitation. A leader who wants to screen arrivals makes the squad private.
- **Leader (Chef d'escouade):** the founder. Only the leader removes a member; the leader can hand the role over. The title shows only in the squad interface, never beside or instead of the CAP-22 post, and the Brotherhood never addresses a player by it.
- A private-profile player cannot join; going private leaves the squad (they can neither duel nor trade, CAP-8).
- **Squadmates are friends:** while in the same squad, members count as friends of each other wherever friendship gates an action (visibility, trades, duels, trade suggestions, online status), with no friend request and no friendship record. The friends tab lists them in their own section. When one leaves or is removed, open trades and pending challenges only the squad allowed are cancelled and reserved copies freed, as going private does; a duel in progress finishes.
- A friends-only player joins public and private squads like anyone. The opposing squad and the directory see only their username, crest and war counters, with no profile link.
- **Name:** free text, reportable like a username. Checked through the Claude API when set: a suspicious name is hidden until staff confirm or dismiss it; if the check fails, the name stays visible and is queued for staff (CAP-58).
- **Crest:** composed by the leader from supplied pieces: shield shape, pattern, two palette colours, one pixel icon from the game's pixel-art set. No image upload. Shown small beside the username (profile, feed, war) and large on the squad page with the squad's record (Palmarès: wars won).
- Members see per-member war stats (each front's counter per member) so the squad can spot idle members.

## Wars

- Every Monday 00:00 UTC the Brotherhood pairs squads two by two for a week. A squad cannot refuse; a war has no stake.
- Paired only with at least 2 active members (a bonus claimed in the last 30 days; banned, deleted and bot accounts excluded, as in `brotherhood-titles.md`). A squad without an opponent skips the week. Unpaired squads keep their name, crest and record.
- **Roster:** frozen at pairing. Only those members count and receive the reward. A member who joins mid-week plays the next war; a member removed or leaving mid-war loses that war's reward.
- **Fronts:** each a raw counter compared with the opponent's; no averages or ratios. The squad winning most fronts wins the war.

| Front | Counter |
|---|---|
| Duels | Duels won against a member of the opposing squad |
| Capsules | Standard capsules opened; special capsules never count |
| Marché | Sales revenue: the gross final price of every card the member sold on the market during the war, before the commission (author, 2026-12-17). A sale to a member of the seller's own war roster, or to an account tied to the seller, counts for nothing |

- **Tiebreak:** a war always has a winner; a tie is broken by standard capsules opened, then sales revenue.
- **War duels:** during the war, members of the two opposing squads may challenge each other without being friends. Rules are `duel-rules.md`'s otherwise. An unanswered challenge starts no duel and counts nothing; a duel lost by absence counts. A war duel counts only if it ends before the war ends; the game warns when a challenge is sent too late to finish in time. A war duel between non-friends carries no stake.
- **Reward:** one war capsule in the special reserve (CAP-4), 3 cards at the weekly goal reward's odds, at least one Épique or better (author, 2026-12-02) for every member of the winning squad's roster, active or not. The losing squad gets nothing.

## Words

Interface: Escouade / Squad, Guerre / War, Chef d'escouade / Squad leader, Fronts (Duels, Capsules, Marché), Palmarès / Record. Corporate jargon only in the Direction's voice (`brotherhood-tone.md`); no Direction copy for pairing or victory is approved yet.

## Rejected

- Unbounded squads on raw totals (the biggest snowballs); per-member averages (abstract).
- A league of all squads; squad-to-squad challenges (a strong squad would refuse forever).
- A trades front (a trade counts equally for both sides); market action counts (free to inflate); market purchases (too little volume).
- Market fees paid (listing stamp and sale commission) as the Marché counter: replaced by sales revenue (author, 2026-12-17).
- Counting special capsules (an unbounded reserve rewards hoarding); drawn wars.
- Rewards only for contributors; applications to public squads; uploaded crest images; Guilde and Clan as interface words.

## Accepted risk

- At about 33 members, squads of 5 give six or seven at most; whether enough form to pair each week is untested and read through the success signal (author, 2026-12-02).

## Confirmed by the author (2026-12-02)

- A war always has a winner; a war level on fronts, capsules and sales revenue goes to the older squad, a case the author does not expect.
- Squadmates see each other's wealth and holdings as friends do.
- A leader invites only their own friends; a removed player returns only through a new invitation.
- A removed member's figures still count for their side, who loses the capsule; a deleted account's figures leave with it.
- The war capsule holds 3 cards at the weekly goal reward's odds with at least one Épique or better; a member who left before settlement gets none.
- Pairing is a seeded shuffle that avoids last week's opponent; an odd squad sits out.
- First settings: no cooldown between squad changes (author, 2026-12-17), 3 renames a day, 10 pending invitations, 500 messages per trade thread, 15 min before a pending name check counts as unchecked.
- Built after the duel beta and the job titles' service measures.

## Later

- Squad discussions and a squad's shared goal, built on the trade thread (CAP-57).
- Rare crest pieces for squads with many wins.
