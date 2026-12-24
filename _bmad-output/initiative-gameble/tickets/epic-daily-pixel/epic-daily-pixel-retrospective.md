---
epic: epic-daily-pixel
date: 2026-12-22
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: Daily Pixel

## Epic summary

- Epic file: [epic-daily-pixel.md](epic-daily-pixel.md), with Requirements R1 to R8 and five `Done when` criteria (criteria declared).
- Tickets 61.1 to 61.10 are all `done` ([tickets.toml](tickets/tickets.toml)). The 61.1 plan is a stub that points to the author's approval.
- Review: 61.2 and 61.3 had one `quick` pass; 61.4 to 61.10 ran `review: none` (plan front matter). No plan has an Auto Run Result, so run counts are not recorded.
- Evidence read: epic file, `tickets.toml`, the ten plans, `daily-pixel.md`, the current code and commit subjects. Per-range churn was not computed.
- Release: in production since v1.7.1 (2026-12-21); tags v1.5.2 and v1.6.0 already contain the feature.

## Done when

| # | Criterion | State |
|---|---|---|
| 1 | Same puzzle for every player on two consecutive days, no hand, never Adult | Met in code: one row per date (`operations/game/daily_pixel/draw.rb:12`), Adult excluded (`catalog/daily_pixel_pool.rb`), recurring job. Production days not observed. |
| 2 | Early first-try find gets a top-odds capsule in the special reserve; five misses get nothing | First half met, but the capsule reaches the reserve only once collected (`420851e03`). Second half superseded: five misses now earn a capsule at floor odds (`f9ddd2b4d`, `operations/game/daily_pixel/answer.rb:53`). |
| 3 | No appid, Steam address or card id before the game ends | Met as built: the step image is served under puzzle and step tokens (`config/routes.rb:378`). Tests not re-run. |
| 4 | Screens, share and numbers as `daily-pixel.md` says, fr and en | Partly: the screens exist and are covered in both languages, but the spec no longer describes them (gauge, consolation). |
| 5 | Shipped in a 1.6.x release | Met. |

The author approved Daily Pixel as shipped on 2026-12-22 (`pending-approvals.md`, "Settled on 2026-12-22", 61.1), which covers the departures in criteria 2 and 4.

## Open items

### Bug or risk in code

1. **An uncollected capsule has no button after the reset.** The only two collect buttons read today's game (`app/views/daily_pixels/_panel.html.erb:31`, `_capsule.html.erb:14`). A player who finds Monday's game, does not press "collect" and does not finish a later puzzle never sees the capsule again. It becomes reachable only by finishing another day's puzzle: `collect_capsule.rb:27` then pays the oldest first, and the button stays for the second one. `420851e03` states it "keeps until collected, whatever its day": the row is kept, the way to it is not.
2. **How it works does not say that five misses give a capsule.** It presents the Pixel capsule as won by finding the game (`config/locales/fr.yml:672`, `en.yml:5530`) and its rule covers only the right answer. The spec's constraint requires published draw odds; the floor table is there, the failure case is not.

### Author decision

3. **Planning documents contradict the product.** `spec-gameble.md:490` says five wrong answers give nothing; `daily-pixel.md:65` says the gauge is never drawn, but `_board.html.erb` draws it (`1a28d49cd`). Architecture AD-85 and AD-86 still create the pack inside the answer operation. Approval settles the behaviour, not the text.
4. **Pool size on production is not measured** (epic Notes, Unknown). It decides how soon a game repeats; no record of a measurement was found.
5. **Success reading is still to be taken**: daily players, share who find, Légendaire backlog four weeks after shipping, so about 2027-01-18. `market-economy.md` (Known limits) bounds the capsule at one a day but does not say a failed puzzle gives one too.

### Nice to have

6. **Launch gate to delete** (`deferred-work.md`): `config/environments/production.rb:12`, `Game::DailyPixel::Launch`, its use in `DailyPixelJob` and the `launch` string. The launch date, 2026-12-17, has passed.
7. **`EXPERIENCE.md` states never built**: the offline field with "Connexion requise pour répondre.", the "Ce puzzle est terminé" notice across the reset (the screen reloads instead, `daily_pixel_controller.ts`, `boardLoaded`), and the phone share sheet (`_share.html.erb` only copies). All three are tagged `[ASSUMPTION]`.

## Closed since the plans

- 61.2 deferred (medium), a permanently unusable cover: fixed, the card is flagged and the unplayed puzzle redrawn (`e619a3efc`, `daily_pixel_steps_job.rb`).
- Steam terms on stored derived art: settled by 61.1.
- Capsule colour, puzzle placement, 9 steps, top-odds setting, stored odds, bag per season: settled in entry 1 (epic Notes).
- Grid sides to tune on real covers, pick-sends-at-once, vibration off with reduced motion and the other copy assumptions: shipped as built and approved by 61.1.
- Story 55.11 adding `war` beside `pixel`: done (`models/game/fortune.rb:6`).
- 61.2 quick-review rejections (per-step `exist?`, duplicate render enqueue): left as decided, no new evidence.

## Behavior verification

Not exercised: no test, server or migration was run.

## Previous-retro follow-through

Not checked.

## Action items

1. Give an uncollected capsule an entry point that does not depend on today's puzzle, with a test across the reset (item 1). Proposed remediation.
2. State the consolation capsule on How it works in en and fr (item 2).
3. Reconcile the spec, `daily-pixel.md` and AD-85/AD-86 with the shipped rules through `bmad-agent-po` (item 3). Owner: author.
4. Measure the pool on production, and read the success figures around 2027-01-18. Owner: author.

## Decision records

None written; headless runs only propose.

## Acceptance verdict

**accepted-with-open-items** (criteria declared). All tickets are done, the feature is in production and the author approved it as shipped. One code defect (item 1) and one publication gap (item 2) should be fixed; the rest is documentation and follow-up.

## Assumptions

- The approval of 61.1 is read as accepting the departures from R4 and R6.
- Code findings come from reading the source, not from running it.

## Follow-up of 2026-12-22

Fixed: a capsule left from an earlier day is offered on the hub panel until it is collected.
