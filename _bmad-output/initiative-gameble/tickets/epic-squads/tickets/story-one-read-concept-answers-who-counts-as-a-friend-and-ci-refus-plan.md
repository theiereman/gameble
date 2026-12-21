---
title: 'One read concept answers who counts as a friend, and CI refuses the rest'
type: 'refactor'
ticket: '1'
created: '2026-12-16'
status: done
baseline_revision: '02584ab8d32eee58f9cc49cde1cdac99dd10e3a2'
route: 'full'
route_source: 'auto'
review: 'thorough'
review_source: 'pinned'
lenses_ran: ['blind-hunter', 'edge-case-hunter', 'verification-gap', 'intent-alignment']
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-squads/epic-squads.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Friendship is read directly from `game_friendships` at about twenty sites (gates and lists). Squadmates will count as friends later, and every one of those sites would have to learn it.

**Approach:** Add `Game::Connections`, the one read concept for "may these two players treat each other as friends". Move the gates and lists behind it with no change of behaviour (no squad exists yet). Add `script/check_friendship_references`, wired into `bin/ci` and the workflow, which refuses `Friendship` and `game_friendships` outside a short allowlist.

## Boundaries & Constraints

**Always:** `Connections` answers `connected?(a, b)`, `among(viewer, player_ids)` (one query), `ids_for(player, kinds:)` (`:friend`, `:squadmate`, both by default), `kind(a, b)` (`:friend`, `:squadmate`, `:both`, or nil), `since(a, b)` and `scope(player)` (a relation of connected player ids for joins and raw SQL). It stores nothing. Today only the friend kind exists; the squadmate branch is a seam that returns nothing, covered by a stub in the friendship tests. `FriendshipBetween` stays the row test. Every test that passes today on friends only still passes. Write English only, no planning ids in code, no comments except an external constraint. New code follows the packwerk rules in AGENTS.md.

**Never:** Create squad tables or models. Build `Game::DuelEligibility` (the war ticket does). Change any user-visible behaviour, copy or SQL result. Run the whole suite or `bin/ci` (another session is running it): run touched test files only, `PARALLEL_WORKERS=4` at most. Add to a `package_todo.yml`. Grow `config/cross_domain_sql.yml` allowances.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Friends | friendship row between a and b | `connected?` true, `kind` `:friend`, `since` the row's `created_at` | none |
| Strangers | no row | `connected?` false, `kind` nil, `since` nil | none |
| Same or nil player | a == b, or either nil | `connected?` false | none, no query for nil |
| List | viewer and many ids | `among` returns the connected ids in one query | none |
| Kinds filter | `ids_for(p, kinds: [:squadmate])` | empty today | none |
| Offender | file outside the allowlist reads `Friendship` or `game_friendships` | script exits 1 naming `file:line` | tests exempt |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/queries/game/friendship_between.rb`, `friendship.rb` (model, `of`, `other_ids`, `low/high_player_id`) -- stay; `Connections` is built on them.
- `app/domains/game/app/queries/game/reachable_friends.rb` -- reads `FriendsOf`; keep, point `FriendsOf` at `Connections.ids_for`.
- Gates to move to `Connections.connected?`: `app/controllers/concerns/trade_proposals.rb:13`, `friend_profiles_controller.rb:6`, `reports_controller.rb:21`, `operations/game/trade_steps.rb:38`, `duel_challenging.rb:19`, `challenge_friend.rb:34` (via `ReachableFriends`, keep), `duel_pot.rb:30`, `queries/game/profile_access.rb:11`.
- Lists to move to `Connections.ids_for/among/scope/since`: `queries/game/friends_of.rb`, `friends_presence.rb` (incl. `online_count` raw SQL via `scope`), `counterparts.rb`, `fortune_board.rb`, `trade_suggestions.rb:95` (`friendship_dates` becomes `since`), `app/models/duel_challenge_sheet.rb` and `shell_helper.rb` (through the above), and `FriendsHolding` if it reads friends itself.
- Stay on the row test (keep `FriendshipBetween`/`Friendship`): `RemoveFriend`, `SendInvitation`, `ProfileRelation`, `InviteLinksController`, `InviteCandidates`, `AcceptInvitation`, `DropFriendsAndTrades` and its job, `AchievementProgress` (its friend count SQL).
- `script/check_cross_domain_writes` -- pattern for the new script (glob scan, `[root]` argument, `file:line`, exit 1).
- `config/ci.rb:21` and `.github/workflows/ci.yml:150` -- wire the new step beside it.
- `test/script/mechanical_checks_test.rb` -- add the planted-offender test.
- `_bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md:1023` -- AD-71 (read only).

## Tasks & Acceptance

**Execution:**
- [ ] `app/domains/game/app/queries/game/connections.rb` -- the concept above, with tests in `app/domains/game/test/queries/game/connections_test.rb` covering every matrix row -- the single source
- [ ] gates and lists listed in the Code Map -- ask `Connections` instead of `FriendshipBetween`/`Friendship`; keep each site's own tests green -- no behaviour change
- [ ] `script/check_friendship_references` -- refuses `Friendship` and `game_friendships` in non-test files outside the allowlist (`connections.rb`, `friendship.rb`, `friendship_between.rb`, `accept_invitation.rb`, `remove_friend.rb`, `drop_friends_and_trades.rb`, `drop_friends_and_trades_job.rb`, `invite_candidates.rb`, `achievement_progress.rb`)
- [ ] `config/ci.rb`, `.github/workflows/ci.yml`, `test/script/mechanical_checks_test.rb` -- wire it and test it passes on the tree and fails on a planted file
- [ ] friendship tests -- add the squadmate stub case where a site's test covers friends

**Acceptance Criteria:**
- Given the tree, when `script/check_friendship_references` runs, then it exits 0.
- Given a file outside the allowlist reading `Friendship`, when it runs, then it exits 1 naming the file and line.
- Given friends only, when any moved site runs, then its existing tests pass unchanged.
- Given `bundle exec packwerk check` and `bin/rails zeitwerk:check`, then both pass.

## Implementation Notes

## Plan Change Log

## Review Triage Log

Pass 1, four lenses. Patched: 1. Deferred: 1. The rest rejected.

- medium, patch: the script's allowlist matched on basename, so a same-named file anywhere was exempt. Fixed with full relative paths; a planted `app/other/connections.rb` now fails.
- medium, defer: `scope`, `since` and `since_by_id` read friend rows only while `ids_for` will include squadmates, and `TradeSuggestions` would `fetch` a date a squadmate lacks. Latent until squads exist; the squadmates-are-friends ticket owns it (`deferred-work.md`).
- false: `InviteLinksController` still asks `FriendshipBetween` and the script cannot see it. The row test stays there by design, and the script guards the model and the table, not that query.
- false: `connected?` at the friend gates (`TradeSteps`, `DuelChallenging`, `DuelPot`, profile and trade gates) also admits squadmates later. That is the intent: squadmates count as friends wherever friendship gates an action.
- false: `FriendshipBetween` is dead logic. `RemoveFriend`, `SendInvitation`, `ProfileRelation`, `InviteLinksController` still call it.
- low, rejected: nil guards on `since_by_id` and `scope`, `kinds:` validation, non-integer ids, short-circuit in `connected?`, scan breadth and comment false positives, singleton stub in the squadmate test (restored in `ensure`, workers are processes), unused `among` (named by the ticket).
- rejected, plan edit: the Design Notes claim that the `cross_domain_sql` allowance drops; the check passes unchanged.

## Design Notes

Sites AD-71 does not list but this plan moves: `ReportsController`, `ProfileAccess`, `DuelPot`, `DuelChallenging` ask `connected?`; the sweep job and the model file join the allowlist. `FriendsPresence#online_count` uses `Connections.scope(player)` as a subquery instead of its own friendship SQL, which also lowers its `cross_domain_sql` allowance (run `script/check_cross_domain_sql --update`).

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test <each touched test file>` -- expected: pass
- `script/check_friendship_references`, `script/check_cross_domain_sql`, `script/check_cross_domain_writes`, `script/check_file_sizes`, `script/check_planning_references` -- expected: exit 0
- `bundle exec packwerk check` and `bin/rails zeitwerk:check` -- expected: pass
