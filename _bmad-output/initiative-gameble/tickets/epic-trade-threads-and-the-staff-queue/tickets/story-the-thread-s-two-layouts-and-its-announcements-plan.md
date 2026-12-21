---
title: "The thread's two layouts and its announcements"
type: 'feature'
ticket: '7'
created: '2026-12-16'
status: done
baseline_revision: '4bf7a6f03f992edebd0ecbfead20ffbeaf3a7b68'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: 'quick'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
context:
  - '{project-root}/AGENTS.md'
  - '{project-root}/docs/design-system.md'
  - '{project-root}/_bmad-output/initiative-gameble/tickets/epic-trade-threads-and-the-staff-queue/epic-trade-threads-and-the-staff-queue.md'
  - '{project-root}/_bmad-output/initiative-gameble/ux-gameble/mockups/key-social-variants.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** R1, R2

**Problem:** The thread sits under the board at every width and speaks only through a hidden region, so a desktop player has no column beside the board, a phone player has no way to open it, and a refused send or a trade that closes mid-sentence leaves the player without a sign.

**Approach:** From 900px a trade open with its thread shows the board and a 320px thread column, the list one "LISTE" away; under 720px a "MESSAGES (n)" fold under the board opens the same thread panel in a bottom sheet; one polite live region per thread, a once-read refusal, and a closed line that keeps the unsent text.

## Boundaries & Constraints

**Always:** One thread panel in the page, moved into the sheet while it is open, so the thread's ids, report dialogs and live region exist once. The thread is marked read only while it is on screen (column shown, or sheet open); a GET writes nothing. Markup comes from the server; script moves, shows and sets text only. Every string in `en.yml` and `fr.yml`. No `style` attribute.

**Never:** Staff queue, reports, export (other entries); a push notification; a second copy of the thread markup; changing the trade list's rows.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| R1-1 | Desktop, trade open | 900px or wider | board fluid, thread 320px at its right, list hidden, top bar reads "LISTE" back | none |
| R1-2 | Phone, trade open | under 720px | fold "MESSAGES (n)" under the board; thread hidden until the sheet opens | none |
| R2-1 | Message while sheet open | other player writes | row appended, "Name: text" announced in the sheet's own region | none |
| R2-2 | Message while sheet closed | phone, fold shown | fold gains "· k NEW", one "New message from Name" per burst, nothing marked read | none |
| R2-3 | Rate-limit refusal | too fast | text kept, reason under the field tied by `aria-describedby`, announced once | none |
| R2-4 | Trade closes while typing | field holds text, page refreshes | field replaced by the closed line, the unsent text stays under it read-only | none |
| R1-3 | Trade list | 720 to 899px and phone list view | list unchanged and thread rules of entry 1 kept | none |

</frozen-after-approval>

## Code Map

- `app/views/trades/_screen.html.erb`, `_thread.html.erb`, new `_thread_fold.html.erb` -- stage wrapper, threaded modifier, fold and `BottomSheetComponent`, closed line with unsent text.
- `app/domains/game/app/queries/game/conversations/trade_thread.rb` -- `View` gains `unread` (other's messages past the reader's pointer).
- `app/frontend/controllers/trade_thread_controller.ts` -- reads only when on screen, keeps the draft across a morph, reports arrivals; new `trade_fold_controller.ts` moves the panel, counts unread, posts the burst notice; `lib/trade_thread.ts` pure helpers.
- `app/frontend/controllers/live_refresh_controller.ts` -- the thread field no longer holds a refresh.
- `app/frontend/styles/trade-thread.css`, `trades-responsive.css`, `shell-top-bar.css` -- the layouts and the desktop back link.
- `app/views/trade_messages/refused.turbo_stream.erb`, `_announcement.html.erb` -- once-read refusal, notice text on arrivals.
- `test/system/trade_thread_test.rb`, controller and vitest tests, `test/frontend_fixtures/trade_thread.html`, `trades_screen.html`.

## Tasks & Acceptance

**Execution:**
- [x] domain query, views, locales -- fold, sheet, closed line, notice, refusal announcement
- [x] controllers and lib -- fold, read-when-shown, draft keep, live-refresh exemption
- [x] styles -- column, panel under board, fold, back link
- [x] tests -- domain, controller, vitest, fixtures, system (desktop, phone sheet, closed line, trade list regression)

**Acceptance Criteria:**
- R1: WHEN the viewport is 900px or wider with a trade open, the thread is a column beside the board and the top-bar back reads LISTE.
- R1: WHEN the viewport is under 720px, the thread opens from the fold in a sheet and returns to the page when the sheet closes.
- R2: WHEN a message arrives with the sheet open, its announcement is in the sheet's live region.
- R2: WHEN the trade closes while the player types, the closed line shows and the unsent text stays.

## Implementation Notes

- One thread panel in the page: the fold's script moves it into the sheet's body when it opens and back when the sheet closes (also when the viewport leaves the phone width), so ids, report dialogs and the live region exist once. The thread is read only while it has a layout box, so a phone with the sheet closed counts arrivals on the fold instead of reading.
- A row of the trade list now always opens the trade on a page of its own (the board frame no longer loads in place), because the list's column is given up to the thread from 900px and the top bar's LISTE back has to come with the page. The list view of `/trades` still shows the list beside the first trade's board with the thread under it.
- The thread keeps the typed text across a refresh: the field is exempt from the live-refresh hold (`data-keeps-draft`), the panel stores the text before a morph and puts it back after, in the field or, when the trade has closed, in a read-only place under the closed line.
- A refused send gives the field `autofocus` in the replaced form, so the reason is read once through `aria-describedby` rather than also through an announcement.
- [ASSUMPTION] Strings: fold "Messages (%{count})" and "· %{count} new" / "· %{count} nouveau" (no plural form in French); fold name "Messages, %{count}" and "Messages, %{count}, %{unread} new" / "dont %{unread} nouveau"; notice "New message from %{name}" / "Nouveau message de %{name}"; unsent field name "Your unsent message" / "Votre message non envoyé"; sheet title reuses "Messages".

## Plan Change Log

## Review Triage Log

Quick pass by the builder: no blocking finding. Not done: the sheet going full height while the field has focus, and the title carrying `tabindex=-1` with `autofocus` (the sheet focuses the message list, which already shows the newest message).

## Verification

**Commands:**
- `PARALLEL_WORKERS=4 DATABASE_URL=... bin/rails test <touched files>` -- expected: pass
- `npm run format:check`, `lint:css`, `lint:js`, `npx tsc --noEmit`, vitest of touched files -- expected: exit 0
- the checks listed in the ticket constraints -- expected: exit 0
