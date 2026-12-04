---
title: 'First duel feedback: card figures, live shot time, deck choice when challenged, history scores'
type: 'feature'
ticket: ''
created: '2026-12-04'
status: 'built'
baseline_revision: '0aff1b3b65f9ceb683200d7afb277e70f831df93'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** First player feedback on duels in production: attack and defence show on every card, even outside duels; live shots leave too little time; the challenged player cannot choose their deck; the scores in the latest duels list mean nothing now; the duel board forces a scroll on screens smaller than 1440p.

**Approach:** Draw attack and defence only on duel and deck screens, give a live shot 30 seconds, offer the deck choice on a received challenge, show only the outcome in the latest duels list, and fit the desktop duel board in shorter windows.

</frozen-after-approval>

## Implementation Notes

Oneshot: each change is small and reuses existing pieces (AcceptChallenge already takes a deck token; the challenge deck fieldset exists). The history scores and the board height were added by the author during implementation. Board measured in headless Chrome at 1366x650, 1536x730, 1920x960: no scroll, before and after aiming. ButtonComponent gained `form:`; the collection-grid duel values system test was removed with the behaviour it covered.

## Review Triage Log

- high, patched: accept ignored the chosen deck; the controller now passes `deck_token`, covered by a controller test.
- medium, patched: the duel log cards lost attack and defence; `duel_log_card` now asks for the duel face.
- low, rejected: initial focus no longer on Accept; the scrolling dialog body already preceded it and took focus in headless Chrome.
- medium, deferred: spec and duel rules still say 8 seconds.
