# Custom sets: follow instead of copy (to resume)

Status: resumed on 2026-12-22, rules confirmed by the author; screen approved, build started.

## Where the branch stands

Built and tested: a custom set shown on the profile, its share link, name reports (see `plan-custom-sets-shown-on-the-profile.md`), then a copy made once per player, credited to its first author, with three achievements at 1, 5 and 10 sets copied. None of it is on `origin/develop`.

## Decided by the author

- A set is followed, not copied: it stays its author's set and changes with it.
- A followed set does not count for achievements.
- A public set shows its number of followers.
- A screen lists the public sets, the workshop idea: the most popular first, their author credited. It is to be designed first.
- Following is free and takes no custom set slot, up to 50 sets followed.
- A set hidden, or whose author's profile is out of sight, leaves its followers' screens and drops their goal on it; the follow comes back when it is shown again, the goal does not.
- The three sharing achievements go to the author, at 1, 5 and 10 of their sets followed by another player; the follower earns nothing.
- The list of public sets opens from the Collection, beside the player's own sets, where the followed sets show too.
- A deleted set or account deletes the follows and the goals on it.
- An album opened from the list or from the Collection shows the viewer's own cards and progress; today a shared set's album shows its author's.
- In an album, "Signaler" sits in the "…" menu beside the buttons.

Screen drawn in `ux-gameble/mockups/custom-sets-public-list.html`, approved by the author on 2026-12-22. The goal and follow buttons will carry pictograms instead of text, on every album; the author picks them, redrawn in pixel art.

## What it touches

- Remove: `CopyCustomSet`, `CustomSetCopy`, `CustomSetCopied`, `CustomSetAuthors`, the copy controller, policy, route and strings, `original_token` and `original_author_id` with their two migrations, and the credit line on copies. The branch is unreleased, so its migrations can be rewritten.
- Add: a follows table (player, set, unique together), follow and unfollow operations, the follower count.
- `game_goals` has a unique index on `custom_set_id` alone, one goal per set: it must become one per player and set.
- `GoalSteps#own_custom_set` finds only the player's own set, and `GoalNeeds` fetches standings by the set's owner, so it raises on a followed set.
- `CustomSetEdited` must re-check the goals of the followers, not only of the author.
- `largest_custom_set` and `largest_completed_custom_set` read the player's own sets, so a followed set is already left out.
- Trade suggestions and wanted cards read the goals; the wanted cards need a refresh when the author edits the set.
- Data export and account deletion must cover the follows.

## Screen to design

Collection width, existing set tiles, search and sort; each tile names its author, the viewer's progress and the follower count. A tile holds no button, so following happens in the album.

## Open defects on the branch

- With every slot taken, buying a slot from a copy opens the editor of a new set instead of returning to the set to copy (gone once sets are followed).
- On a phone the buttons of one's own shown set take three lines.
- "Copier ce set" sits slightly off "Signaler" on a wide screen.
