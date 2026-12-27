---
title: 'A referral capsule is called a quota capsule'
type: bugfix
ticket: 'bug-a-referral-capsule-is-called-a-quota-capsule'
created: '2026-12-27'
status: built
baseline_revision: '4456830c6aae791b81541622f889bb64c29349d1'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: [_bmad-output/backlog/bug-a-referral-capsule-is-called-a-quota-capsule.md, AGENTS.md, docs/design-system.md]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A referral capsule drops into the referrer's special reserve unannounced and under the quota capsule's name, so its owner believes it never came.

**Approach:** The newcomer's first opening records a waiting capsule. The bell announces it, a button on the Friends screen collects it, and it is a kind of its own with its name, colour and luck line.

## Boundaries & Constraints

**Always:**
- The bell alone announces the capsule: no toast, no phone notification. A successful collection shows no toast either; a refusal shows its message.
- A waiting capsule never expires, and one button collects all that wait.
- At most 3 are earned per week (Monday, UTC), counted in the week they were earned, collected or not.
- Size, odds and Epic guarantee are those of today's referral capsule.
- Capsules granted before this change stay quota capsules, and still count in their week.

**Never:**
- Change when or how a referral is recorded: `bug-a-referral-can-be-lost-without-a-word`.
- Touch the uncommitted files of the other session (capsule animation) before it has committed them.
- Draw an emblem, or change any other capsule.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| BUG-01, 02 | Earned | A referred newcomer opens a first capsule | One capsule waits; the special reserve is unchanged | None |
| BUG-03 | Fourth of the week | 3 already earned this week | Referral settled, nothing waits | None |
| BUG-04 | Gauge | 2 earned this week, 1 collected | "2/3" | None |
| BUG-05 | Old capsule | Earned 5 weeks ago | Still waits; not in this week's gauge | None |
| BUG-06 | Bell, one waiting | Newcomer Nova | "Nova a ouvert sa première capsule. Une capsule de parrainage vous attend." | Newcomer deleted: second sentence alone |
| BUG-06 | Bell, several | 2 waiting | "2 capsules de parrainage vous attendent." | None |
| BUG-07, 09 | Collect | 2 waiting | 2 capsules in the special reserve; button and bell line gone | None |
| BUG-10 | Pressed twice | Nothing waits | No capsule added | "Aucune capsule de parrainage ne vous attend." |
| BUG-11 | No season | 1 waiting, no season published | Still waits | Message shown |

</frozen-after-approval>

## Code Map

- `app/domains/game/app/models/game/referral.rb` -- `reward_referrer_of` creates the `reward` pack in the newcomer's transaction; `rewarded_in_week_of` feeds the cap and the gauge
- `app/domains/game/app/operations/game/missions/collect_waiting.rb` -- the pattern to follow: `lock_bank`, waiting rows, published pool, one event
- `app/domains/game/app/models/game/{pack,fortune,luck_odds}.rb`, `queries/game/{reserve,fortune_breakdown}.rb` -- every list of kinds
- `db/migrate/202612251101*` and `202612251100*` -- how the last kind was added: checks replaced unvalidated, then validated apart
- `app/domains/game/app/queries/game/bell_items.rb`, `app/helpers/bell_helper.rb` -- bell lines; `lasting: true` keeps a line until it is acted on. The bell stays in place through a navigation, so earning and collecting both send the `friends` signal, which reloads it
- `app/models/player_stream.rb` -- `MissionCapsulesCollected` sends the `bank` topic to the other tabs
- `app/views/friends/_referral.html.erb`, `app/frontend/styles/friends-invite.css` -- the gauge
- `app/frontend/lib/booster_render.ts`, `booster_render_host.ts` -- origin names; `booster-canister.css`, `booster-capsule.css`, `tokens.css` -- origin colours
- `app/views/boosters/_capsule.html.erb` -- the band's words. Uncommitted in the other session, like both `booster_page` fixtures
- `script/menu_themes/export.mjs` -- themes every `--color-capsule-*` token by itself

## Tasks & Acceptance

**Execution:**
- [x] `db/migrate/` -- add `game_referrals.earned_at` and `game_fortunes.referral_packs`, admit the kind `referral` in both `game_packs` checks (5 cards) and the fortunes check; then backfill `earned_at` from `settled_at` where `pack_id` is set and validate the checks; regenerate `db/schema.rb` as AGENTS.md says
- [x] `pack.rb`, `reserve.rb`, `fortune.rb`, `luck_odds.rb`, `fortune_breakdown.rb` -- the kind `referral`, special reserve, recipe of `reward`
- [x] `referral.rb`, `referral_progress.rb` -- earning sets `earned_at` and creates no pack; a `waiting` scope (`earned_at` set, `pack_id` null); cap and gauge count `earned_at`; progress gives the number waiting
- [x] `operations/game/collect_referral_capsules.rb`, `events/game/referral_capsules_collected.rb`, `player_stream.rb` -- collect all under the bank lock
- [x] `config/routes.rb`, `referral_capsules_controller.rb`, `referral_capsule_policy.rb` -- `POST friends/referral-capsules`, throttled, redirecting to the Friends screen
- [x] `bell_items.rb`, `bell_helper.rb` -- one lasting line, action "Récupérer", to the Friends screen's referral block
- [x] `_referral.html.erb`, `friends-invite.css` -- the button under the gauge, only while a capsule waits
- [x] `en.yml`, `fr.yml` -- names, bell, button, refusals, luck line; "how it works" names the quota and referral capsules above their shared odds
- [x] `booster_render.ts`, `booster_render_host.ts`, `tokens.css`, both canister stylesheets, `menu-themes.css` by its script -- name and pink #e0559a
- [x] `_capsule.html.erb`, both `booster_page` fixtures -- the band's words, last, once the other session has committed
- [x] `DESIGN.md`, `EXPERIENCE.md` -- the origin's row and the Friends screen
- [x] Tests -- the matrix in `referral_test.rb` and a new operation test (with two collections at once); bell line in `bell_items_test.rb`; screen, button and redirect in a controller test; kinds, luck line and policy in their existing tests; origin name in vitest

**Acceptance Criteria:**
- BUG-12, 13: WHEN a referral capsule is next in the special reserve, the capsule screen shall name it "Capsule de parrainage" with a pink band and light.
- BUG-14: The luck detail shall count referral capsules on their own line.
- BUG-15: The game shall draw a referral capsule with the odds, size and guarantee of the kind `reward`.
- BUG-16: The migration shall leave every existing capsule's kind unchanged.

## Implementation Notes

- 2026-12-27: built on top of `8b6cb0db2`; the other session committed the capsule animation during the build, so the band's words and the fixtures were done too.
- Earning no longer needs a published season, since the cards are drawn at the collection.
- A referral settled by the old code between the backfill and the restart would be missing from that week's gauge; production settles too few for it to matter.

## Plan Change Log

- 2026-12-27, after the review: the premise that the bell reloads on every screen was wrong; the Code Map and Design Notes above are corrected.

## Review Triage Log

Quick review, 2026-12-27.

| Finding | Verdict | Outcome |
|---|---|---|
| The bell keeps its line after a collection (BUG-07) | high | Patched: Turbo Stream answer, and the `friends` signal for the other open pages |
| A capsule earned while the referrer browses does not reach their bell (BUG-06) | medium | Patched: `subscribe_referral_notices` sends the `friends` signal |
| The controller test hid the first defect | medium | Patched: the stream's content is asserted |
| A collection and a newcomer's opening can deadlock | medium | Patched: both lock the referrals in `id` order |
| The UX documents' lists leave the referral capsule out | low | Patched |
| The controller test repeats rules owned elsewhere | low | Patched: visitor test and repeated pack count removed |
| A test helper is duplicated | low | Patched |
| New comments describe the code | low | Patched in the new test files |

## Design Notes

- `earned_at` is needed because `settled_at` without a pack already means "past the week's limit".
- The collection answers in place (Turbo Stream): it replaces the referral block and the reserve's count and removes the bell line, as the daily capsule and the quota reward do. Without script it redirects to the Friends screen.
- The cards are drawn at the collection, from the season then published, as the quota capsule's are.

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 bin/rails test app/domains/game/test/referral_test.rb app/domains/game/test/collect_referral_capsules_test.rb app/domains/game/test/{pack_kinds,fortune,fortune_breakdown,luck_odds,bell_items}_test.rb test/controllers/{invitations,referral_capsules,boosters,how_it_works,fortune_registers}*_test.rb test/policies test/models/player_stream_test.rb` -- expected: green
- `npx vitest run`, `npm run lint:css`, `npm run lint:js`, `npm run format:check`, `node script/menu_themes/export.mjs --check` -- expected: green
- `bundle exec packwerk check`, `bin/rails zeitwerk:check`, `bundle exec i18n-tasks health`, `script/check_*` -- expected: green

**Manual checks:**
- On a development database: follow an invite link, open a capsule, then see the bell line, collect, and open the pink capsule, on a wide screen and at phone width.
