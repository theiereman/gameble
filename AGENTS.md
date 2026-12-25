<!-- bmad:context -->
<!-- Verified 2026-10-07 against 3d62a7c. Managed by bmad-project-context; edits inside this block are replaced on refresh. Keep anything you want preserved outside the markers. -->

## gameble

A free web trading card game where every card is a Steam game. Rails 8 with domain code in five packwerk domains under `app/domains/` (`accounts`, `catalog`, `game`, `market`, `steam`), Hotwire with TypeScript Stimulus controllers on every screen, Postgres 18. Planning lives in `_bmad-output/initiative-gameble/`: the spec, the architecture (`architecture-gameble/architecture-gameble.md`, which holds the reasons behind the rules below) and the UX (`ux-gameble/`).

## Policy

- Never write planning ids in code, tests, config or migrations: no AD-n, CAP-n, R-n, story n.n, epic n, DESIGN.md or EXPERIENCE.md. A reader of the code does not have those documents.
- Write code that reads without comments: carry intent in names, extracted methods and objects. Comment only an external constraint the code cannot state (a Steam API limit, a browser bug), in one line.
- Write all repo text in English, whatever language the conversation is in; French belongs only in `config/locales/fr.yml`.
- Work on `develop` or a branch cut from it; never push or merge to `main`, which is the author's production release.
- Before starting any work, run `git fetch origin` and bring local `develop` level with `origin/develop`. Other sessions, local and cloud, change it, and the ticket you are about to build may already be built. If local `develop` has diverged from `origin/develop`, stop and reconcile before building.
- Unless the session works for the author (GitHub user `theiereman`), work on a branch cut from `develop` and finish by opening a pull request to `develop`; never push to `develop`. The author reviews and merges.
- Never commit `config/*.key`.
- Never hand-edit `app/frontend/images/pixel/`; run `node script/pixel_art/export.mjs` (`--check` verifies).
- Never hand-edit `app/frontend/images/reactions/`; run `node script/reaction_icons/export.mjs` (`--check` verifies).
- Never hand-edit `app/frontend/styles/menu-themes.css`; run `node script/menu_themes/export.mjs` (`--check` verifies).
- The iOS and Android apps look and behave as alike as possible, always: a change to one native shell (`mobile/ios`, `mobile/android`) is made in the other in the same piece of work, with the same measures, colours, lettering, durations and easings. Never keep a platform's own look (Liquid Glass, Material) where the other app cannot have it.
- Never edit a plan's `<frozen-after-approval>` block or settle an entry in `pending-approvals.md`; only the author does.

## Rules that break other files

- Write only through an operation (`ApplicationOperation`, named `Domain::VerbNoun`, returning `Success` or `Failure(:code)`); controllers, jobs, handlers and components never write a model, and read through the domain's queries.
- An operation publishes one event inside its transaction; handlers run in that transaction and never publish.
- A GET never writes: GET actions run on the reading role with writes prevented (`ApplicationController`); put the write behind a POST or a job. The one exception is `DevSignInsController`, whose routes exist only in development; `ReadOnlyGuardExceptionsTest` closes that list, and `GetEnqueueGuard` (test helper) fails a GET that enqueues a job it does not name.
- Jobs are enqueued only after commit; broadcasts go through a job, never inside a transaction.
- Never expose database ids in URLs, HTML, JSON, DOM ids or stream names; use tokens.
- Give every controller action a Pundit policy.
- Find a player's record through a query scoped to the current player (`TradesOf.find(current_player, token)`): the policy only gates the action, and an unscoped lookup is the bug.
- Put every string in both `en.yml` and `fr.yml`; the locale is the first URL segment. `i18n-tasks` cannot see dynamic `errors.<domain>.<code>` keys, so add both by hand.
- Domain dependencies follow the architecture diagram (Game → Catalog, Accounts; Market → Game, Catalog, Accounts; Steam → Catalog; no domain → web layer; the core asks the market only through `Game::MarketPort`); `bundle exec packwerk check` fails otherwise.
- A domain's tests live in `app/domains/<domain>/test` and may use that domain's internals; one that reaches a domain its package does not depend on, or the web layer, stays in `test/` (`test/domains/<domain>`). `bin/rails test` runs both.
- Use another domain only through its queries, operations, events and values; its models, jobs, handlers and clients are private (`enforce_privacy` in each `package.yml`). Never add to a `package_todo.yml`: `script/check_package_todo` fails when the entries outnumber those of `origin/develop`; `bundle exec packwerk update-todo` only after a fix lowered them. Another domain's data is read through its read-only query relations and changed only by its operations: `script/check_cross_domain_writes` refuses a write method chained on another domain's constant.
- A domain reads another domain's tables through that domain's queries and relations, never by naming its tables in raw SQL: `script/check_cross_domain_sql` refuses any new name, and when you remove some, `--update` lowers the allowance in `config/cross_domain_sql.yml`.
- Call an operation from another operation as `step Other.new.call(...)`, never `.value!`, `.value_or` or a result left unused, which drop its Failure: `script/check_operation_steps` refuses it, and `config/operation_steps.yml` lists the calls that skip it on purpose.
- Never add React or build markup in script: the server renders HTML, and controllers clone server-rendered `<template>`s. A rich screen has one root controller holding its state module from `app/frontend/lib/<screen>.ts`, children talk to it by `dispatch`, and it drives them through outlets.
- A screen talks to the page chrome only through the `gameble:*` events declared in `app/frontend/lib/events.ts`, and to browser storage only through `lib/storage.ts`; server HTML carries no `style` attribute. `script/check_markup_apis` refuses script that builds markup (`createElement`, `innerHTML`, `srcdoc`...) and `script/check_screen_boundaries` refuses chrome selectors and direct storage; their allowances are `config/element_builders.txt` and `config/screen_boundaries.txt`: shrink them, never grow them.
- Every button, filter, sort, segmented choice and icon button has the same height (`--space-button-height`) and the same lettering (`--font-key`), set once in `app/frontend/styles/key.css`: never give one its own `height`, `min-height` or `font`, in a component, a screen or a media query.
- An action that opens the rest of a preview (a full list or screen: "see all", "open the feed") is a `ButtonComponent` with `variant: :link`, never a filled button.
- Make schema changes expand/contract (strong_migrations): a concurrent index in its own migration, a check added then validated in a second one.

## Running and verifying

- Start Postgres with `docker compose up -d`; it listens on 5433, not 5432.
- Run `npm install` before `bin/rails test`: the Ruby suite builds the Vite assets first and aborts without them.
- Write a system test only for what needs a real browser: measured layout or CSS, scrolling, focus across a navigation, Turbo Drive visits and back/forward, view transitions, real pointer drags, the service worker or offline, the clipboard, an ActionCable broadcast reaching an open page, and one smoke journey per major screen. Assert server HTML, redirects, flashes and Turbo Stream responses in a controller test; logic in a vitest test of its lib module; a controller's DOM behaviour in a happy-dom vitest test mounted (`app/frontend/test/`) on a fixture from `test/frontend_fixtures/`, written by `assert_html_fixture` from the server's real markup. Never hand-edit those fixtures; regenerate them with `HTML_FIXTURES=write bin/rails test <file>`.
- Put a new test in the one layer that owns what it asserts, and never repeat it in another: an operation's rule in its domain's tests and not again in a controller test; a policy's role decisions in `test/policies`; the request client's CSRF and refusal handling in `lib/request.test.ts` and not in each wrapper. Do not write a "GET writes nothing" test: the reading role and `GetEnqueueGuard` already fail it. Several cases of one branch are one table-driven test. `script/check_test_placement` refuses a test no run picks up (a `*_test.rb` outside `test/` and `app/domains/*/test`, a vitest file no project in `vitest.config.ts` includes), a browser test outside `test/system`, and a web-layer test inside a domain; CI splits the Rails tests into shards with `script/ci_test_shard`, which picks up new files by itself.
- Run the system tests of what a change touches (`bin/rails test test/system/<file>.rb -n /name/`), not the whole suite: `bin/rails test` skips them, and CI runs them all every night on develop and on each release candidate. A system test that fails at random is a defect: fix it or remove it, never retry or skip it.
- `bin/ci` skips `zeitwerk:check` and system tests; run `bin/rails zeitwerk:check` as well.
- `bin/ci` and the CI workflow refuse a badly formatted frontend file (`npm run format:check`; `npm run format` fixes it), a CSS lint error (`npm run lint:css`), a TypeScript lint error (`npm run lint:js`; ESLint lives in `tools/eslint` because typescript-eslint does not support the TypeScript 7 of the root), a planning id in the code (`script/check_planning_references`) and a source file over its size limit (`script/check_file_sizes`: 400 lines for Ruby and TypeScript, 500 for CSS, 300 for ERB and JavaScript, tests exempt); run them on what you touch.
- Run packwerk as `bundle exec packwerk check`; there is no binstub.
- After a migration, regenerate `db/schema.rb` from the migrations as CI does, on Postgres 18: `RAILS_ENV=test SCHEMA=tmp/migrated_schema.rb bin/rails db:drop db:create db:migrate && cp tmp/migrated_schema.rb db/schema.rb`, then commit the diff. A plain `db:migrate` on an empty database loads the existing `db/schema.rb` instead of running the migrations. Never hand-edit or hand-merge it; CI fails on any drift.

## Known pitfalls

- In system tests, assert timing-dependent state with retrying Capybara matchers, never a one-shot read, and restore anything a test changes globally (window size); four flaky-test fixes came from this.
- French plural keys need a `zero` form.
- Never name a model in a test class body (a constant such as `TABLES = [ Game::Pack ]`): it loads `ApplicationRecord` before the parallel workers fork, a worker's GET then writes unprevented, and `ReadOnlyRequestsTest` fails only in the full parallel run. Name models inside methods.

<!-- /bmad:context -->

## Design system

Build and restyle every screen and every mockup from `docs/design-system.md`: page widths, the top bar, where headings go, the shared components (panel, tile, tabs, sort, dock), and its Copy section, which allows no subtitle, lead or hint by default. Read it before touching a view or a stylesheet; where a screen disagrees with it, change the screen, not the rule.
