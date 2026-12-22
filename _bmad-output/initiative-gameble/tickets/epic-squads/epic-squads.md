---
tracker_id: ""
key: ""
type: epic
title: "Squads of five inside the Brotherhood"
parent: initiative-gameble
status: done
covers: ["CAP-55", "CAP-8", "CAP-10", "CAP-11", "CAP-14", "CAP-15", "CAP-13"]
after: []
assignee: ""
risk: high
estimate: ""
estimate_basis: ""
---

# Squads of five inside the Brotherhood

## Description

Players band together in squads of at most five, public or private, with a leader, a name Claude screens and a crest composed from supplied pieces. Squadmates count as friends of each other wherever friendship gates an action, through one read concept, with no friendship row. The squad page, the directory, the crest builder and the Amis squad section are the screens.

## Outcome

For the players: a small group with a name and a face, who can trade and duel without adding each other. For the author: a place to stand the weekly wars on, and a name that cannot reach other players while a suspicious one waits for a decision.

## Requirements

- R1 — One read concept, `Game::Connections`, answers whether two players may treat each other as friends (a friendship row or the same squad); every friendship gate and list asks it, `Game::FriendshipBetween` stays the row test of the friendship itself, and a CI script refuses any other direct read of friendships. (CAP-55, CAP-8, CAP-10, CAP-11; AD-71)
- R2 — A player founds or joins a squad of at most 5 and belongs to one at most; a public squad is joined in one click while a seat is free; the founder is the leader, who alone removes a member and can hand the role over; the leader title shows only in the squad interface; a member who leaves, is removed or goes private leaves at once. (CAP-55; squad-wars.md, Squads; AD-72)
- R3 — A private squad is joined only on the leader's invitation (the leader's own friends, 10 pending at most, 7 days), a removed player returns only through a new invitation, and a private-profile player cannot join. (CAP-55, CAP-8; AD-72)
- R4 — Squadmates see each other as friends (visibility, trades, duels' gate, trade suggestions, online status) with no friend request; the Amis screen lists them in their own section; when one leaves, is removed, goes private, is banned or deletes the account, the open trades and pending challenges only the squad allowed are cancelled and reserved copies freed, and a duel in progress finishes. (CAP-55, CAP-11, CAP-8; AD-71)
- R5 — The leader composes a crest from six shapes, six patterns, a palette of two colours and one of eight pixel icons, with no upload; the crest shows small beside members' usernames on the profile and in the feed and large on the squad page; the directory lists public squads, free seats first. (CAP-55; squad-wars.md, Squads; AD-72)
- R6 — A squad name is free text of 3 to 24 characters, unique game-wide ignoring case and look-alikes, at most 3 renames a day; Claude screens it after commit; a suspicious name is hidden from everyone but the leader until staff decide, and a failed check leaves the name visible and queued. (CAP-55, CAP-58; AD-77)
- R7 — Players report a squad name as they report a username; a report names its subject, set by the server, and the old one-report-per-pair index gives way to per-subject ones. (CAP-15, CAP-55; AD-81)
- R8 — The squad, its invitations and the reports a player filed are in the data export and leave with the account (the war roster rows are epic-squad-wars'), and squad lines (invitation, removed, name hidden) reach the bell. (CAP-14, CAP-13; AD-72)

## Done when

1. A player founds a public squad, a friend and a stranger join it, and any of them wearing the squad can trade with and see the others as friends with no friend request; leaving cancels what only the squad allowed and frees the reserved copies.
2. A private squad refuses a join and admits an invited friend; a removed player cannot return without a new invitation; a private-profile player cannot join, and going private leaves.
3. The leader draws a crest in the builder and it shows beside members' usernames on a profile and in the feed; the directory lists public squads with free seats first.
4. A name Claude flags is hidden from other players, a failed check leaves it visible, and a report of a squad name reaches staff with the name as reported, on the back-office report page that reads the subject columns (entry 8); a flagged name is decided in the staff queue of epic-trade-threads-and-the-staff-queue.
5. `script/check_friendship_references` passes and fails when a file reads friendships directly; the export and an account deletion handle squads.

## Boundaries

Squads, their screens, connections, the crest, the name check and the report subject. Not the wars, the war capsule or war duels (epic-squad-wars), not the trade thread or the staff queue (epic-trade-threads-and-the-staff-queue), and no squad discussions or shared goal. English copy waits on the author where marked.

## References

- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-55
- spec — _bmad-output/initiative-gameble/spec-gameble/squad-wars.md, Squads
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, Escouade et guerre; Flows 18 and 19
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, Escouade et guerre
- design — _bmad-output/initiative-gameble/ux-gameble/mockups/key-social-variants.html
- constraint — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-71, AD-72, AD-77, AD-81
- constraint — docs/design-system.md

## Notes

- Decision: three epics for release 1.5 social, in this order: squads, squad wars, trade threads with the staff queue (2026-12-02, slicing).
- Decision: the epic waits on the duel beta's challenge operations and stakes (epics 50, 51, 52): `Departure` cancels pending challenges and releases stakes through their steps, and the duel gates ask `Connections` (AD-71, AD-80).
- Decision: the tracer bullet is entry 1 (`Connections` behind every gate, no behaviour change), entry 2 (squads exist: the tables and operations) then entry 11 (the squad page, the founding sheet, the Annuaire shell); entry 3 (squadmates are friends) and entry 12 (what ends when a member parts) follow, then entries 4, 5, 6, 7 and 14 are lanes beside each other.
- Decision: the report-subject migration (entry 8) drops the old unique reports index as its last expand step, before any squad-name report exists, and its second migration validates the `subject_kind` check after the deploy (AD-80).
- Decision: epics squads, squad wars and trade threads ship as one release 1.5 social cut after epic-trade-threads-and-the-staff-queue, whose release entry assembles it; a hidden name has no staff way out before that epic's staff queue, so entry 7 never reaches production alone. Done when 4 is checked through the back-office report page (entry 8) and the flagged-name decision through the staff queue (2026-12-02).
- Decision: entry 2 owns the squad fixtures, entry 4 the `BellItems` and `MarkBellRead` change, entry 9 the `ExportOf` and `ReleasePlayer` change; later entries in any epic wait on their owner and add a step of their own.
- Decision: the entry that builds the squad page (11) proposes the `docs/design-system.md` row for tabs as links with `aria-current` (the row names `aria-selected`); no author gate (2026-12-02).
- Decision: the squad page, the founding sheet and the Annuaire are built to `docs/design-system.md` for 320 px and 200 %-text states and checked by a system test; every action an entry adds has a Pundit policy and a test that a non-permitted player is refused; every new failure code has `errors.<domain>.<code>` in `en.yml` and `fr.yml` by hand.
- Open question: the privacy notice's Anthropic entry, in English and French, and its deletion text (entry 13, hitl); the name check does not wait on it, the release entry does.
- Open question: the eight pixel icons of the crest and the six shapes and patterns are drawn by the build from the pixel-art set (entry 11); the author approves them (entry 5).
- Decision: confirmed by the author on 2026-12-02: a leader invites only their own friends; squadmates see each other's wealth and holdings as friends do (architecture Deferred).
- Decision (2026-12-08): the lanes duel replaces the shooting duel and ships first, as release 1.5.0 (change-lanes-duel, decision 17; AD-80, AD-82). The epic's `after` on epic 50 in the initiative's breakdown now reads "the duel in force" where it read "the version-2 duel": the challenge operations this epic's gates ask are those of the duel being played when it is built. `LaunchDuel` and `WithdrawChallenge`, which no release ever had (AD-54, amended 2026-12-08), leave the `after` lines; the entries that still name them, a launch step or the seum are reread when the epic is incepted again.
- Open question (2026-12-08, for the author): epic 50 does not deliver the duel in force, and no `after` leads from this epic to epics 57 to 60, though AD-80 has the social release built after the lanes duel's switch. An `after` on epic 60 (the release of the lanes duel, 60.11) pinned by entry 1 would say so; it is not added here because entry 1 already has its story file, whose `after` must change with it.
