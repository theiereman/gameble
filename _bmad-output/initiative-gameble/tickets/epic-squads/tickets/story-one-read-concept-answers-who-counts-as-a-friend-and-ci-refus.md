---
id: 1
type: story
title: "One read concept answers who counts as a friend, and CI refuses the rest"
parent: epic-squads
covers: [R1]
after: [50.5, 51.1, 52.2, 52.5]
hitl: false
risk: high
---

# One read concept answers who counts as a friend, and CI refuses the rest

## Description

Game::Connections (connected?, among, ids_for, kind, since, scope) replaces every direct read of friendships behind a gate or a list, Game::FriendshipBetween stays the row test, and script/check_friendship_references joins bin/ci and the workflow. No squad exists yet, so no behaviour changes; the friendship tests gain the squadmate case as a stub. The duel gates (ChallengeFriend, ChallengeFromTrade, AcceptChallenge, LaunchDuel, ReachableFriends) ask Connections directly; Game::DuelEligibility is built by the war entry that wraps them.

## Acceptance Criteria

Verify: Every site named in AD-71 except DuelEligibility asks Connections; a unit test per site still passes on friends only; the script passes on the tree and fails on a file that reads Friendship or game_friendships outside its allowed list.

## References

- parent — _bmad-output/initiative-gameble/tickets/epic-squads/epic-squads.md
- spec — _bmad-output/initiative-gameble/spec-gameble/spec-gameble.md, CAP-55 (squadmates as friends), CAP-8, CAP-10, CAP-11
- constraint — _bmad-output/initiative-gameble/architecture-gameble/architecture-gameble.md, AD-71 (sites, the two tests, the CI script), AD-22
- constraint — AGENTS.md, Rules that break other files (reads go through queries; no id in a URL)

## Notes

- Unknown: The duel gates come from epics 50 to 52; if their friend check is not behind one question yet, this entry moves it.
- Decision: `Connections` answers only friends today and returns the same ids as the old reads, so the whole change is behaviour-neutral; its squad branch lands in entry 3.
- Decision: `AchievementProgress` keeps its own SQL on friendship rows (the friends achievements count friendships only) and is on the script's allowed list.
- Check before starting: the friend check of the duel gates exists as built by epics 50 to 52; list the real sites with `script/check_friendship_references` run in report mode before moving any.
