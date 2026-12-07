---
title: 'The stylesheet of the 43 themes, generated from the set backs'
type: 'feature'
ticket: '2'
created: '2026-12-07'
status: 'built'
baseline_revision: '36d750380185f2b00e1f0513ecf34c5efbc95f0b'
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

**Problem:** A menu theme recolours the accent, the panel lines and the primary button, but no stylesheet states the colours of the 43 themes, and nothing checks that a theme keeps its text readable.

**Approach:** An export script derives each theme's colours from the two colours of its set back and writes one generated stylesheet, `app/frontend/styles/menu-themes.css`, imported right after `tokens.css`. The script refuses a theme under the contrast floor and has a `--check` mode, as the pixel art export has.

## Boundaries & Constraints

**Always:**
- Selectors are attribute selectors with no element name: `[data-menu-theme="<key>"]` sets `--color-accent`, `--color-accent-hi`, `--color-accent-press`, `--color-primary` and `--color-primary-hover`; `--color-on-accent` and `--color-on-lime` never change.
- The accent is the back's primary colour, or its secondary for the 18 themes the epic lists; the button is the back colour the accent does not use, `#4096cb` or `#df6964` for the seven dark blue and red themes, the original green for city_builder, war, medieval and idle. These exceptions are one table in the script, keyed by theme key.
- One shared rule `[data-menu-theme]` derives the three line colours by `color-mix` from `var(--color-accent)` over the ground colour, and restates the tokens of `tokens.css` built on a themed token so they resolve on the element carrying the attribute.
- One rule `[data-menu-theme="default"]`, after the shared rule, restores the original value of every token a theme changes, read from `tokens.css`.
- The stylesheet passes prettier, stylelint and the 500-line limit.

**Never:** a change to `tokens.css` values, `set_back_designs.mjs`, a back image, Ruby application code, views, locales or the picker; a second catalogue of theme colours; a hand edit of the generated stylesheet; splitting it over several files.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Export | the 43 theme backs and `tokens.css` | the stylesheet is written, prettier-formatted; a second run changes nothing | No error expected |
| Check, up to date | `--check`, committed stylesheet equal to the output | exit 0 | No error expected |
| Check, stale | `--check`, stylesheet differs or is missing | exit 1, names the file | Message says to run the script |
| Secondary accent | one of the 18 listed themes | accent = back's secondary | No error expected |
| Dark blue or red theme | metroidvania, pirates, strategy; horror, racing, fighting, hack_and_slash | button `#4096cb`; `#df6964` | No error expected |
| Green button kept | city_builder, war, medieval, idle | button and hover = the original tokens | No error expected |
| Under the floor | a back whose accent, a shade, the text on an accent fill, the text on the button or its hover, or bright text on the line is under 4.5:1 | nothing written, exit 1 | Names the theme and the pair |

</frozen-after-approval>

## Code Map

- `script/pixel_art/set_back_designs.mjs` -- `SET_BACK_DESIGNS`: 43 entries of `kind: "theme"` with `key`, `primary`, `secondary`; the same keys as `Game::CardBacks::THEME_KEYS`. Read only.
- `script/reaction_icons/export.mjs` -- the model of an export script: usage header, `--check`, `differs:` and `Run ... and commit the result.` messages.
- `app/frontend/styles/tokens.css` -- the originals (`--color-accent #66c0f4`, `-hi #b5e2ff`, `-press #8fd3ff`, `--color-primary #7aa60a`, `-hover #beee11`, lines `#2a475e`, `#1f3346`, `#2a6f9a`), the seven grounds, `--color-on-accent`, `--color-on-lime`, `--color-text-bright`, and six tokens built on a themed token with `var(...)`.
- `app/frontend/entrypoints/application.css` -- the only entrypoint; imports `tokens.css` first.
- `app/frontend/lib/themed-colour-tokens.test.ts` -- already exempts `styles/menu-themes.css`; scans `lib` and `controllers`, not `script/`.
- `tsconfig.json` -- no `allowJs`: a `.test.ts` importing a `.mjs` needs a `.d.mts` beside it.
- `test/lib/reaction_icons_export_test.rb` -- the model of the Ruby test (`Open3.capture2e("node", ...)`).
- `.prettierrc.json` (120 columns), `.stylelintrc.json` (`stylelint-config-standard`: short hex where possible).

## Tasks & Acceptance

**Execution:**
- [x] `script/menu_themes/themes.mjs` -- the theme backs, the exceptions table, the shade and line rules, the contrast pairs, and the stylesheet text; throws with the failing theme and pair -- the derivation a test can import.
- [x] `script/menu_themes/themes.d.mts` -- the module's types -- `tsc` reads the vitest suite.
- [x] `script/menu_themes/export.mjs` -- reads `tokens.css`, formats with prettier, writes or `--check`s -- the command.
- [x] `app/frontend/styles/menu-themes.css` -- generated by the script, committed.
- [x] `app/frontend/entrypoints/application.css` -- import the stylesheet right after `tokens.css` -- same specificity as `:root`, order decides.
- [x] `app/frontend/lib/menu-themes.test.ts` -- the matrix rows on the derivation.
- [x] `test/lib/menu_themes_export_test.rb` -- `--check` passes; the rules are exactly `THEME_KEYS` and `default`; a second export changes nothing; `--check` fails on a stale and on a missing stylesheet.
- [x] `AGENTS.md` -- one policy line naming the generated stylesheet and its command.

**Acceptance Criteria:**
- Given an element carrying `data-menu-theme="rpg"` inside a root carrying another theme, when it renders, then its accent, button, lines and panel borders are rpg's.
- Given a tile carrying `data-menu-theme="default"` inside a themed root, when it renders, then its accent, button and lines are the original ones.

## Implementation Notes

- Implemented directly in this session, no implementation subagent. No suite was run; the coordinator runs them. The export script and its `--check` were run, and prettier, stylelint, `script/check_file_sizes` and `script/check_planning_references` on the touched files only.
- Hover and pressed shades: a mix with white in sRGB, 52% white for `--color-accent-hi` and `--color-primary-hover`, 27% for `--color-accent-press`. On the original accent `#66c0f4` they give `#b6e1fa` (today `#b5e2ff`) and `#8fd1f7` (today `#8fd3ff`); on the original button `#7aa60a` the hover rule gives `#bfd489` (today `#beee11`, which is not a mix with white).
- Lines: `color-mix(in srgb, var(--color-accent) N%, var(--color-ground))` with 32% for the line, 20% for the soft line, 54% for the deep line. On the original accent: `#28485c` (today `#2a475e`), `#1d3242` (today `#1f3346`), `#3c6f8d` (today `#2a6f9a`; L* 44.59 against 44.51, the nearest whole percent).
- Lowest contrasts over the 43 themes: accent on a ground 5.16 (roguelike, space, rpg, mystery on `--color-panel-raised`); its hover shade 9.24 and its pressed shade 7.01 on the same ground; text on the accent 6.36, on its hover shade 11.38, on its pressed shade 8.63 (the same four themes); text on the button 5.42 (horror, racing, fighting, hack_and_slash), on its hover 10.39; bright text on the line 6.12 (pirates, fighting, medieval, walking_simulator).
- The six tokens the shared rule restates are found in `tokens.css` by their `var(...)` of a themed token, not listed by name: a new one is restated at the next export and `--check` fails until then.
- The generated stylesheet has 372 lines.
- The refusal was tried on the module with a darkened back colour (the vitest suite does the same); the command line was tried by hand for `--check` on an up to date, a stale and a missing file, a second export, and `--out` without a path.
- The vitest suite's assertions were tried once with a throwaway node script over the same module; the new test file was type-checked alone with the project's compiler options.

## Review Triage Log

### 2026-12-07 — Review pass (one quick lens over the epic's four stories, after integration)
- verdicts: 2 findings — high 0, medium 1, low 1, false 0, maybe-false 0
- findings:
  - `[medium]` `[defer]` Six themes outside the 18 exceptions take an accent that is an interface colour: souls_like, fps and shoot_em_up the alert orange, third_person_shooter, survival and post_apocalyptic the bronze tier colour; war's accent, as horror's, is the danger text colour. The table matches the list the author approved — for the author's review of the themes on real screens.
  - `[low]` `[patch]` A tile carrying one theme inside a root carrying another, and the default tile inside a themed root, had no rendered test — the picker's system test now reads the sample's computed colour on the default and horror tiles while rpg is worn.

## Design Notes

- Assumption: the route is pinned to `full` and the plan left `in-review`; the checkpoints were answered from the epic, as the author approved on 2026-12-07.
- Assumption: the button's hover shade uses the accent's hover rule (52% white) rather than a rule of its own: one fewer undrawn constant for the author to judge.
- Assumption: the four themes that keep the green button keep its original hover shade too, read from `tokens.css`; zombies, whose back primary equals the original green, gets the derived hover like every other theme.
- Assumption: "the ground colour" the lines mix over is `--color-ground`; it lands nearest today's line colours on the original accent.
- Assumption: "bright text on the derived line colour" is checked on `--color-line` only. The soft line is always darker. No text is drawn on the deep line (gauge bands, progress bars, a 25% hover veil); bright text on it would be under 4.5:1 for 22 themes (lowest 2.96) and is 4.67 today.
- Assumption: the contrast of a line is computed on the mix rounded to 8-bit channels; the browser's unrounded mix differs by under 0.01.
- Assumption: the script takes `--out <file>` as the two other export scripts take `--out <dir>`, so the Ruby test can try a stale and a missing stylesheet without touching the committed one.
- Assumption: a themed token that `tokens.css` no longer states as a six-digit colour stops the export, rather than writing `undefined` into the default rule.
- The exceptions table holds one entry per theme whose accent is the secondary colour; its value names the button (the lighter blue or red, the back's primary, or the original button).

## Verification

**Commands:**
- `node script/menu_themes/export.mjs --check` -- expected: `43 menu themes up to date`
- `npx vitest run app/frontend/lib/menu-themes.test.ts` -- expected: all pass
- `bin/rails test test/lib/menu_themes_export_test.rb` -- expected: 4 tests pass
- `npm run lint:css && npm run format:check && npm run typecheck` -- expected: clean
- `script/check_planning_references && script/check_file_sizes` -- expected: clean
