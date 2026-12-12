---
title: 'A challenge button on each friend of the friends list'
type: 'feature'
ticket: ''
created: '2026-12-04'
status: 'built'
baseline_revision: 'd7fd7c426eeb25d1b9132c02a6ab9583e2450c5c'
route: 'oneshot'
route_source: 'pinned'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A friend can only be challenged from the Duels screen; the friends list offers no way to start a duel.

**Approach:** Put a challenge button on each friend who can duel; it opens the Duels screen with the challenge sheet open on that friend.

</frozen-after-approval>

## Implementation Notes

Oneshot. The token reaches the sheet through the flash and a redirect, so the URL stays clean and a live refresh does not reopen the sheet. An offline friend opens the sheet on the deferred mode.

## Review Triage Log

- low, rejected: with no complete deck the button lands on the Duels screen, which says why no challenge can be sent.
- low, rejected: with a live challenge already waiting the sheet shows it, as the Duels screen does on every visit.
- low, patched: an oversized `friend` parameter could overflow the session cookie; it is truncated.
- medium, patched: the picked friend could be out of view in a long list; it now comes first.
