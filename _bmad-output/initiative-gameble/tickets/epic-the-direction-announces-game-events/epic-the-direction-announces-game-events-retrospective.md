---
epic: epic-the-direction-announces-game-events
date: 2026-12-22
verdict: accepted-with-open-items
criteria: declared
headless: true
---

# Retrospective: The Direction announces game events

## Epic summary

- Epic file: [epic-the-direction-announces-game-events.md](epic-the-direction-announces-game-events.md), Requirements R1 to R5 and four `Done when` criteria.
- Tickets, all done: 63.1 draft client, 63.2 season publication draft, 63.3 fallback and spend guard, 63.4 dismiss a draft. In production since v1.7.1.
- Evidence: epic file, `tickets.toml`, the four plans, current code. No tests, server or migrations were run; no call to the model was observed.

## Done when

1. Publishing a season creates one unpublished FR/EN draft staff can edit and publish: **met** in code (`game/handlers/season_published.rb`, `draft_season_announcement_job.rb`, unique index on `event` in `db/schema.rb`).
2. No API key offers the fallback and breaks nothing: **met** in code; the back office offers it for a season published in the last 14 days (`back_office/exceptional_communications_controller.rb`, `fallback_offers`).
3. A published generated announcement shows, and a staff one published later replaces it: **not met in every case** (first open item).
4. The spend guard stops drafts past the limit and a switch turns it off: **met** in code (`accounts/announcement_spend_guard.rb`), with the production caveat below.

## Open items

### Bug or risk in code

- **Priority between staff and generated messages is wrong.** `exceptional_communications.rb:26` picks the latest activation only. A generated draft has no start date, so it activates at its publication instant (`exceptional_communication.rb:49`); a staff communication with a start date activates at that day's midnight. Publish a season announcement at 10:00, then at 11:00 a staff message with `starts_on` today: the announcement keeps the slot. The reverse also happens: a generated one published after a staff message started replaces it. The epic Description says staff messages always outrank generated ones. No test of this case was found in the accounts communication tests.
- A published announcement never expires unless staff set an end date: publishing only sets `published_at` (`publish_exceptional_communication.rb:11`). It holds the 06:00 and 18:00 windows until withdrawn.

### Author decision

- Which other events trigger an announcement: only `season_published` exists (`accounts/announcement_events.rb`).
- The season fallback text and the drafter's tone prompt were left for the author to review (63.3 notes); no review is recorded in `pending-approvals.md`.
- Staff are told of a waiting draft only by a count on the back-office dashboard tile (`back_office_dashboard_helper.rb:72-74`). The author asked for a notification; confirm this is enough.

### Nice to have

- The production and staging workflows export only `ANTHROPIC_API_KEY`, so `ANTHROPIC_ANNOUNCEMENT_MODEL` and `ANTHROPIC_ANNOUNCEMENT_DAILY_LIMIT` arrive blank from a CI deploy and the defaults apply (Haiku, 5). Changing the limit or switching off needs a workflow or deploy change.
- A dismissed draft stays in the general list with its Publish button (kept on purpose, 63.4).

## Since fixed

- Model variable not passed to containers (63.1): fixed, `config/deploy.yml:48-49`.
- Two drafts for one event (63.3): fixed, partial unique index on `event` and `RecordNotUnique` handled in both draft operations.

## Action items

1. Fix the priority: staff communications before generated ones in `active_at`, then by activation; add the two cases above as tests. Owner: orchestrator.
2. Decide whether a generated announcement should get a default end date. Owner: author.
3. Review the fallback text and the prompt, and name the next events. Owner: author.

## Acceptance verdict

**accepted-with-open-items**. Criteria 1, 2 and 4 are met by reading the code. Criterion 3 fails when the staff communication carries a start date; no generated text can reach players without staff publishing it, so the harm is limited to which message shows.

## Open questions

- Draft quality and the live API path were not observed; whether a season has been published in production since v1.7.1 is not known here.

## Follow-up of 2026-12-22

Fixed: a staff communication shows before a generated one, whichever started last.
