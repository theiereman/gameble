# Validation Report — gameble, social 1.5

- **DESIGN.md:** `DESIGN.md`
- **EXPERIENCE.md:** `EXPERIENCE.md`
- **Run at:** 2026-12-02
- **Lenses:** coherence, accessibility (author's pick)

## Overall verdict

The squad, war, crest, trade thread and staff queue material follows squad-wars.md, CAP-55 to CAP-58 and the author's variant picks, with no critical finding. Three late author decisions (name rules, war capsule colour, accepted assumptions) and two contract rules (the tiebreak, the 2-active-member pairing minimum) had not reached the spines, and the desktop trade thread layout reads three ways.

Colour holds: every new text pair passes from the token hexes (lowest 5.98:1), and front states are words, never colour alone. The accessibility gaps are behavioural: the phone thread sheet silences live messages, war figures lack spoken wording, member counters need real tables, and focus is undefined after about ten new actions.

## Findings by severity

### Critical (0)

### High (6)
**Coherence** — Tiebreak (capsules, then fees) missing; a war won on it would read "1 – 1" over a win.
**Coherence** — Squad name rule (3–24 characters, unique ignoring case) not in either spine: no label, counter or refusal copy.
**Coherence** — War capsule colour: gold is the daily capsule's hex; no emblem. Needs the author's choice.
**Coherence** — Desktop trade thread layout contradicts itself across EXPERIENCE, DESIGN's thread entry and the Layout table; "◀ LISTE" on desktop undefined.
**Coherence** — Pairing minimum (2 active members) missing; a one-member squad sees "Pas d'adversaire" with no reason.
**Accessibility** — Phone thread sheet (modal dialog) makes the page-level live region silent; the thread needs its own region (WCAG 4.1.3).

### Medium (22) / Low (19)
See the reviewer files: coherence M and L items; accessibility M1–M13 (spoken wording for scores, real tables, tab semantics, VISIBILITÉ applied on arrow, row menu naming, focus after actions, focus in destructive confirmations, silent send and rate limit, placeholder-only label, sheet with keyboard up, 320px/200% overflow, 44px touch floor, picker non-text contrast) and lows.

## Reviewer files
- `review-social-coherence-2026-12-02.md`
- `review-social-accessibility-2026-12-02.md`
