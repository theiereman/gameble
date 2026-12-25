---
title: 'The community goal becomes the weekly quota'
type: feature
ticket: '1'
created: '2026-12-25'
status: built
baseline_revision: '05591ed8d015a271f1a7c9198675965a140573e4'
route: full
route_source: auto
risk: low
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [_bmad-output/initiative-gameble/tickets/epic-personal-missions/tickets/story-the-community-goal-becomes-the-weekly-quota.md, docs/design-system.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E65-REQ-17, E65-REQ-18

**Problem:** The interface calls the community goal a "mission", the word the player's own missions are about to take, and the finished Daily Pixel panel is longer than the validated mockup.

**Approach:** Rename the community goal to "Quota de la semaine" and its reward to "capsule de quota" in both locale files, and put the finished Daily Pixel panel's squares and capsule on one line.

## Boundaries & Constraints

**Always:** Interface text only: the goal's rules, code names, stored data, URLs and bell keys stay. The wordings the story's Notes and the copy deck give are used as written. The bell's reward line says "capsule de quota", since no "capsule rare" may remain.

**Never:** Rename "mission" where it is the Brotherhood's own purpose or the Daily Pixel's pre-launch line. Touch the hub's order, the daily capsule's panel or the canister's art (story 65.2). Name a referral's capsule apart (its own backlog bug).

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E65-REQ-17 | Panel, in progress | Week open | "Ouvrez N capsules ensemble.", "Récompense : capsule de quota" | none |
| E65-REQ-17 | Panel, met | Total at target | "Atteint · capsule de quota" ("Met") | none |
| E65-REQ-17 | Missed last week | 180 / 200 | "Semaine dernière : 180 / 200, manqué" | none |
| E65-REQ-17 | Collection | Contributor posts | Notice titled "Quota atteint", capsule in the special reserve | Refusals name "capsule de quota" or "quota de la semaine" |
| E65-REQ-18 | Found, collected | Capsule taken | Squares and "Capsule Pixel gagnée" on one line, nothing on where it is | none |
| E65-REQ-18 | To collect | Found, or five misses | Squares and "Récupérer", named "Récupérer la capsule Pixel" or "Récupérer la capsule de consolation" | none |
| E65-REQ-18 | Failed, collected | Consolation taken | Squares and "Capsule de consolation" on one line | none |

</frozen-after-approval>

## Code Map

- `config/locales/fr.yml`, `config/locales/en.yml` -- every text: `shell.bell.mission*`, `pages.home.goal`, `pages.legal` (`updated`, `stored.activity`, `leftovers`, `deletion`), how it works (`capsules.reward`, `tables.reward`, `goal`), `landing.brotherhood.goal`, `landing.unlock.subtitle` and `tiles.goal`, `booster.origin.reward`, `canister_kind.reward`, `strings.origin_reward`, luck detail `reward`, account deletion `note` and `kept`, `goal_rewards.create`, `errors.game.*` goal and reward codes, three Direction lines, `daily_pixels.hub`. Edit keys by hand, never normalize.
- `app/views/daily_pixels/_panel.html.erb`, `app/helpers/daily_pixels_helper.rb` (`daily_pixel_capsule_label`) -- the finished panel; also streamed by `daily_pixel_capsules/create.turbo_stream.erb`.
- `app/frontend/styles/daily-pixel-end.css:255-412` -- the panel's styles.
- Tests: `test/controllers/{pages,goal_rewards,bells,how_it_works,accounts,landing_page,hub_daily_pixel_panel}*_test.rb`, `test/jobs/live_goal_job_test.rb`, `test/system/bell_test.rb`; fixtures in `test/frontend_fixtures/` are regenerated, never edited.

## Tasks & Acceptance

**Execution:**
- [x] `config/locales/fr.yml`, `config/locales/en.yml` -- rename every community goal text -- E65-REQ-17
- [x] `app/views/daily_pixels/_panel.html.erb`, `app/frontend/styles/daily-pixel-end.css`, both locales -- one line for squares and capsule, button named after its capsule, `capsule_where` removed -- E65-REQ-18
- [x] tests above -- assert the new wording and the matrix, regenerate the fixtures
- [x] `docs/glossary.md`, CSS header comments -- the player-facing name of the community goal

**Acceptance Criteria:**
- E65-REQ-17: WHEN the locale files are searched for "mission", "capsule rare", "capsule de récompense", "rare capsule" and "reward capsule", the system shall hold no match about the community goal.
- E65-REQ-18: WHILE the panel is 340px wide or narrower on a phone, the squares and the capsule's name or button shall stay on one line.

## Implementation Notes

- Author's instruction (2026-12-25): the five stories are built in a chain, so this plan went on without a stop for approval; it has no open question.

## Plan Change Log

## Review Triage Log

| Finding | Verdict | Route | Evidence |
|---------|---------|-------|----------|
| The "Récupérer" button keeps the default button margin, out of line with the panel's edge | medium | patch | Measured in Chrome: 8px short of the edge at every width. Margin reset; the button now ends where "Prochain puzzle" ends. |
| "Capsule de consolation" wraps on the two-column hub, 720 to 1179px | medium | patch | Measured at 800px: two lines, 2px too wide. Gap reduced; one line at 1440, 1000, 800, 390 and 320px. |
| A media query wraps the panel's container query, against the design system | low | patch | `docs/design-system.md`, Page layout. Media query removed, the narrow step now starts at 299px. |
| The restyle also changes the states the story does not cover | low | patch | The gap, the padding and the 13px name applied to every state. Scoped to a finished-state class. |

## Verification

**Commands:**
- `bin/rails test` on the test files above -- expected: green
- `bundle exec i18n-tasks missing` and `unused` -- expected: nothing new
- `npm run format:check && npm run lint:css` -- expected: clean

**Manual checks:**
- The Daily Pixel panel against the mockup's four states at 340px and on a phone.
