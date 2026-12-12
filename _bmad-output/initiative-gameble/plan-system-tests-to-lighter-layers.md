# Plan — system tests only where nothing lighter can do the job

Approved by the author on 2026-12-09. The per-test inventory (class, real need, existing lighter coverage, target, flakiness) was produced on that day and is kept outside the repository at `tmp/system-tests-plan/system-tests-inventory.md` in the author's checkout.

## Why

258 system tests in 83 files (~9,900 lines) run only in CI, take ~390 s wall time on two workers, crash a developer machine when run together, and hold every flaky test seen in the CI history. About 64 of them need a real browser; the rest assert server HTML (a controller test does that), browser logic with no DOM (a vitest test of the lib module), or a Stimulus controller's DOM behaviour (a vitest test in happy-dom). 66 are already fully covered by a lighter test.

## Target

| Need | Layer |
| --- | --- |
| Server HTML, redirects, flashes, Turbo Stream responses, authorization | controller / integration test |
| Logic that runs in the browser without the DOM | vitest, node environment, `app/frontend/lib/*.test.ts` |
| A controller's behaviour on its real markup | vitest, happy-dom environment, mounted on a fixture from `test/frontend_fixtures/` |
| Measured layout or CSS, scrolling, focus across a navigation, Turbo Drive visits and back/forward, view transitions, real pointer drags, the service worker or offline, the clipboard, an ActionCable broadcast reaching an open page, one smoke journey per major screen | system test |

## Infrastructure (batch 0)

- `vitest.config.ts`: two projects, `unit` (node, `lib/**`) and `dom` (happy-dom, `controllers/**`, `app/frontend/test/**`) with a setup file that stops the Stimulus application, empties the body, restores timers, globals, mocks and storages after each test.
- `app/frontend/test/` helpers: `mount(html, controllers | "all")` (through `serverTemplate`; `"all"` registers every controller like the entrypoint, needed for screens wired by outlets), `fakeFetch(routes)` with the CSRF meta tag, `fakeTurbo()`, polyfills happy-dom lacks (popover, a hand-fired `IntersectionObserver`, `matchMedia`, `scrollIntoView`, instant `getAnimations`/`animate`, geometry), fake timers including `performance` and `requestAnimationFrame`.
- Real server markup: `assert_html_fixture(name, selector)` in `test/support/html_fixtures.rb`, usable in controller and component tests. It extracts the controller's root node, normalises the authenticity token, random record tokens and Vite asset paths, and compares with `test/frontend_fixtures/<name>.html`; `HTML_FIXTURES=write` rewrites the file. Vitest imports the fixtures with `?raw`. A markup change that a fixture does not follow fails `bin/rails test`, and the diff shows in review.
- `config/ci.rb` runs `npm run test:js`.
- Proven on two conversions: the shell toast and the capsules tab badge.

## Batches

1. Delete the 66 tests already fully covered, re-checking each cited lighter test in the same change.
2. Move what only asserts server HTML to controller tests, then delete the system test: mostly the market (57 → 13), plus the server gaps found by the inventory (the market content the booster page sends, the extra figures and history a bid's stream replaces, cancelled-bid and withdrawn-listing rows, the capsules tab badge, a friend profile's head-to-head and a public profile's wins and losses, a sale backed by an order in the feed).
3. The flaky ones first, to happy-dom vitest: copy and collection filters (debounce under fake timers), the trade board on its real markup, the custom set editor, listing fields, the live refresh holding an open dialog.
4. The booster: a fixture of `boosters#show`, `mount("all")`, fake fetch, fake timers and animations; 24 system tests down to about 6.
5. The rest (duels, decks, native, Me, menu theme, bell, hub, countdown) to their layer, and the remaining system tests merged into one journey per screen, keeping the real drags of the practice duel and the native safe area.

## Rule for AGENTS.md (with batch 0)

Write a system test only for what needs a real browser: measured layout or CSS, scrolling, focus across a navigation, Turbo Drive visits and back/forward, view transitions, real pointer drags, the service worker or offline, the clipboard, an ActionCable broadcast reaching an open page, and one smoke journey per major screen. Assert server HTML, redirects, flashes and Turbo Stream responses in a controller test; logic in a vitest test of its lib module; a controller's DOM behaviour in a happy-dom vitest test mounted on a fixture from `test/frontend_fixtures/`. Never hand-edit those fixtures; regenerate them with `HTML_FIXTURES=write bin/rails test <file>`.

## Where it stands (2026-12-13)

Batches 1 to 5 are done, the duel and deck screens included: 258 system tests are down to 88, 18 of them on the duel and deck screens (59 before their conversion).

### Duels and decks

| File | What keeps it in the browser |
| --- | --- |
| `live_duel` (1) | The challenge dialog pushed over the friend's screen and both boards opening from the broadcast; the resume link shown on a phone and a desktop |
| `lanes_duel` (3) | Desktop layout and text size, real drags with a turn laid out by keyboard and pushed to both seats, focus under real keys, the result and rematch in both seats |
| `lanes_phone_duel` (4) | Fit, target size and text size on phones, the sideways and undersized layouts, a card taken back by a real drag |
| `lanes_practice_duel` (2) | A duel by the keyboard alone, and a Turbo visit ending it where a reload does not |
| `lanes_deferred_duel` (1) | No scrolling on a small phone, the unseen turn played once across visits |
| `duel_counters` (1) | The badge, the bell and the capsule counter moved by broadcasts |
| `duel_tutorial` (1) | The dialog's focus, the video loading and no horizontal overflow |
| `duel_record` (1) | The last duels laid out under the record on a phone and a desktop |
| `duels` (2) | The journey from the DUELS tab through building and deleting a deck; the trades sub-tabs, their focus across a visit and their absence on a desktop |
| `deck_editor` (2) | Real pointer drags; the warning before a Turbo visit leaves unsaved changes |

### Other screens

The 70 outside them stay above the 64 the plan guessed for all screens. Each needs one of the browser behaviours of the rule below, or is the one journey of its screen:

| What keeps it in the browser | Files |
| --- | --- |
| An ActionCable broadcast reaching an open page | `live_updates`, `bell` (1), `capsule_flow` (1), `landing_live_feed`, `feed_reactions`, `market_badges`, `market_outbid`, `market_live_annonce`, `market_shop` |
| Measured layout or CSS, scrolling | `bank_counter`, `booster` (part), `card_preview`, `rarity_aura`, `settings`, `native_app`, `custom_sets` (phone unfold), `market_rules_pages`, `market_exchange`, `market_entrust` (phone, dock), `market_orders` (phone), `menu_theme_picker` |
| Turbo visits, Back, the page cache, a morph refresh | `booster_reserves`, `bell` (1), `card_detail`, `library`, `bottom_sheet`, `hub`, `me_page`, `market_sales`, `shell`, `trade_suggestion_boards` |
| One journey per screen, with focus across a navigation | `trades`, `friends`, `goals`, `goal_orders`, `grand_inventory`, `brotherhood_set`, `custom_sets` (editor), `pioneer_ranking`, `capsule_flow`, `booster`, `chart_publication`, `market`, `market_bidding`, `market_bids`, `market_listing`, `market_entrust`, `market_confier_wanted`, `market_orders`, `steam_sign_in_flow` |

The share sheet left the browser although the plan's list names the clipboard: its test stubbed `navigator.clipboard` and `execCommand`, so happy-dom proves the same.
