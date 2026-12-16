---
title: 'The hub area shows the communication of the current UTC window'
type: 'feature'
ticket: 1
created: '2026-12-16'
status: done
baseline_revision: '03612eb6b'
route: 'full'
route_source: 'pinned'
review: 'quick'
review_source: 'pinned'
review_loop_iteration: 1
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
warnings: []
deferred: []
---

## Intent

**Problem:** The hub carries no institutional voice that changes through the day.

**Approach:** A library of messages under stable slug keys in both locales (`communications.daily.<slug>`, five seeds), a deterministic shuffled rotation with one step per six-hour UTC window, one accounts query reading it from the time, and a quiet "Message from Management" panel at the top of the hub's aside column.

## Code Map

- `app/domains/accounts/app/values/accounts/communication_rotation.rb` -- window number from the time, per-cycle shuffle by SHA-256 of cycle and key, swap of the first two when the cycle would open with the previous cycle's last.
- `app/domains/accounts/app/queries/accounts/direction_communication.rb` -- key and localized text of a time's window; the library is the keys of `communications.daily`.
- `app/controllers/pages_controller.rb`, `app/views/pages/home.html.erb`, `app/views/pages/_direction_communication.html.erb`, `app/frontend/styles/direction-communication.css` -- the area.
- `config/locales/{en,fr}.yml`, `config/i18n-tasks.yml` -- the seeds, the heading, the dynamic keys.

## Tasks & Acceptance

- [x] Rotation value, query, locale seeds, hub panel and style.
- [x] Domain tests over a simulated 100 days with a library of 7, a controller test of the area in both languages and across a window boundary, a system test reading the area on the hub.

**AC1:** Given a library of 7, when 100 days of windows are read, then no window equals the one before it and each cycle uses every key once.
**AC2:** Given one window, when read in French and English, then the key is the same and the text follows the locale; two windows of one day differ.
**AC3:** Given a signed-in player, when the hub renders, then the "Message from Management" / "Communiqué de la Direction" panel shows the window's message.

## Implementation Notes

- A library of fewer than three messages is read in sorted order (never repeats for two, repeats for one).
- Adding a message to the locale files changes the cycle length, so the sequence after that moment is reshuffled; accepted.

## Auto Run Result

Built and verified; quick review found no defects.
