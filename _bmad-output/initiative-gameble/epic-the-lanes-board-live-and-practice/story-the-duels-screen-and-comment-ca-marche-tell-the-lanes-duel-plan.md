---
title: 'The Duels screen and Comment ça marche tell the lanes duel'
type: 'feature'
ticket: '12'
created: '2026-12-10'
status: built
baseline_revision: 'ab1d6e19c'
route: 'oneshot'
route_source: 'pinned'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/AGENTS.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** The Duels screen offers no way back into a live lanes duel, nothing says how to play without the live clock, and "Comment ça marche" says nothing of the lanes rules while giving decks "exactly 8" cards.

**Approach:** The agenda resumes a lanes duel; the challenge sheet carries its one line; the rules page lists the lanes rules, every number read through a new public query `Game::LanesRules`, in both locales.

</intent-contract>

## Implementation Notes

- Oneshot (pinned): the caller asked for the work to be done in this session, without an implementing subagent.

## Plan Change Log

## Review Triage Log

## Verification

**Commands:**
- `bin/rails test` on its own database -- green
- rubocop, packwerk, every `script/check_*`, `npm run format:check`, `npm run lint:css`, `npm run lint:js` -- clean

## Auto Run Result

Status: built.

- The agenda resumes a live lanes duel; the challenge sheet says how to play without the clock; "Comment ça marche" lists the lanes rules in both locales, its numbers read through `Game::LanesRules`. Starting practice and listing finished lanes duels already worked and are now covered.
- Files: `duels_agenda.rb`, `_challenge_friend.html.erb`, `how_it_works.html.erb`, `lanes_rules.rb`, `en.yml`, `fr.yml`, `how_it_works_test.rb`, `lanes_duels_screen_test.rb`, `duels_test.rb`.
- Review: none, no lenses launched.
- Verification: full `bin/rails test` green (7532 runs), `test/system/duels_test.rb` green, rubocop, packwerk, `zeitwerk:check`, prettier, stylelint, ESLint and `script/check_*` clean, except `check_package_todo`, which already fails at the baseline because the branch is behind `origin/develop`'s lowered counts (no `package_todo.yml` touched).
- Deferred: the recent duels' spoken names do not say how a duel ended nor its score; the "Règles du duel" link under the record is absent; the challenge sheet's deferred copy still says "per shot"; the deck reasons still say "a deck of 8 cards".
