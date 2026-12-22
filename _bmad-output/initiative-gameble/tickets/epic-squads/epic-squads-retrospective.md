---
epic: epic-squads
date: 2026-12-22
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Squads of five inside the Brotherhood

## Epic summary

- Epic file: [epic-squads.md](epic-squads.md), with Requirements R1 to R8 and five `Done when` criteria (criteria declared).
- Fourteen entries (`tickets/tickets.toml`), every plan `status: done`; in production since v1.7.1 (2026-12-21).
- Evidence read: epic file, `tickets.toml`, the plans, `deferred-work.md`, "Settled on 2026-12-22" in `pending-approvals.md`, the current code and selected commits. No tests, server or `tickets.py` run; no `bmad-review` pass; the slicing review of 2026-12-02 was not re-read.
- "Met" below means the code does it on reading; no behaviour was observed.

## Done when

1. **Met.** Join, connections and departure are in code (`join_squad.rb`, `queries/game/connections.rb`, `departure.rb`, which ends challenges and open trades no connection still allows).
2. **Met.** `JoinSquad` refuses `:squad_private` and `:removed_from_squad`, `InviteToSquad` clears the exclusion, `lock_open_player` refuses a private profile, and `handlers/visibility_changed.rb` removes a player who goes private.
3. **Met, one change on the profile.** Feed, rankings and Amis show crests; the directory sorts full squads last (`queries/game/squads/directory.rb`). The profile shows the crest in its ESCOUADE panel, not beside the username (`cb367fa29`).
4. **Not met as written.** A failed check no longer leaves the name visible: `unchecked` and `pending` are hidden (`models/game/squads.rb:11`, commit `7ec0d443c`). The flagged, reported and staff-decided parts are in code.
5. **Met.** `script/check_friendship_references` exits 0 on this tree and runs in `config/ci.rb:23` and the CI workflow (the planted-offender failure was not re-run); export and deletion handle squads (`export_of.rb`, `drop_friends_and_trades.rb`).

## Findings

### Open: bug or risk in code

1. **A refused name cannot be replaced, yet the leader is told to replace it.** After staff confirm a flag, the squad page says "This name was refused. Choose another." with a Rename button (`views/squads/_shell.html.erb:54-58`, `en.yml` `squads.name_notice`) and the bell says "choose another", but `RenameSquad` answers `:squad_name_hidden`, "It cannot be renamed." (`rename_squad.rb:25`). The leader is stuck unless staff dismiss the flag, which restores the refused name, or the squad dissolves. The refusal is deliberate (test "a name staff confirmed hidden cannot be renamed away from review", `f37543950`); it contradicts the copy, the UX copy deck and AD-77 ("any state to `pending` (a rename)").

### Open: author decisions

2. **Hidden until checked.** Spec CAP-55, AD-77, R6 and Done when 4 still say a failed check leaves the name visible. With the screening service down, every new or renamed name shows as the placeholder to non-leaders until a retry (20 per hourly run) or a staff decision. Keep the code and reconcile the documents, or revert.
3. **Unconfirmed copy and layout.** `EXPERIENCE.md` still tags `[ASSUMPTION]` on the squad name check, the squad bell lines, the staff queue wording and the Amis squad section layout. None is in the 2026-12-22 settlements.
4. **Crest pieces are provisional.** Approved on 2026-12-17 "while another version is being designed" (`DESIGN.md`, Crest).
5. **Profile crest.** `DESIGN.md` and `EXPERIENCE.md` still describe a crest beside the username on the public profile; `cb367fa29` removed that line.

### Open: nice to have

6. **Leave confirmation.** The crest editor's prompt still reads Confirm / Cancel with no focus set on the safe button, instead of QUITTER / RESTER (`views/shell/_confirm_dialog.html.erb:14-15`, `lib/confirm_dialog.ts:10`; `deferred-work.md:375`). Shared with the deck editor.

### Fixed or settled since the plans were written

- Entry 1: `Connections.scope` and `since` read friends only; both now include squadmates (`connections.rb`).
- Entry 2: rate limits (`throttle_player` on each squad controller), `Departure` on leave and `:removed_from_squad` are built.
- Entry 4: the `name_hidden` notice is written (`handlers/squad_name_notices.rb`); invitations and removals have controllers and screens; the war bell lines exist (`squad_notices.rb`).
- Entry 9: war rosters and messages are in the export (`export_of.rb`, `squad_wars`, `messages`).
- Entry 5: the back-stop and Turbo cache findings were patched in that ticket.
- Entry 10: the dead `.squad__war-opponent` rule and doubled `.squad__war` block are gone from `squad.css`.
- Entry 13 and the privacy open question: the Anthropic entry and retention text are on the legal page in both languages (`b2d6ac89a`).
- Crest art open question: approved as current pieces (finding 4). 56.8: no BÊTA tag (settled 2026-12-22).
- Notes' open question on an `after` on epic 60: moot, both epics shipped.

## Process

- Eight plans are front-matter stubs (entries 3, 6, 7, 8, 11, 12, 13, 14), five of them high risk (3, 7, 8, 11, 12): no review record, deferrals or verification results survive per ticket. A later review pass over the release (`f37543950`) patched findings that include squad code.
- The behaviour change of `7ec0d443c` did not update the spec, architecture or epic.

## Action items

All proposed; none applied.

1. Decide what a refused name's leader may do, then align `RenameSquad` or the copy, the bell line and AD-77 (finding 1). Owner: author.
2. Reconcile CAP-55, AD-77, R6 and Done when 4 with hidden-until-checked (finding 2), and the profile crest in the UX documents (finding 5). Owner: author, through `bmad-agent-po`.
3. Settle the tagged copy (finding 3). Owner: author.
4. Require a filled plan (review and verification) on high-risk tickets. Owner: orchestrator.

## Acceptance verdict

**accepted-with-open-items** (criteria declared). Four criteria are met on reading the code; criterion 4 was changed on purpose after the epic was written and the documents did not follow. One defect in the refused-name path leaves a leader with contradictory instructions. It does not expose a refused name, so it does not block acceptance of a shipped epic.

## Assumptions

- `7ec0d443c` reflects the author's intent; no written approval of the change was found.
- The run narrowed scope to documented open items and the criteria; it is not a review of the epic's diff.

## Follow-up of 2026-12-22

Fixed: a leader replaces a name staff refused with another, which stays hidden until it is checked; the refused name itself is still turned down.
