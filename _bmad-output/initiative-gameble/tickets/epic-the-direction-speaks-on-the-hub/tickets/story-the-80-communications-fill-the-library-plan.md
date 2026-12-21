---
title: 'The 80 communications fill the library'
type: 'feature'
ticket: 2
created: '2026-12-16'
status: done
baseline_revision: 'b295bf786'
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

**Problem:** The library holds five seed messages, so a cycle lasts a day and a quarter.

**Approach:** The other 75 pairs, 35 of the issue and 40 of the reviewed additions, are copied verbatim into `communications.daily.<slug>` of both locale files under descriptive slugs; the five seed keys are unchanged and the selection logic is untouched.

## Code Map

- `config/locales/{en,fr}.yml` -- 80 keys under `communications.daily`, sorted as i18n-tasks normalizes.
- `app/domains/accounts/test/communication_library_test.rb` -- 80 keys, both languages, same keys, none empty, three simulated cycles.
- `_bmad-output/initiative-gameble/tickets/epic-the-direction-speaks-on-the-hub/library-additions.md` -- deleted; its French copy now lives in `fr.yml`.

## Tasks & Acceptance

- [x] The 75 pairs in both locales, the additions file removed.
- [x] Library test over keys, texts and a simulated 80-window cycle.

**AC1:** Given the locale files, when the library is read, then 80 keys each carry a non-empty English and French text and both locales hold the same keys.
**AC2:** Given 240 consecutive windows, when read, then each run of 80 shows every message once and no window repeats the one before it.

## Auto Run Result

Built and verified; quick review found no defects.

## Implementation Notes

- The locale files stay whole: no loading or size convention applies to them, and `i18n-tasks` reads `config/locales/**/*%{locale}.yml`.
