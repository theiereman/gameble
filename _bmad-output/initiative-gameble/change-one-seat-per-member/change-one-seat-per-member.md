---
type: change-proposal
title: "A member holds at most one Committee seat"
date: 2026-12-15
trigger: the author, reading the service star of a member who held two seats (Direction de la Bourse and Direction de la Stratégie)
mode: batch
scope: minor
status: approved
approved: 2026-12-15, by the author (tie on the larger lead; the race panel shows the assigned seating)
---

# Sprint Change Proposal: a member holds at most one Committee seat

## 1. Issue summary

**Problem.** `Game::AwardSeats` takes each service's number one on its own, so one member who leads two races wears two "Direction de …" posts at once, and a Committee of five can have fewer than five people.

**Type.** A rule change from the author, found by looking at a real star (2026-12-15).

**Timing.** Epic 47 is built and validated but not released: no Committee has been seated in production, so nothing has to be corrected after the fact.

## 2. The rule (agreed by the author, 2026-12-15)

- A member holds at most one seat.
- A member who leads several races takes the seat of the service where their rank is best (the lowest "top n %" in `game_service_standings`).
- Each seat they leave goes to the next member of that race who holds no seat. Repeat until no member holds two.
- A service with no remaining candidate stays vacant, as today.
- Tie on the rank: the service where the member's lead over the runner-up is larger (author, 2026-12-15). `[ASSUMPTION]` A tie on that lead too: `Services::KEYS` order.
- The rule runs the same way at a season publication and in `game:award_seats_first_run`.

## 3. Impact analysis

**Epic.** Epic 47 only. Stories touched: 47.7 (publishing a season names the Comité) and 47.8 (Mes indicateurs shows the race). 47.3 (promotions, bell) keeps its wording: see below.

**Spec.** `spec-gameble/brotherhood-titles.md`, Seats: "One seat per service" gains "and one seat per member".

**Architecture.** AD-65: the rule says "takes each service's number one"; it becomes the assignment above. AD-66: `OwnMetrics`' seat race must apply the same assignment to the current window.

**UX.** `EXPERIENCE.md`: the "Mes indicateurs" row (the race: the number one, the player and the member behind) and the star's "Comité de direction, saison n" line.

**Code.**
- `Game::AwardSeats#award` and `game:award_seats_first_run`: replace "first of each race" by one shared assignment step (a small query or value object over `SeatRace`'s standings and the stored percentiles, so both and the panel use it).
- `Game::OwnMetrics` (race): read the assigned seat race, so "the number one" is the member who would really take the seat.
- Dethroned notices need no change: `dethroned` already compares players, so a holder who moves to another seat is not dethroned and gets no "Vous retrouvez votre poste".

**Not touched.** The grades, the post a member wears, the nightly job, the feed's nomination entry (it names the five holders as today).

## 4. Recommended approach

Direct adjustment inside epic 47, before its release. Effort: small (one assignment step, tests with two leaders and a chain of three). Risk: low; the one real choice is what the race panel shows (below).

## 5. Detailed change proposals

**Spec: Seats (`brotherhood-titles.md`)**

OLD: "One seat per service, together the Comité de direction of five."
NEW: "One seat per service, together the Comité de direction of five, and one seat per member: a member who leads several races takes the one where their rank is best, and the other seats go to the next member of those races. A service left with no candidate stays vacant."

**Architecture: AD-65**

OLD: "takes each service's number one among members of grade 3 or more in it (ties by …), inserts its rows …"
NEW: "ranks each service's members of grade 3 or more (ties by …), then assigns seats so that no member holds two: a member leading several races keeps the service where their stored percentile is best (tie: the larger lead over the runner-up; then `Services::KEYS` order), and each seat they leave goes to the next candidate who holds none; it inserts the rows as before."
Also: AD-66 `OwnMetrics` reads the same assignment for its race.

**UX: Mes indicateurs, the race**

The race shows the members as the assignment would seat them now: a member already leading another service is not shown as number one here. The member behind and the gap follow from that list. Nothing says that a leader is going elsewhere (the race stays one line per rank).
Rejected alternative: the raw standings with a line "vous visez un autre siège", which adds a sentence the panel is trying to lose.

**Tickets**

- New story in epic 47: "One seat per member" (R10 amended), `after` 47.7, covers the assignment step, `AwardSeats`, the first-run task and the panel's race; verify: two leaders of two races end with one seat each, the second seat to the runner-up; a chain (A leads two, B second in the one A leaves and also leads a third) settles in one run; a service with one candidate who holds another seat stays vacant.
- R10 and R12 of the epic file keep their text with "and one per member" added; the epic's frozen block, if any, is for the author to edit.

## 6. Implementation handoff

Scope: minor. Route: Developer agent, after the author approves this proposal and applies the epic and ticket edits with `bmad-ticket`. The spec and architecture sections above go through `bmad-spec` and `bmad-architecture` (their updates are the author's to approve).

**Success criteria.** No member holds two seats after a publication or the first run; the Committee of five has five distinct members whenever five candidates exist; the panel's race matches the seating; a moved holder gets no dethroned notice.

## 7. Decisions of the author (2026-12-15)

1. Tie on the rank: the larger lead over the runner-up.
2. The race panel shows the assigned seating.
