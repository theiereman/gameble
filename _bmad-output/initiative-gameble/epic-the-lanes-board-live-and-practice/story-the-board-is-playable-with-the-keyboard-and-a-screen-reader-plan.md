---
title: 'The board is playable with the keyboard and a screen reader'
type: 'feature'
ticket: '13'
created: '2026-12-10'
status: built
baseline_revision: '30e27884b577e3ddaff6bea7e35b4d361aaf6265'
route: 'oneshot'
route_source: 'plan'
review: 'none'
review_source: 'pinned'
lenses_ran: []
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/AGENTS.md'
warnings: []
deferred:
  - 'A focused lane card does not stay focused through a reveal: the staged board replaces the lanes, so focus goes to the first hand card, not to the lane placing button, which is hidden while no card is held.'
  - 'On a narrow phone the practice deck note and the draw pile count keep their one-line ellipsis, because wrapping them makes the 360 by 640 board scroll.'
---

<intent-contract>

## Intent

**Problem:** The lanes board lacked parts of the accessibility floor of duels that cross the earlier stories.

**Approach:** Follow `ux-gameble/EXPERIENCE.md`, Accessibility Floor (Duels) and Focus after each step.

</intent-contract>

Route: oneshot, one board and its existing partials and controller.

## Auto Run Result

- Reading order: heading, opponent region, Colonnes toolbar, lanes, player region, journal; both regions named with the score, the opponent's ending with the ready state.
- One tab stop a lane with arrows across both sides; focus on the heading when a duel opens, on the card laid after placing, kept on RÉVÉLER once pressed, then on the first hand card when the next turn opens.
- One hidden status sentence a resolved turn, and the empty-turn warning in a second status region.
- Figures read as words (turn, budget, plus and minus, seconds, head-to-head); long names wrap instead of being cut; 8 px between the other hand's entries.
- Two changes to earlier behaviour: focus no longer moves to the next hand card after placing, nor to the hand on RÉVÉLER.
- Test fix: the phone sheet test taps whichever side holds a card, since the bot can wear out the player's card.
- Review: none, as asked.
- Verification: full `bin/rails test` (one expectation of the secrecy test updated after it, rerun alone), `npm run test:js`, the three lanes system test files, rubocop, packwerk, zeitwerk, i18n-tasks, `script/check_*`, format, lint and typecheck.
