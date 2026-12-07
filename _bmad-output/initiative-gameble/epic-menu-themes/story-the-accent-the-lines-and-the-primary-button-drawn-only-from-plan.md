---
title: 'The accent, the lines and the primary button drawn only from their tokens'
type: 'refactor'
ticket: '6'
created: '2026-12-07'
status: 'built'
baseline_revision: 'e1f83f9fd68ee91e4b0a6619fe73cf9ea0ebefbc'
route: 'full'
route_source: 'pinned'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** A menu theme will override the accent tokens, the three line colour tokens and the two primary button tokens on an element carrying `data-menu-theme`. Today five composite tokens hold the line colours as literals, the duel hit banner flashes in `--color-primary`, and nothing stops a stylesheet or script from writing one of those colours raw, so a theme would leave parts of the interface in the original colours or recolour a part it should not.

**Approach:** Build every composite token of `tokens.css` on the colour token it draws, give the duel hit flash its own token, and add a test that refuses an accent, line or primary button literal outside the sheets that set the tokens, apart from an allowlist it names. No colour on screen changes.

## Boundaries & Constraints

**Always:** every value resolves to the colour it has today. The standard capsule's blue, particle and spark colours, chart series, rarity, tier, picoin gold and success colours are not the accent: they keep their literals or tokens, and where one equals a themed colour the test allowlists it with its file.

**Never:** a theme rule, a `data-menu-theme` selector or a generated stylesheet (the next entry); a change to Ruby, views, locales, migrations, the pixel art or the reaction icons.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| New raw literal | a non-test file under `styles`, `lib` or `controllers` writes a themed colour as hex or `rgb()`/`rgba()` | the test fails and names the file and the colour | No error expected |
| Allowlisted use | the file and colour are in the test's allowlist | the test passes | No error expected |
| Stale allowlist | an allowlisted file no longer holds the colour | the test fails | No error expected |
| Sheets that set the tokens | `tokens.css` or the generated theme stylesheet | not scanned | No error expected |
| Token built on a literal | a token of `tokens.css` other than the nine themed ones and the named chart, rarity and duel tokens holds a themed colour | the test fails | No error expected |

</frozen-after-approval>

## Code Map

- `app/frontend/styles/tokens.css` -- `--top-bar-rule`, `--ticker-rule`, `--panel-border`, `--panel-soft-border`, `--control-border` hold `#2a475e`, `#1f3346`, `#2a6f9a`; `--release-note-scanline` holds the accent as `rgba(102, 192, 244, 0.035)`. `--color-chart-destroyed`, `--color-rarity-rare`, `--color-rarity-rare-lo` equal a themed colour and stay.
- `app/frontend/styles/duel-shooting.css` -- `@keyframes duel-banner-hit` paints `var(--color-primary)`; the only use of that token outside `.button--primary` (`shell-controls.css`).
- Literals equal to a themed colour elsewhere, all left: `styles/booster-capsule.css` (rays, holo strip, state light), `lib/booster_capsule_timeline.ts` (state light fallback), `lib/booster_sparks.ts` and `lib/duel_reveal.ts` (sparks), `styles/booster-effects.css` (`--celebration-dark` of the folded tier). No other file under `styles`, `lib` or `controllers` holds one.
- `vitest.config.ts` -- `css.include` lists the stylesheets tests may read; every other one is emptied, raw imports included.
- `app/frontend/lib/picoins.test.ts` -- the model for reading sources with `import.meta.glob(..., { query: "?raw" })`.

## Tasks & Acceptance

**Execution:**
- [x] `app/frontend/styles/tokens.css` -- write the five composite tokens on `var(--color-line)`, `var(--color-line-soft)`, `var(--color-line-deep)`; write `--release-note-scanline` as `color-mix(in srgb, var(--color-accent) 3.5%, transparent)`; add `--color-duel-hit: #7aa60a` beside the duel tokens -- the tokens become the only source.
- [x] `app/frontend/styles/duel-shooting.css` -- `duel-banner-hit` paints `var(--color-duel-hit)` -- a theme no longer recolours the flash.
- [x] `vitest.config.ts` -- `css.include` matches every stylesheet of `styles/` -- the test reads them all.
- [x] `app/frontend/lib/themed-colour-tokens.test.ts` -- the test of the matrix -- the entry's verification.

**Acceptance Criteria:**
- Given the stylesheets as committed, when `npm run test:js` runs, then the new test passes and every other test still does.
- Given a screen with panels, controls, the top bar, the ticker, a release note and a duel hit, when it renders, then each computed colour is the one before the change.

## Implementation Notes

- Implemented directly in this session, no implementation subagent, no suite run: the coordinator runs the suites and the review.
- Files touched: the four of the task list and this plan.
- The scan found far fewer raw literals than the entry feared: every accent, line and primary button colour outside `tokens.css` already went through its token; the only ones left are the five allowlisted uses.
- The test's logic was tried once with a throwaway node script over the same files: it finds exactly the five allowlisted pairs and the thirteen tokens.

## Review Triage Log

### 2026-12-07 — Review pass (one quick lens over the epic's four stories, after integration)
- verdicts: 3 findings — high 0, medium 1, low 2, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` The folded tier's celebration took `--color-accent`, so a theme would recolour a tier colour — it now reads the rare rarity's three tokens, the same colours as before; its literal left the test's allowlist.
  - `[low]` `[defer]` The deck stat bars' middle band and the hub's standard capsule count badge are drawn with the accent and follow the theme — for the author's review of the themes on real screens.
  - `[low]` `[reject]` "Each computed colour is the one before the change" has no rendered test — each token now holds a `var()` of the literal it replaced; a rendered comparison would cost more than the risk.

## Design Notes

- Assumption: the route is pinned to `full` and the plan left `in-review` because the coordinator runs the review; the checkpoints were answered from the epic, as the author approved on 2026-12-07.
- Assumption: `--color-on-accent` is among the themed tokens the test watches, with the three accent shades.
- Assumption: the release note's scanline is a tint of the accent, so it follows it; `color-mix` with `transparent` gives the same colour and alpha as the `rgba()` it replaces.
- Assumption: the hit flash keeps today's green as `--color-duel-hit`; its text stays on `--color-on-accent`.
- Assumption: the generated theme stylesheet will be `app/frontend/styles/menu-themes.css`; the test names it in one constant for the next entry to correct.
- Assumption: the capsule's rays, holo strip and state light are the standard capsule's blue; the blue spark of the blast and of the duel pot is a particle colour.
- Assumption: the folded tier's `--celebration-dark: #2a6f9a` is a tier shade, not the control line; it could not be told apart, so it is left, allowlisted and reported.
- Assumption: the pixel art, the reaction icons, `public/errors.css` and the share image composition are outside the entry: the test scans `styles`, `lib` and `controllers` only.
- The composite tokens stay on `:root`: an element below the root that carries a theme inherits the root's resolved composites, so the next entry's stylesheet must restate them wherever it sets the line colours.

## Verification

**Commands:**
- `npx vitest run app/frontend/lib/themed-colour-tokens.test.ts` -- expected: 2 tests pass
- `npm run test:js` -- expected: all pass with the widened `css.include`
- `npm run lint:css && npm run format:check && npm run typecheck` -- expected: clean
- `script/check_planning_references && script/check_file_sizes` -- expected: clean
