- source_plan: `_bmad-output/initiative-gameble/epic-foundation-and-steam-sign-in/story-walking-skeleton-live-in-production-plan.md`
  summary: Deploy gameble to production with Kamal 2 — Dockerfile changes for the Vite build, `config/deploy.yml` and `.kamal/secrets`, the PostgreSQL 18 accessory with its four databases, HTTPS through the Kamal proxy with Let's Encrypt, and the first `bin/kamal setup`, run by the author.
  evidence: Split from story 1.1 on 2026-10-02 at the author's request. There is no production server, no domain and no Cloudflare setup yet; the author will deploy once a working version exists. Story 1.1's Verify and the epic's Done when checks 1, 4 and 6 name production and wait on this work. Author, 2026-10-12: production goes up once everything is built and validated on staging.
  resolved: production deploy is already done (author, 2026-10-28).
- source_plan: `_bmad-output/initiative-gameble/epic-foundation-and-steam-sign-in/story-refactor-sweep-plan.md`
  summary: `config/initializers/omniauth.rb` prepends onto `OpenID::Consumer::AssociationManager`, an internal of ruby-openid 2.9.2, to keep the consumer stateless; a ruby-openid upgrade must re-check it, or the OpenID check can be written inside `Steam` as AD-20 allows.
  evidence: Story 1.6 Implementation Notes and residual risks.
- source_plan: `_bmad-output/initiative-gameble/epic-foundation-and-steam-sign-in/story-refactor-sweep-plan.md`
  summary: The OpenID nonce store relies on `Rails.cache` `unless_exist`, which is not strictly atomic under a race of milliseconds; a table with a unique index in `Steam` would close it.
  evidence: Story 1.6 residual risks; Steam's own check_authentication is a second guard.
- source_plan: `_bmad-output/initiative-gameble/epic-foundation-and-steam-sign-in/story-refactor-sweep-plan.md`
  summary: Links built by route helpers for routes outside the locale scope (`/up`, `/auth/*`, Mission Control) gain a `?locale=` query from `default_url_options`.
  evidence: Story 1.4 and 1.9 residual risks; harmless today, untidy in URLs.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-refactor-sweep-plan.md`
  summary: The seasons page's import check (`Steam::UnfinishedImportRun`) and the publish lock can race: a run started or resumed between the check and `Catalog::PublishSeason`'s lock could write cards after the publication.
  evidence: Story 2.6 review finding 2, rejected (low). It needs two administrator actions in the same instant; closing it needs a lock across `Steam` and `Catalog`, which AD-2 forbids.
- source_plan: `_bmad-output/initiative-gameble/epic-collection-and-sharing/story-refactor-sweep-plan.md`
  summary: The rescore variant of the publish-lock race (epic 2 retrospective, F2): `Steam::RescoreCards.refusal` reads the draft and published seasons without the season lock, so a rescore committed between the seasons page's check and `Catalog::PublishSeason`'s lock lets the publication through; its later pages then find no draft, open draft N+1, and the run spans two seasons.
  evidence: Epic 2 retrospective F2, deferred; recorded by story 4.6. As with the 2.6 entry above, it needs two administrator actions in the same instant, and closing it needs a lock across `Steam` and `Catalog`, which AD-2 forbids.
- source_plan: `_bmad-output/initiative-gameble/epic-collection-and-sharing/story-refactor-sweep-plan.md`
  summary: The AD-5 freeze (a published season's card-seasons, sets and memberships never change) is enforced only in models, by validations and `before_destroy` callbacks; a later bulk write (`update_all`, `insert_all`, raw SQL) could change rarities under owned cards without any error. A database trigger is the option; its frozen columns need design first.
  evidence: Epic 2 retrospective F5, deferred; recorded by story 4.6. `card_season.rb`, `set.rb` and `set_membership.rb` hold the freeze; no migration adds a trigger or check, and the only bulk writes in `Catalog` today, `PublishSeason`'s `update_all` (before the flip) and `PruneDraft`'s `delete_all` (which skips the `before_destroy` callbacks), run on the locked draft only.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-refactor-sweep-plan.md`
  summary: On a run's page, the "Rescore the cards" button reappears only after a full reload once the rescore completes: the polled frame does not hold it.
  evidence: Story 2.8 review finding 4, rejected (low, cosmetic). The run page is reloaded after a calibration anyway.
  issue: GitHub #33, opened 2026-10-12 to be built.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-refactor-sweep-plan.md`
  summary: `Catalog::UpsertDraftCard`'s slug-index race (two new cards taking the same slug at once) has no test of its own.
  evidence: Story 2.2 review finding 6, rejected (low). Handled by the shared `RecordNotUnique` retry loop; a concurrent slug collision is unlikely with one import writer, and the test needs plumbing only.
  issue: GitHub #39, opened 2026-10-12 to be built.
  resolved: PR #40 (2026-10-13) forces the slug collision beneath the real `create_card` in `Catalog::UpsertDraftCard`'s test; issue closed.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-refactor-sweep-plan.md`
  summary: `Catalog::UpsertDraftCard` given texts under both `"en"` and `:en` keeps one silently.
  evidence: Story 2.2 review finding 7, rejected (low). `Steam::CardMapping`, the only caller, builds string keys; a guard would add a branch for no current caller.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-refactor-sweep-plan.md`
  summary: No test makes the real `Catalog::UpsertDraftCard` fail inside its own transaction under `Steam::ImportCardsPage`'s per-card savepoint; the refused-card test uses a double that fails after a real upsert.
  evidence: Story 2.5 review note, rejected (low). The path is covered by the double's rollback and by the reading of dry-operation's ActiveRecord `transaction`.
- source_plan: `_bmad-output/initiative-gameble/epic-packs-and-reveal/story-replacement-packs-and-the-timer-plan.md`
  summary: The attic countdown shows mm:ss only; a pack scheduled more than an hour ahead (test-built or odd data) would read like "1440:00".
  evidence: `app/views/pages/home.html.erb` formats `"%02d:%02d", *@next_pack_in.divmod(60)`; packs made by the replacement rule are never more than ten minutes away (story 3.2 plan, Boundaries).
  issue: GitHub #35 (the packs chip's countdown, where the clock now lives), opened 2026-10-12 to be built.
  resolved: PR #45 (2026-10-13, `_bmad-output/backlog/bug-the-packs-chip-reads-the-countdown-in-total-minutes-1440-00-plan.md`) shows H:MM:SS from an hour on the server-rendered chip and the client tick, through the shared `formatClock`.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-import-hardening-before-season-1-plan.md`
  summary: Two malformed inputs still fail a page after story 2.11: a store title long enough to break the slug's unique index (about 2.7 kB) still fails the cards page that writes it, and a whole Steam answer that is not valid JSON still fails the page that asked for it (retried, then the run fails, as before).
  evidence: Story 2.11 hardens the values inside a well-formed answer (`Steam::RawValue`, `Steam::ReviewPolicy`, `Steam::DetailsPolicy`, `Steam::WebApi`, `Steam::ImportAppListPage`) and leaves the slug index and the JSON parse error out of its scope.
  issue: GitHub #37 (the long title only; the invalid JSON answer stays here), opened 2026-10-12 to be built.
- source_plan: `_bmad-output/initiative-gameble/epic-collection-and-sharing/story-card-detail-plan.md`
  summary: Two low findings of story 4.3, kept for the record: `card_detail_store_url` puts Steam's `l=french` in the web layer (AD-4) and re-encodes an existing query; and a face's link name ("<title>, <rarity>, season n") leaves out the year the face carries as visually hidden text.
  evidence: Story 4.3 review finding 3, rejected (the intent asks for `l=french`, every store URL is a Steam URL, and moving it into `Steam` adds surface for a fork that does not exist), and the face-link half of finding 2, deferred; story 4.6 left both as they are, outside a cleanup.
  issue: GitHub #34 (the face's link name only; `l=french` stays here), opened 2026-10-12 to be built.
- source_plan: `_bmad-output/initiative-gameble/epic-collection-and-sharing/story-public-profile-plan.md`
  summary: A banned player's sign-in still makes the persona lookup's Steam call (nothing is stored; the ban check refuses it after), and sign-in tests that do not stub the lookup report a harmless stub miss (`Faraday::Adapter::Test::Stubs::NotFound`) through `Rails.error.report`.
  evidence: Story 4.4 residual risks and Implementation Notes: `SessionsController#persona_name` runs before `Accounts::SignIn` for every verified Steam id.
- source_plan: `_bmad-output/initiative-gameble/epic-collection-and-sharing/story-fixes-from-the-epic-retrospective-plan.md`
  summary: `Accounts::SignIn` writes the persona name (`update!`) inside the sign-in transaction, so a write that fails (a future validation on `Player`, a check constraint) would roll the whole sign-in back rather than keep the stored name.
  evidence: Epic 4 retrospective O2, deferred (latent: nothing validates `persona_name` today, and `Accounts::PersonaName.clean` leaves no NUL byte). Story 4.7 kept the write where it was.
- source_plan: `_bmad-output/initiative-gameble/epic-collection-and-sharing/story-fixes-from-the-epic-retrospective-plan.md`
  summary: Two small edge cases: `og_locale` reads `OG_LOCALES` with `fetch`, so a third locale added to the routes without its Open Graph name makes every card page a 500; and `SetLabel.for` gives a nil label for a publisher set whose `params` has no `publisher` name.
  evidence: Epic 4 retrospective O5, deferred (the import always sets the publisher name; adding a locale is a deliberate change). The third O5 point, a holder's own `/cards/…` address without preview tags, is resolved by story 4.7: the card's page is the share link and carries them.
  issue: GitHub #36, opened 2026-10-12 to be built.
  resolved: The fix (2026-10-13) makes `og_locale` fall back to the locale's own code and pins `OG_LOCALES` on `I18n.available_locales` with a test; `SetLabel.for` refuses a publisher set without its name and reads nil `params` as an empty hash; the collection's filter chips stop reaching `SetLabel` when the params are absent.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-shell-and-tokens-plan.md`
  summary: Transitional: the packs chip's countdown stops at 00:00 and never refreshes the page (`countdown` controller with `refresh: false`); the new count appears on the next visit or when the hub's own countdown refreshes it.
  evidence: Story 8.1 Design Notes; `app/frontend/controllers/countdown_controller.ts`.
  issue: GitHub #32 (every page but the hub), opened 2026-10-12 to be built.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-architecture-conformance-plan.md`
  summary: Enqueuing from a GET under the read-only role is proven only with the test queue adapter: in development and production Solid Queue writes through `SolidQueue::Record`, its own connection class (`config.solid_queue.connects_to`), which the `reading` role switch on `ApplicationRecord` does not touch. No GET enqueues today; check it in development the first time one does.
  evidence: `test/controllers/read_only_requests_test.rb` ("a GET may enqueue a job") runs on the `:test` adapter; the test environment configures no Solid Queue database.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-architecture-conformance-plan.md`
  summary: No test builds the CSP `report-uri` (Sentry) or the development Vite policy; both are decided at boot. Before reading the report-only release's violations, check once that the deployed response's `Content-Security-Policy-Report-Only` header carries `report-uri https://…/api/<project>/security/?sentry_key=…`. Mission Control's inline scripts will report on every `/back-office/jobs` load meanwhile (administrators only).
  evidence: Story 8.4 review (verification gap); `test/initializers/sentry_test.rb` keeps `SENTRY_DSN` blank in the suite, so the branch never runs.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-tier-names-and-season-numbers-plan.md`
  summary: Contract step for card numbers (AD-28): once `catalog:number_seasons` has run on every database, add a migration making `catalog_card_seasons.number` required for published card-seasons (e.g. a check `rarity IS NULL OR number IS NOT NULL`, added `validate: false` then validated), and drop the nil case of `CardView#number`/`number_label` and the TypeScript `number: number | null`.
  evidence: Story 8.3 shipped the expand step only (nullable column); seasons published before it stay unnumbered until the backfill (pending-approvals.md, "Number the published seasons"). Author, 2026-10-12: no production yet; the contract step waits for it.
  resolved: moved to ticket 27.1 (author, 2026-10-28: do it now).
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-single-card-face-plan.md`
  summary: A phone's long press on a card face inside a link (tome, pack result) may open the browser's link context menu or a text selection after about 500 ms, cancelling the pointer and ending the finger's tilt early; if so, suppress it while a finger tilts (`contextmenu` prevented, `-webkit-touch-callout: none`, `user-select: none` on `.card`).
  evidence: Story 8.6 review (unverified, medium if true): `attachTilt` (`app/frontend/lib/tilt.ts`) handles no `contextmenu` and `.card` sets no callout or selection rule; settle it with a long press on a tome face on an Android Chrome and an iOS Safari device. Author, 2026-10-12: confirmed, a long press selects text on an iPhone.
  issue: GitHub #31, opened 2026-10-12 to be built.
  resolved: `app/frontend/lib/tilt.ts` handles `contextmenu` and the card stylesheet sets `-webkit-touch-callout: none`, both asserted in `tilt.test.ts` (checked 2026-10-28).
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-booster-island-phone-plan.md`
  summary: The phone booster's gestures (the swipe that stores the top card, a tap after the 400 ms guard, the 150 ms tilt hold that is never a swipe, the pile's `touch-action: none` beside the page's panning on the plate, tray and actions) were verified only with synthetic pointer events in headless Chromium; check them on an iOS Safari and an Android Chrome device, with the card zoom (native dialog, Esc or the scrim) and the Légendaire's sequence on a real phone.
  evidence: Story 8.12; `test/system/booster_test.rb` (`drag_top`, the tilt-hold test), `app/frontend/components/useCardSwipe.ts`.
  resolved: The author checked the gestures on a real iPhone and Android (2026-10-12): ok.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-booster-island-phone-plan.md`
  summary: On the phone the stage leaves about 16px above the large card at 510px, so a Légendaire's jump is about 9px (60 % of that room) and every reveal's swell is damped to a quarter (`phoneSwell`) to stay clear of the caption plate 8px below; a taller stage on taller phones would give the jump its room.
  evidence: Story 8.12; `app/frontend/lib/booster.ts` (`phoneJump`, `phoneSwell`), `app/frontend/styles/booster.css` (the phone's `.booster__shake` rows).
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/story-card-detail-plan.md`
  summary: The phone sub-view's swipe, step View Transition and "◀ Grille" history back were verified only in headless Chromium with synthetic pointer events; check them on an iOS Safari and an Android Chrome device (swipe beside the 150ms tilt hold, the card's turn, Back to the grid at its scroll).
  evidence: Story 10.2 review, follow-up recommended; `test/system/card_detail_test.rb`.
  resolved: The author checked the swipe, transition and Back on a real iPhone and Android (2026-10-12): ok.
- source_plan: `_bmad-output/initiative-gameble/epic-friends-and-trades/story-trade-board-island-the-draft-the-counter-and-the-swap-plan.md`
  summary: A trade board waiting for the player (`/trades` when that trade comes first, `/trades/:token`) and the counter page carry, in the TradeBoard island's props, a card-s face (about 1.5 KB of HTML) for every card both players hold, so a very large collection makes a heavy page.
  evidence: Deferred by stories 5.7 and 5.8 (medium, unverified) and kept by the epic 5 refactor sweep (story 5.12). `TradesHelper#trade_board_props` renders `CardComponent` for each `Game::HeldCopies` row of both players. What would settle it is the page weight of `/trades` for a player holding several hundred distinct cards; a fix would load the picker's faces when the edition opens (an endpoint per side) or page them.
  resolved: The island's props carry no per-card face, only the faces of the cards on the lines; the picker renders its matches a page at a time and fetches their faces from `GET /:locale/trades/faces` (2026-10-19). Seeded players holding 3,000 distinct cards each (4,000-card season): the counter page went from 21.0 MB (384.7 KB gzipped, 1.25 s server) to 1.5 MB (69.7 KB, 0.12 s), and at 390 px with a 4× CPU slowdown opening the friend's picker from 8.8 s to 0.05 s.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-popularity-led-prestige-score-plan.md`
  summary: To verify (author, 2026-10-08) that a full import writes its draft cards with the current prestige formula (log10(review count) + 4 × Wilson), not the earlier Wilson + 0.01 × log10(count).
  evidence: On staging (v0.0.1-beta.1, which carries story 2.12), the season 2 draft after an import still showed scores from 0.113 to 1.039 (Stardew Valley 1.039, the old formula; the new one gives about 9.8); "Rescore the cards" on the latest run fixed them. Whether the import had not reached its cards step yet or ran on an image older than 2.12 was not established. Check: after the next full import completes, the draft preview's scores run from about 2.7 to 10 without a rescore; otherwise trace the import role's image and the cards step. Author, 2026-10-12: ok.
  resolved: the prestige formula has been verified since (author, 2026-10-28).
- source_plan: none
  summary: Make the special packs (daily bonus and community/reward packs) easier to tell apart from regular packs, above all while they are being opened.
  evidence: Author, 2026-10-08. Decide the look of the special pack and of its opening with a UX conversation (bmad-ux) before planning. Author, 2026-10-12: a bmad-ux workshop settles it before planning.

- source_plan: `_bmad-output/initiative-gameble/epic-friends-and-trades/story-fixes-from-the-epic-retrospective-plan.md`
  summary: "One unanswered invitation per sender and recipient" is enforced only by app code under the pair lock; the unique index covers pending rows only.
  evidence: `index_game_invitations_one_pending_per_pair` is partial on `status = 'pending'`, while `SendInvitation` now refuses `:already_sent` for ignored rows too. An index on `status IN ('pending', 'ignored')` needs an expand/contract migration.
- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-a-searchable-list-of-players-in-the-back-office-plan.md`
  summary: The back-office players search reads `persona_name ILIKE '%…%'` with no index, so each search scans `accounts_players`.
  evidence: Story 7.18 added no migration (its plan rules out a search index); a scan is instant at launch's player count. Once players number in the hundreds of thousands, a `pg_trgm` GIN index on `persona_name` (the extension in one migration, the index built concurrently in its own) keeps the search fast.

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-races-between-bank-operations-plan.md`
  summary: `Game::CreatePlayerState` and `Game::CreateFriendCode`, run by the backfill jobs, take no bank lock and do not re-check deletion, so an account deleted while a backfill runs can be left with a state row or a friend code.
  evidence: Both insert under `require_account` only, after `BackfillPlayerStatesJob` or `BackfillFriendCodesJob` read the players in batches. The backfills are one-off deploy tasks, so the window is one deploy run. The fix is `lock_bank` in both operations, as story 7.9 did for `Game::MarkCollectionSeen`.
  issue: GitHub #38, opened 2026-10-12 to be built.
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/spike-sets-on-real-data-plan.md`
  summary: Percentage tiers make a player cross bronze, then silver, on most themes in the same few days, and "EN COURS" sorted by closeness shows near-equal bars.
  evidence: The spike's pack simulation (report section 6) puts 25 % of any theme, 48 or 2,084 cards, at 610 to 850 packs, because the share of a theme held follows the share of the catalog drawn. The agreed 10 / 25 / 50 % keeps this. Stories 5 and 6 (celebration, "EN COURS") should decide how to spread or group these crossings.
  resolved: percentage tiers are no longer current (author, 2026-10-28).

## Deferred from: code review of story-themes-franchises-studios-hall-of-fame-and-the-ufos-replace-plan (2026-10-12)

- Planning ids (AD-n, CAP-n, story n.n) remain in comments of `config/routes.rb`, `packs/catalog/app/queries/catalog/set_neighbours.rb`, `packs/game/app/queries/game/hub_sets.rb`, `packs/steam/app/operations/steam/rescore_cards.rb` and `packs/catalog/app/queries/catalog/season_summaries.rb`, against the AGENTS.md policy; pre-existing, the themes change added none. A sweep across the repo would settle it.
- No test renders the French back-office season preview with zero UFOs, which relies on the plural `zero` form of `back_office.seasons.preview.ufos`; add it to the French verdict test of `test/controllers/back_office/seasons_controller_test.rb` with a draft whose every card has a theme.
- Planning ids also remain in comments of `app/helpers/collection_helper.rb`, `app/views/library/_set_list.html.erb`, `app/views/public_profiles/_set_list.html.erb`, `app/views/library/_collection.html.erb` and `app/views/public_profiles/show.html.erb`; pre-existing, to fold into the same sweep.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/bug-the-collection-grid-hides-the-missing-cards-by-default-where-plan.md`
  summary: `Game::TradesOfTest` "finished trades are recent … for 14 days" and `SessionsControllerTest` "signing in keeps the player signed in for 30 days" fail when the 14 or 30 days cross a daylight saving change, as from 2026-10-11 to 2026-10-25.
  evidence: Both fail on the baseline of this bug, untouched by it: the session expiry is one hour off `30.days.from_now` (3600 s against a 1 s delta) and the 14-day window drops the accepted trade, so a calendar-day duration meets a fixed-seconds one across the change of hour. Run on 2026-10-13.
  resolved: `test/test_helper.rb` sets `TZ=UTC` (2026-10-13, 0b489fa); both tests pass with TZ=Europe/Paris and TZ=UTC on 2026-10-13, whose windows cross 2026-10-25.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/bug-the-collection-grid-hides-the-missing-cards-by-default-where-plan.md`
  summary: The disabled system test "the FILTRES zone: chips narrow the grid…" in `test/system/library_test.rb` still pins the old owned default (3 slots on opening, a count of 2 after MISSING, "Back to the owned cards"); rewrite it for the every-slot default when system tests are rebuilt.
  evidence: The collection now opens on every slot, and a state chip switched on from TOUT replaces it; the test was left as it is because system tests are disabled and cannot be run to verify an edit.
  resolved: the test was rewritten and passes (checked 2026-10-29).
- source_plan: `_bmad-output/backlog/bug-the-packs-chip-reads-the-countdown-in-total-minutes-1440-00-plan.md`
  summary: No vitest covers a Stimulus controller, so `countdown_controller.ts`'s tick and refresh logic has no unit test of its own; its clock formats are the tested `formatClock` and `formatDailyClock`.
  evidence: This plan's quick review finding 2, patched by reusing `formatClock`; the repo still has only `app/frontend/lib/*.test.ts` in a node environment, with no Stimulus-controller test harness.
- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-db-schema-rb-round-trips-the-steam-checks-plan.md`
  summary: Nothing stops a new migration from writing a check as `col IN (...)` on a varchar column, whose dumped form CI's load-and-dump drift step rewrites; a line under "Known pitfalls" in AGENTS.md (write list checks as `col = 'a' OR col = 'b'`) or a lint rule would close it.
  evidence: This plan's quick review; the only guard is the comment in `db/migrate/20261002210000_create_catalog.rb`, which twelve later migrations missed. The fix edits agent-context files, which the build defers to the author.
  decision: Author, 2026-10-13: no AGENTS.md rule; the CI step of ticket 43 catches such a check.
  resolved: Ticket 43 (2026-10-13, `story-ci-s-drift-step-replays-the-migrations-plan.md`): CI's "Check the migrations build db/schema.rb" step fails on a new `IN` check when db/schema.rb holds the load-stable form, and the round-trip step fails when it holds the migrated form.
- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-db-schema-rb-round-trips-the-steam-checks-plan.md`
  summary: CI's drift step (`bin/rails db:create db:migrate && git diff --exit-code -- db/schema.rb`) never runs the existing migrations: on an empty database Rails 8.1's `db:migrate` loads db/schema.rb first, so the step checks only that a load dumps the same file; pointing `SCHEMA` at a missing file for the migrate and diffing that dump would test the migrations themselves.
  evidence: `ActiveRecord::Tasks::DatabaseTasks#initialize_database` (activerecord 8.1.4) loads the schema file when `schema_migrations` does not exist; the same applies to AGENTS.md's regeneration command. Found while building this ticket, 2026-10-13.
  decision: Author, 2026-10-13: fix the CI step, ticket 43 of epic-public-launch-readiness.
  resolved: Ticket 43 (2026-10-13, `story-ci-s-drift-step-replays-the-migrations-plan.md`): CI runs every migration with `SCHEMA` at a missing file and diffs that dump against db/schema.rb, then checks the load round trip on an empty database; `bin/ci` runs the same two checks. AGENTS.md's regeneration command still loads the schema first, unchanged by decision.

## Deferred from: code review of story-persona-names-are-cut-on-whole-characters-plan (2026-10-13)

- Planning ids also remain in the comments of `packs/accounts/app/models/accounts/persona_name.rb`, `packs/accounts/app/operations/accounts/sign_in.rb` and `test/packs/accounts/persona_name_test.rb` (CAP-8, epic 4 retrospective B4); pre-existing, to fold into the same repo-wide sweep.

## Deferred from: code review of story-opening-an-invite-link-sends-the-invitation-plan (2026-10-13)

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-opening-an-invite-link-sends-the-invitation-plan.md`
  summary: A page on another site can send a signed-in player to an invite link, which now sends the invitation, or accepts the owner's pending one, without a click; once accepted, no path removes the friendship.
  evidence: The session cookie is SameSite=Lax, so a top-level cross-site GET arrives signed in and the page's own POST carries a valid CSRF token. The auto-send is what the ticket asks for, and invite links are opened from chat apps on other sites, so the page cannot tell them from a hostile redirect. Author to decide: keep it, never auto-accept the owner's pending invitation (show the button instead), or add removing a friend.
  decision: Author, 2026-10-13: add removing a friend, ticket 42 of epic-public-launch-readiness; the automatic send stays.
  resolved: Ticket 42 (2026-10-13, `story-a-player-removes-a-friend-plan.md`): each friend row has "RETIRER" behind a confirmation dialog; it ends the friendship for both, cancels the open trade between them and releases its copies, silently for the former friend.

## Deferred from: build of story-request-test-helpers-shared-plan (2026-10-13)

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-request-test-helpers-shared-plan.md`
  summary: The `hold` test helper is still copied in about 20 test files (the game pack unit tests, the trades and reposts controller tests, the integration shell test, the trades system test) beside `LibraryRequests#hold`, with differing signatures (`reserved:`, `gained_at:`, a `player:` default).
  evidence: `grep -rn "def hold" test`; named with the sign-in copies in the collection-and-sharing retrospective (D2); the request-test helpers ticket shared the sign-in helpers only.
- The `hold` comment in `test/support/library_requests.rb` still names AD-26; pre-existing, to fold into the repo-wide planning-id sweep.
  resolved: `def hold` now lives only in `test/support/holdings.rb` (checked 2026-10-28).

## Deferred from: closure of epic-space-terminal-redesign and epic-space-terminal-screens (2026-10-13)

- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/epic-space-terminal-screens-retrospective.md`
  summary: From a card opened on another player's profile set, the contextual back ("◀ Grille") leads to the viewer's own set of that name, since the profile's set links carry no context and the fallback back is `library_set_path`.
  evidence: Retrospective B3; `app/controllers/cards_controller.rb` (fallback back). Found open by the epic's closure check.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/epic-space-terminal-screens-retrospective.md`
  summary: A public profile's set page loads every slot of the set at once, with no paging, where the player's own collection pages.
  evidence: Retrospective B4; `shelf_loading.rb` loads every slot. Found open by the epic's closure check.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/epic-space-terminal-screens-retrospective.md`
  summary: A visitor's collection filter zone offers the OWNED, NEW and DUPLICATES state chips, which can never match for someone who owns nothing.
  evidence: Retrospective B5; `app/views/library/_filters.html.erb` renders every `STATES` value. Found open by the epic's closure check.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/epic-space-terminal-screens-retrospective.md`
  summary: `fr.public_profiles.set.copies` has no `zero` form, against the French plural rule; it is only called with a positive count today.
  evidence: Retrospective B6; `config/locales/fr.yml` (public_profiles.set.copies, one and other only). A one-line `zero:` addition.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-screens/epic-space-terminal-screens-retrospective.md`
  summary: The comment in `packs/game/app/models/game/holding.rb` says only `Game::OpenPack` sets `last_gained_at`, but `Game::AcceptTrade` sets it too.
  evidence: Retrospective item 6b; `accept_trade.rb` writes `last_gained_at` for the cards a trade brings.
  resolved: the comment is gone: `app/domains/game/app/models/game/holding.rb` no longer mentions `last_gained_at` (checked 2026-10-28).
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/epic-space-terminal-redesign-retrospective.md`
  summary: Entry 5 of epic-space-terminal-redesign and its plan still name `packages/pixel-art-filter`, which the `pixelcrush` npm package replaced; the architecture and the epic's closure note record the substitution.
  evidence: Retrospective item 2; commit 6c6ee61; architecture-gameble.md amended. Found open by the epic's closure check.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/epic-space-terminal-redesign-retrospective.md`
  summary: The card tilt still registers a non-passive `touchmove` listener, which can delay scrolling on a phone.
  evidence: `app/frontend/` tilt.ts registers it; its earlier deferred entry was removed in the 2026-10-12 triage (7285ddc) with no other home. Found by the epic's closure check.

## Deferred from: build of plan-previous-screen-skips-same-screen (2026-10-13)

- source_plan: `_bmad-output/backlog/bug-the-desktop-back-button-names-the-previous-different-screen-plan.md`
  summary: Switching language on the settings screen still shows the desktop back button ("◀ PROFILE") leading back to the same settings screen in the other language, since same-screen is judged by the translated label ("Profile" vs "Profil").
  evidence: `shell_screen_label` returns `t("shell.screens.…")`; the LANGUE links in `app/views/settings/show.html.erb` are Turbo visits, so the trail is not reset. Pre-existing (the old button showed it too). A fix records a language-independent screen key on the top bar and in each trail entry and compares that key.

## Deferred from: build of story-rarity-follows-popularity-the-rating-only-orders-games-of-eq (2026-10-13)

- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/story-rarity-follows-popularity-the-rating-only-orders-games-of-eq-plan.md`
  summary: The development seeds stamp the current prestige VERSION on scores the formula never computed (`prestige_score: number.to_f`, review counts set apart), so local rarities contradict the rule the how-it-works screen states.
  evidence: `db/seeds.rb:31-34`. Pre-existing; more visible now that the score is the review count. A fix computes the score with `Steam::PrestigeScore.call(percent_positive:, review_count:)`.

## Deferred from: build of story-the-hover-light-becomes-a-studio-reflection-on-the-card-s-va-plan (2026-10-13)

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-the-hover-light-becomes-a-studio-reflection-on-the-card-s-va-plan.md`
  summary: The card face baselines (`test/fixtures/files/card_faces/*.png`) predate the studio reflection and the Légendaire's glitter, which now show on every face at rest; regenerate them with `UPDATE_CARD_BASELINES=1` when the system tests are rebuilt.
  evidence: System tests are disabled until they are rebuilt (AGENTS.md); the build could not run them to refresh the baselines.
- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-the-hover-light-becomes-a-studio-reflection-on-the-card-s-va-plan.md`
  summary: The Légendaire's glitter twinkle runs one infinite animation per flake (9 on a card-s, 18 on a card-m, 40 on a card-xl), which breaks the architecture's budget of at most six infinite animations visible at once on a phone view; that line also still names holo and foil. The author needs to decide: amend the budget for this cheap stepped opacity, or twinkle fewer flakes (only the top card, a cap per view, or one animation per card).
  evidence: `architecture-gameble.md` line 308; the author's glitter spec gives each flake its own period (2.4 to 6 s) and a negative delay, so each needs its own animation; `card.css` twinkle rule, `glitter.ts` FLAKES_PER_CARD. The booster's lower phone cards and face-down cards are kept still.
  resolved: The author chose one animation per group (2026-10-13, `_bmad-output/backlog/story-the-legendaire-glitter-twinkles-in-three-groups-plan.md`): a face's flakes twinkle in three seeded groups, each a single stepped opacity animation with its own rhythm, so a Légendaire face runs at most three; AD-27 counts the glitter apart from the six-animation phone budget and no longer names holo and foil.

## Deferred from: split of story 7.10 at the start of its build (2026-10-14)

- source_plan: none
  summary: Throttle or cache the public profile, card page and library reads without ever caching a private or hidden page (the throttling half of "Public pages throttled or cached, CSP enforced").
  evidence: The author split the ticket; this half shares no file with the CSP switch, and a per-IP throttle on page reads waits for "Real client addresses behind Cloudflare", or every visitor behind Cloudflare would share one limit.
  resolved: Became entry 55 of epic-public-launch-readiness, after real client addresses behind Cloudflare (author, 2026-10-14).

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-the-phone-tray-s-thumbnails-in-pixel-art-plan.md`
  summary: Cover the phone tray's filtered thumbnails with a test (a filled slot marked `data-art="drawn"` or `"plain"`, a failed cover leaving the canvas hidden and the frame and rarity icon).
  evidence: Vitest runs in a node environment with no DOM, so no component test can render the tray, and the system tests that would assert it are disabled until they are rebuilt; the quick review found no test of the thumbnail beyond the palette prop.

## Deferred from: slicing of epic-easier-trades (2026-10-15)

- source_plan: none
  summary: The trade list row sums each side up as "first game +n" in EXPERIENCE.md (Copy deck, Trade list summary), but `TradesHelper#trade_side_title` joins every title.
  evidence: Found while slicing the open trade request; entry 18.6 adds only "À choisir" for an empty side (author, 2026-10-15).
  resolved: the author keeps the code, all titles joined by `TradesHelper#trade_side_title`; EXPERIENCE.md now says so (2026-10-28).
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-published-season-gets-its-new-sets-once-plan.md`
  summary: `bundle exec i18n-tasks unused` reports `rate_limit.reading_throttled` and `rate_limit.throttled` in en and fr, which `config/initializers/rack_attack.rb` reads dynamically; add them to `ignore_unused` in `config/i18n-tasks.yml`.
  evidence: The quick review of the retired set kinds removal ran the command; a clean worktree at the baseline gives the same four keys, so the check fails independently of that change.
  resolved: `config/i18n-tasks.yml` lists `rate_limit.*` under `ignore_unused` (checked 2026-10-28).
- source_plan: none
  summary: Staging moves behind its own Cloudflare Tunnel at staging.gameble.net, web and SSH (Access service token for the staging workflow), as production did, so the home lab's ports 80, 443 and 2224 can close and its address stops being published by gameble.dotsncircles.com.
  evidence: The author decided on 2026-10-16, while moving production's SSH into its tunnel, to do the same for staging later under staging.gameble.net; PUBLIC_URL, deploy.staging.yml, the staging workflow, CONTRIBUTING.md's test-version link and Steam's return URL follow the new name.

## Deferred from: refactor sweep of epic-easier-trades (2026-10-19)

- source_plan: `_bmad-output/initiative-gameble/epic-easier-trades/story-refactor-sweep-plan.md`
  summary: The trade picker's worst scroll frame stays close to the 100 ms bound 18.4 set: 78 to 94 ms at 390 px with a 4× CPU slowdown and 3,000 cards a side, the cost being a page of 36 picker cards and then their 36 faces, each with its `card-art` and `tilt` controllers, inserted at once.
  evidence: 18.4 measured 83 to 107 ms in single runs; the sweep re-measured a median of 89 ms on a re-seeded database. Levers left: smaller pages or face batches, or fewer controllers per picker face; `content-visibility` on the picker cards would clip the picked ring and the focus outline. Worth settling on a real phone on staging before acting.

## Deferred from: the collection opens on sets in progress (2026-10-17)

- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-collection-opens-on-sets-in-progress-plan.md`
  summary: The public profile's "complete sets" figure (`Game::CollectionSummary`) counts only the published season's exact editions, while the set rows beside it count a game held in any edition; entry 15 of epic-recognizable-sets should move it to `Game::HeldGames` with the other collection reads.
  evidence: The quick review found a set completed partly with earlier-edition copies marked COMPLET in the profile's rows but left out of the header's count.
  resolved: moved to ticket 27.2 (author, 2026-10-28: count any edition).
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-collection-opens-on-sets-in-progress-plan.md`
  summary: The set progress row of the album last opened should carry the 5px accent bar and `aria-current="true"` on the collection entry; left to the set album (entry 8 of epic-recognizable-sets), which decides how the entry knows it.
  resolved: The set album (2026-10-17) records the album last opened in the tab's session storage; the collection entry, a profile and the hub mark its row.
  evidence: The design asks for it (Collection, Set progress row); this build had no album to return from, so no row is marked.
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-collection-opens-on-sets-in-progress-plan.md`
  summary: System tests that reach the collection through the hub's menu, the tab bar or a profile and then expect the card grid now land on the collection entry (`test/system/library_test.rb`, `shell_test.rb`, `public_profile_test.rb`); update them when the system tests are rebuilt.
  evidence: The collection's entry took `/library` and the grid moved to `/library/cards`; only direct grid visits were renamed, and system tests are disabled (AGENTS.md).
  resolved: the system tests were rewritten and `library_test`, `shell_test`, `public_profile_test` and `card_detail_test` pass (checked 2026-10-29).

## Deferred from: the set album (2026-10-17)

- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-set-album-plan.md`
  summary: The set-scoped grid is gone from the screens but its support stays: `Catalog::CollectionGrid`'s `kind:`/`key:`, `CollectionGridLoading#grid_context`'s set, `CardsController#named_grid` and `grid_page_path`'s set branch, the `set:` locals of `library/_collection`, `_set_list` and `_filters`, and `CollectionHelper#collection_set_path`; entry 9 of epic-recognizable-sets, which reworks the grid and its set filter, should remove them.
  evidence: Every link to `/library/:kind/:key` now opens the album; only detail links carrying an old `grid[kind]`/`grid[key]` still walk a set's grid, and their back leads to the album.
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-set-album-plan.md`
  summary: The album's back reads "◀ CAPSULE" through the history trail once the set celebration links its results to the album; the link itself and the capsule shown again with its results on coming back belong to ticket 13.17.
  evidence: The celebration as built links nowhere; the capsule's screen label is already "Capsule", so no album change is needed for 13.17.
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-set-album-plan.md`
  summary: The collection grid at `/library/cards` has no arrow keys; EXPERIENCE asks it to be one tab stop with arrow keys inside, as the album's grid now is (`grid_keys_controller.ts`, `data-controller="grid-keys"` on the `<ol>`).
  evidence: The album's grid got the behaviour; the collection grid was out of this build's scope.
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-set-album-plan.md`
  summary: System tests written for the set grid with filters (`test/system/library_test.rb` around lines 58–71 and 187–203, expecting filters and a watermark post on a set page; possibly `card_detail_test.rb`) are stale; update them when the system tests are rebuilt.
  evidence: The set page became the album, which has no filters and posts no watermark; system tests are disabled (AGENTS.md) and were not run.
  resolved: the system tests were rewritten and `library_test` and `card_detail_test` pass (checked 2026-10-29).
- source_plan: `_bmad-output/initiative-gameble/epic-visitor-landing/story-the-app-speaks-jetbrains-mono-plan.md`
  summary: Figures set in a running-text style rather than a figure token are not bold, for example the community goal's `.hub-goal__figures` ("31 420 / 50 000") on `--font-body`; audit the app's counts, odds and quantities and put them on JetBrains Mono bold as the typography rules ask.
  evidence: The JetBrains Mono build moved only the figures that were set in VT323 onto the bold figure tokens; `.hub-goal__figures` was regular Space Mono before and is regular JetBrains Mono now.
  resolved: already fine (author, 2026-10-28).

## Deferred from: the refactor sweep of epic-recognizable-sets (2026-10-19)

- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-refactor-sweep-plan.md`
  summary: `Game::SetCompletion` and its table `game_set_completions` are no longer written since tiers replaced completions; only `Game::ReleasePlayer` still deletes a player's rows, and the account deletion copy still names completed sets. Dropping them needs a migration and changes that copy and one delete query.
  evidence: `packs/game/app/models/game/set_completion.rb`, `packs/game/app/operations/game/release_player.rb:16`, `test/controllers/accounts_controller_test.rb:42`. The author decides whether the table goes before the public launch.
  resolved: Entry 13.26 (2026-10-19, `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-dead-set-completions-table-dropped-and-the-feed-s-share-plan.md`) removes `Game::SetCompletion`, drops `game_set_completions` in its own migration and stops the account deletion copy naming completed sets.
- source_plan: `_bmad-output/initiative-gameble/epic-recognizable-sets/story-refactor-sweep-plan.md`
  summary: The feed's tier share falls back to counting a set's members when the set has no complete tier row, a case only test fixtures create (`COALESCE(complete.required, (SELECT COUNT(*) …))`); giving those fixtures their complete rows would let the fallback go.
  evidence: `packs/game/app/models/game/feed_entry.rb:42-43`; every set published by `Catalog::SetBuilder` has a complete row (entry 22's Implementation Notes).
  resolved: Entry 13.26 (2026-10-19, `_bmad-output/initiative-gameble/epic-recognizable-sets/story-the-dead-set-completions-table-dropped-and-the-feed-s-share-plan.md`) divides by the complete tier row only and gives the test sets their complete rows.

- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/story-an-import-builds-beside-the-draft-and-replaces-it-only-once-plan.md`
  summary: Drop the unused steam_apps.carded_run_id column with its foreign key and index in a contract migration.
  evidence: The staged import stopped writing the card marks (11.1); nothing reads the column any more, and expand/contract leaves its removal to a later migration.
  resolved: `steam_apps.carded_run_id` is absent from `db/schema.rb` (checked 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/story-an-import-builds-beside-the-draft-and-replaces-it-only-once-plan.md`
  summary: Remove Catalog::UpsertDraftCard, or move db/seeds.rb and the tests to the staged operations.
  evidence: The import no longer calls it (11.1); only the seeds and tests do, and it still writes card-seasons straight into the draft.
  resolved: `Catalog::UpsertDraftCard` no longer exists in `app`, `test` or `db` (checked 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/story-an-import-builds-beside-the-draft-and-replaces-it-only-once-plan.md`
  summary: Deploy the staged import only when no import run is active.
  evidence: A run in flight at deploy has no season_number and ends ready with 0, so promoting it is refused as stale and the run is abandoned; its earlier pages also wrote straight to the draft. Unverified in production, harmful only at deploy time.

## Deferred from: the retrospective of epic-brotherhood (2026-10-21)

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Reconcile the epic file's R2, R3 and Done when 1 with the claim model of ticket 6.17: the reward is earned as a waiting reward, claimed by a button and refused while the reserve holds ten packs; tell `epic-card-backs.md` that the pack-bearing event is `Game::GoalRewardClaimed`.
  evidence: Action item 1 (finding F4): the epic still says the reward pack lives outside the cap of ten and that every contributor receives it; the author decided otherwise in 6.17 (`claim_goal_reward.rb:39,65`, `reserve.rb:17`).

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Settle the product calls the epic 6 sweep left open: the public feed window's 900-row bound; the goal's 10 s broadcast without change detection; the goal's figures on a bold figure token (resizes them; the typography audit entry covers it); friends-only entries not broadcast live; the ticker's placement wording in the design document; a held achievement toast lost when leaving the booster mid-reveal; achievements granted live after an unban; one grant job per opening, trade, repost and set completion; the toast region under a modal; `game:benchmark_open_pack` still to run; a trade credited to its recipient's row; the friends tab's empty line with friends but no entries; the filter chips' `aria-current` against the design document's `aria-pressed`.
  evidence: Action item 2 (finding F19): these lived only in the Implementation Notes of `epic-brotherhood/story-refactor-sweep-plan.md`; each is a product or design call for the author.
  resolved: kept as they are (author, 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Fold the epic 6 leftovers into `epic-human-readable-codebase`: the planning ids still in `weekly_goal.rb`, `sum_weekly_goal_job.rb`, `grant_goal_rewards_job.rb`, `pack_opened_feed.rb`, `event_store.rb`, and the five friends-and-trades migrations; optionally read the rarity tier through `Catalog::CardSeasonTiers` in `pack_opened_feed.rb` and `trade_accepted.rb`, and share the feed visibility rule between `FeedEntries` and `NewFeedEntries`.
  evidence: Action item 3 (findings F1, F2, F3; previous-retro item 9): `pack_opened_feed.rb:15-16`, `trade_accepted.rb:15-16`, `feed_entry.rb:93` against `card_season_tiers.rb:10-13`; `feed_entries.rb:55-60` against `new_feed_entries.rb:22-23`.

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Process rules for the next epics: a plan's Verification records the results of the commands it lists; a plan's `baseline_revision` is a full hash of a commit that stays reachable and a ticket's commits name its ref; planning ids and new comments are checked mechanically before review.
  evidence: Action item 4 (findings F20, F21, F22): the baseline of 6.19 does not exist in the repository, and commit subjects after 6.10 stop naming the ticket, so the retrospective pre-pass cannot attribute them.
  resolved: dropped: the plans are local (author, 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Cover the live paths in the rebuilt system tests: the hub gauge refresh, the ticker (placement, window width, red square, loop join), the achievement toast during a reveal, the repost toast in the phone zoom; and check the three layout items the sweep did not verify.
  evidence: Action item 5 (finding F14): the live paths rest on model and vitest tests and on the author's staging walk; the system tests run only before a production release now.

## Deferred from: the retrospective of epic-public-launch-readiness (2026-10-21)

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Reconcile ticket 7.39 with what was built: amend its Verify and description (the suite runs once before a production release, agents run targeted tests), record the deviation in the epic notes, record the first real run of the gate after the first production release past e1cf6b75, and decide whether the release checks in `deploy-production.yml` run before the suite.
  evidence: Action item AI-2: the closed Verify asked for ten local and five CI runs; only one manual run of `system-tests.yml` exists and the path called by the production deploy has never run on a real release.

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Finish the record of the epic 7 sweep: put the results of the full suite, lint, packwerk and typecheck in its plan so it can leave `built`, and add `resolved:` lines to the two entries above that are already fixed (the backfills' bank lock, d7341c3e and 15fda010; the stale card-face baselines, ad0c5f89).
  evidence: Action item AI-3: the plan's three stale open items are already corrected; its verification results and the two entries' state are not.

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Give a banned account an erasure path: document the console steps in the README (unban, then `Accounts::DeletePlayer`, noting the history row) or allow the operation for a banned player when staff run it.
  evidence: Action item AI-4 (legal and product call): the legal page promises erasure on request (`config/locales/en.yml:243`) while `DeletePlayer` refuses a banned player (`delete_player.rb:43`).
  resolved: moved to ticket 27.3 (author, 2026-10-28: allow it when staff run it).

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Review the three pieces no lens saw twice: the self-dismiss refusal and the `ReportQueue.rows` skip (7.5), the idleness rule `GREATEST(last_seen_at, updated_at)` and the synchronous `last_seen_at` write in `SignIn` (7.14), and the legal page copy (7.3).
  evidence: Action item AI-5: tickets 7.3, 7.5 and 7.14 closed with `followup_review_recommended: true` and no second pass.

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Make builds traceable: the plan template records `built_revision`, a closing step refuses `done` when the baseline is not an ancestor of HEAD, and a `done` plan carries a review block or an explicit `review: none` reason.
  evidence: Action item AI-6: carried a fifth time; no plan of 52 has `built_revision`, four baselines are absent from the repository and four are not ancestors.
  resolved: dropped: the plans are local (author, 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: A `hitl` sign-off records what was seen, where and when (drill output, CSP report count on staging, release run id).
  evidence: Action item AI-7: Done-when criteria 4 and 8 rest on the author's declaration for lack of it.
  resolved: dropped: the plans are local (author, 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Give the copy-pasted `hold` test helper an owner or a guard: a ticket that shares it, or a check that fails on a new `def hold` in a test file.
  evidence: Action item AI-8: the helper grew from about 20 to 34 test files while it was registered as deferred.
  resolved: `def hold` now lives only in `test/support/holdings.rb`, shared by every test (checked 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Optional: give the Rack::Attack 429 response a themed body (`rack_attack.rb:61`) and decide whether `legal`, `credits` and `how-it-works` join `PublicReadThrottle::PAGES`.
  evidence: Action item AI-10 (low): the 429 answers in plain text and the three public pages are neither throttled nor cached.
  resolved: left as it is (author, 2026-10-28).
- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/story-an-administrator-curates-the-theme-list-in-the-back-office-b-plan.md`
  summary: French theme names live in db/default_themes.yml, the seed migration and the theme fixtures, outside config/locales/fr.yml.
  evidence: AGENTS.md keeps French in fr.yml, but the stored names of the 43 seeded themes are data and the locale lookup they came from was removed; the author should confirm the exception or choose another home.
  resolved: exception confirmed: the theme names are data (author, 2026-10-28).
- source_plan: `_bmad-output/initiative-gameble/epic-visitor-landing/epic-visitor-landing-retrospective.md`
  summary: The `deferred` entries of the epic's fourteen plans that stay at `built` never reached this file.
  evidence: Retrospective F17: only one entry for the epic is recorded here; the plans' `deferred` frontmatter (the motion switch's pixel icon, the roadmap page's date and sentence, the reveal demo's DOM test, the typography figures of the hub goal) is the rest.
- source_plan: `_bmad-output/initiative-gameble/epic-visitor-landing/epic-visitor-landing-retrospective.md`
  summary: Process rules for the next epics: a full plan baseline, the ticket named in each feature commit, the verification results recorded in the plan, a comment check before the review.
  evidence: Retrospective F18: the 20.2 baseline is not found, 20.9 has none, 20.18's has 8 characters, no feature commit names its ticket, 20.11 has no review or results recorded.
  resolved: dropped: the plans are local (author, 2026-10-28).
- source_plan: `_bmad-output/initiative-gameble/epic-visitor-landing/epic-visitor-landing-retrospective.md`
  summary: Verification gaps left open: the reveal demo has no DOM test, the caches are not seen at the request level (the cache is null in tests), and `readable` swallows `ReadOnlyError`.
  evidence: Retrospective F8, F14, F15 and F9.
- source_plan: `_bmad-output/initiative-gameble/epic-visitor-landing/epic-visitor-landing-retrospective.md`
  summary: The privacy text does not say that the public card page, indexable by search engines, names a pioneer whose profile is visible; the architecture file still cites the pioneer's old home (line 534).
  evidence: Retrospective F4 and F13: `config/locales/en.yml:216` and `architecture-gameble.md:534`.
  resolved: nothing added (author, 2026-10-28).

- source_plan: `_bmad-output/initiative-gameble/epic-screen-walkthrough/epic-screen-walkthrough-retrospective.md`
  summary: Epic 16 is accepted by the author on 2026-10-27 with the walkthrough's coverage left partial: seven screens were never marked (seasonal allocation, card picker, public card page, public profile, full collection, Steam sign-in, Plus) and the phone, staff and English were largely unseen; Done when 1 and 2 are not amended and no ticket is created for them yet.
  evidence: Retrospective, acceptance decision and action item 1; whether issue #67 (standardise the return button) is closed by the guard built in 16.11 is still to decide.
  resolved: moved to ticket 27.4 (author, 2026-10-28); issue #67 still to decide.
- source_plan: `_bmad-output/initiative-gameble/epic-card-catalog/epic-card-catalog-retrospective.md`
  summary: The epic's text still says a not-owned card shows the real card for everyone (R2, Done when 3) and that set albums keep missing slots (Done when 1); walkthrough tickets 16.26 and 16.24 changed both.
  evidence: Reconciliation section of the retrospective, 2026-10-27.
- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/epic-season-preparation-retrospective.md`
  summary: Epic 11 is accepted by the author on 2026-10-27 with open items: no dedicated test proves a published season never changes, and promote or discard and the themes page were never tried on staging with a real import.
  evidence: Retrospective, acceptance decision.

- source_plan: `_bmad-output/initiative-gameble/epic-human-readable-codebase/story-a-fresh-machine-follows-the-readme-plan.md`
  summary: `PixelArtExportTest` can hang on an idle `node script/pixel_art/export.mjs` child when the Ruby suite runs in parallel in a fresh container.
  evidence: in a `ruby:4.0.7` container with 8 CPUs, one worker waited 20 minutes on the "check fails and names a PNG whose pixels changed" test while its node child sat in a futex wait; the same command alone exits 0 in seconds and the suite passed once that child was killed. Seen once, not reproduced; a fix would add a timeout around the `Open3.capture2e` call.
  resolved: the test that hung was removed (author, 2026-10-29).

- source_plan: `_bmad-output/initiative-gameble/epic-card-backs/story-the-back-catalogue-unlock-rows-and-the-active-back-plan.md`
  summary: Add the card back unlocks and the active back to the player data export and to the account deletion notice, with the choice described in `fr.yml` and `en.yml`.
  evidence: `Game::ReleasePlayer` now deletes `game_card_back_unlocks` but `Game::ExportOf`, `PlayerExport` and the deletion copy (`accounts` notes) name achievements and not backs; do it with the picker, when a player first sees a back.
  resolved: moved to ticket 26.2 (the picker owns the choice; the export and deletion notice name the backs).
- source_plan: `_bmad-output/initiative-gameble/epic-card-backs/story-the-back-catalogue-unlock-rows-and-the-active-back-plan.md`
  summary: CAP-20 of the spec still says the player picks the active back "in the profile".
  evidence: the UX session of 2026-10-28 put the picker on the Personnalisation page (epic-personalization); the spec line should say so.
  resolved: moved to ticket 26.2 (spec text fix).

- source_plan: `_bmad-output/initiative-gameble/epic-seasons-carry-over/story-carried-tiers-are-received-once-per-season-silently-plan.md`
  summary: `OpenPack` locks the player state row before the holdings upsert, while AD-10 orders bank, holdings, then state rows.
  evidence: harmless today because the player's advisory bank lock serialises both operations and no operation locks holdings then state without it; an operation added later that does would deadlock with `OpenPack`.
  resolved: moved to ticket 17.4 (refactor sweep).

- source_plan: `_bmad-output/initiative-gameble/epic-seasons-carry-over/story-carried-tiers-are-received-once-per-season-silently-plan.md`
  summary: A player state row created by an upsert before `CreatePlayerState` keeps null allocation markers and publishes one extra `SeasonAllocationReceived` at the first opening.
  evidence: `RecordPlayerActivity` and `MarkCollectionSeen` upsert the row; no path was found where one runs before registration, so the effect is cosmetic (one event, no wrong tier).
  resolved: moved to ticket 17.4 (refactor sweep).

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-a-banned-account-can-be-erased-by-staff-plan.md`
  summary: `PlayerExportTest` ("a player's export holds every section…") failed once in the full parallel Ruby run on its weekly contributions line and passes alone; look for a week boundary or a time leak between tests.
  evidence: 3261 runs on 2026-10-28, one failure at `test/models/player_export_test.rb:84`, then 0 failures in the file alone, three times.
  resolved: the weekly contributions assertion was removed (author, 2026-10-29).

- source_plan: `_bmad-output/initiative-gameble/epic-special-packs/story-a-special-reserve-without-cap-plan.md`
  summary: `Game::Reserve.counts` groups unopened packs by kind, which the partial index `index_game_packs_unopened (player_id, available_at, id)` does not cover, so it reads every unopened row of the player on each hub, chip and opening response; the special reserve has no cap.
  evidence: negligible at realistic volumes (a few daily and goal capsules a week); `OpenPack` and `NextPackSize` use the index and are unaffected. Revisit if a player can hold hundreds of special capsules.
  resolved: dropped (author, 2026-10-28): a player will never hold many special capsules.

- source_plan: `_bmad-output/initiative-gameble/epic-special-packs/story-a-special-reserve-without-cap-plan.md`
  summary: Two missing safety nets: no test races two `Game::ClaimGoalReward` calls (once per goal under the bank lock), and `bank_races_test.rb` has no case that races a daily claim against an opening or a heal while 10 standard capsules are held and asserts the standard count stays at 10 and the special count is exactly 1.
  evidence: independent review of the 19.2 commit; the guards (unique indexes and `unclaimed` checks) are unchanged, so this is a missing net, not a regression.
  left in 19.6: new concurrency tests could not be run in that session; write them where `bank_races_test.rb` can run.
  resolved: the three races are in `bank_races_test.rb` (two goal reward claims; a daily claim against an opening and against a heal with ten standard capsules held).

## Deferred from: the staging deploy of the 1.2.0 candidate (2026-10-28)

- source_plan: `_bmad-output/initiative-gameble/staging-after-deploy.md`
  summary: Kamal commands the author runs on staging around the candidate deploy, in this order. Always name the destination (`-d staging`). Before the deploy: `bin/kamal app exec -d staging --roles web --reuse 'bin/rails catalog:number_seasons'` (numbers the cards of every published season; the migration that validates the card-number check refuses to run while one rated card has no number). The deploy itself comes from the candidate pre-release (`bin/kamal deploy -d staging` is what the workflow runs). Right after it: `bin/kamal app exec -d staging --roles web --reuse 'bin/rails game:backfill_player_states'` (a state row for every player, banned included; the seasonal allocation markers need it), then `bin/kamal app exec -d staging --roles web --reuse 'bin/rails game:backfill_card_backs'` (silently unlocks the set, goal and achievement backs players already earned). To check: `bin/kamal app exec -d staging --roles web --reuse 'bin/rails runner "puts Game::CardBackUnlock.count"'`; `bin/kamal console -d staging` for the console and `bin/kamal logs -d staging` for the logs. Event backs are granted to a group on demand with `bin/kamal app exec -d staging --roles web --reuse 'bin/rails "game:grant_card_back[<back>,<steam_id> <steam_id>]"' (the back is saison-1, millesime-2017 or soldes-hiver; the Steam ids are separated by spaces)`.
  evidence: all tasks are idempotent; the full list with the reasons is in `staging-after-deploy.md`.

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-sign-in-with-clerk-and-with-a-provider-other-than-steam-plan.md`
  summary: Prove that every screen renders for a player with no Steam id and a generated handle.
  evidence: No view dereferences steam_id, but no request test signs in such a player; slice 2 adds the sign-in that makes it testable.

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan.md`
  summary: Show the ban reason to a banned player who signed in through Clerk.
  evidence: CurrentBanReason reads a ban through a Steam id; the failed sign-in carries no player, so the banned page shows the generic text.

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan.md`
  summary: A Clerk user who signs in again between its erasure commit and the erasure job is deleted with its new account.
  evidence: The new sign-in registers a player keyed on the Clerk user id, then the job deletes that Clerk user; only possible within seconds of an erasure.

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan.md`
  summary: Hash every verified address of a Clerk user, not only the primary one, for the duplicate-email check.
  evidence: ClerkIdentities.email_hash reads the primary verified address; an external account with another verified address passes the check.

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan.md`
  summary: Name Clerk and the identities in the data export file itself.
  evidence: ExportOf lists identities by provider; the privacy notice names Clerk but the export carries no processor wording.

## Deferred from: code review of story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan (2026-10-29)

- The Stimulus controller `clerk_sign_in_controller.ts` has no test of its wiring (submit on `signedIn`, buttons re-enabled after a failure, the Discord and Google strategy whitelist). A mocked vitest of the controller fits.
- Unverified (medium): the controller submits the form right after `setActive` and the server reads the `__session` cookie; settle it with a real sign-in on staging with Discord, Google and an email code.
  resolved: a real Clerk sign-in works on staging on v1.0.0-rc.2, reached from the hub through a Turbo visit, and a Steam account links from the settings (author, 2026-10-29).

## Deferred from: the author, in conversation (2026-10-29)

- A ticket is to be written to rework the layout of the personalization page (`epic-personalization/story-the-personalization-page-plan.md`). The author has not said yet what to change: ask them before writing it, and build nothing from this entry alone. Settled (2026-10-30, author): picking a back becomes simpler and each back says how it was earned; planned in `epic-more-achievements-and-easy-card-backs/` (requirement E5).

## Deferred from: build of story-the-community-weekly-goal-is-called-the-weekly-mission-every-plan (2026-10-31)

- The roadmap's milestones and stories are stored data the author writes in the back office (French and English wording per story), so the rename left them untouched. If one of them names "l'objectif communautaire" / "the community goal", the author rewords it to the weekly mission ("la mission hebdo" / "the weekly mission") from the back office's roadmap pages.

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-header-that-fits-on-a-phone-plan.md`
  summary: Raising the phone font tokens (label, kicker, button-sm) to 12px is not checked for overflow on fixed-width chips, tab labels and hub kickers.
  evidence: maybe-false, medium if true; a 390px capture of the hub, collection and trades settles it.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-header-that-fits-on-a-phone-plan.md`
  summary: On phone, screens with a top_bar_status (the collection) show the G but no merged capsule counter.
  evidence: the status replaces the header counters in the template; the author decides whether the counter joins the status or replaces it.

## Deferred from: build of story-open-every-capsule-from-one-thumb-plan (2026-11-03)

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-open-every-capsule-from-one-thumb-plan.md`
  summary: Collecting the daily capsule on the capsule screen selects the special tab only while no hand is on the table; right after the last standard capsule (hand still dealt) the empty standard tab stays selected until the player taps SPÉCIALES.
  evidence: `dailyCapsuleChosen` in `app/frontend/lib/booster_reserve.ts` acts only in the sealed and empty phases; extending it to a fully revealed hand is a small change if the author wants it.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-open-every-capsule-from-one-thumb-plan.md`
  summary: Warming the next capsule's art before the player presses the button is not built; the next opening is sent while the previous hand sinks away instead.
  evidence: the next capsule's cards reach the browser only in its opening answer, and `OpenPack` may redraw them; rendering them earlier would show an unopened capsule's cards in the network panel. Waits on the author (pending-approvals, entry 33.6).
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-open-every-capsule-from-one-thumb-plan.md`
  summary: No code review pass was run on this story, and the system tests were not rerun after the author dropped them; the orchestrator's review and the release's full system run cover it.
  evidence: the author asked for the story to be committed and reported at once (2026-11-03).

## Deferred from: build of story-social-opens-on-trades-and-friends-plan (2026-11-03)

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-social-opens-on-trades-and-friends-plan.md`
  summary: Keyboard focus on a trade row is nearly invisible; `.trade-row:focus-visible` sets `outline: none` and keeps only the near-black focus gap, on the trade list and, by reuse, on the Social rows.
  evidence: `app/frontend/styles/trades.css:126` overrides the global white ring of `shell.css` `:focus-visible`; predates this story.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-social-opens-on-trades-and-friends-plan.md`
  summary: `BackOffice::RoadmapsControllerTest` "an administrator reads every milestone" can fail at random; its `form [id*='7']`-style selectors match unrelated attributes when the record id is a single digit.
  evidence: failed in two full runs during the build (matching '8', then '7') and passed alone and in the orchestrator's bin/ci; `test/controllers/back_office/roadmaps_controller_test.rb:57`, untouched by this story.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-social-opens-on-trades-and-friends-plan.md`
  summary: The system tests written or changed by this story (`social_test`, `feed_test`, `trades_test`, `live_updates_test`) were not run, at the author's request.
  evidence: the author asked that no system test be run (2026-11-03); the release's full system run covers them.

## Deferred from: build of story-a-card-list-that-scrolls-without-end-plan (2026-11-03)

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-card-list-that-scrolls-without-end-plan.md`
  summary: Without JavaScript the card list's pastilles open nothing: each is a link to its sheet, a closed `<dialog>`, so its chips cannot be reached; only the search and the APPLY button remain. The set album and the public profile collection keep the FILTRES zone, which works without script.
  evidence: `bottom_sheet_opener` gives the pastille an `href` to the dialog's id, and a closed dialog does not open on its fragment. A page rule such as `.bottom-sheet:target` showing the dialog in place, with the noscript APPLY button, is the cheap way back; still waiting on the author.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-card-list-that-scrolls-without-end-plan.md`
  summary: In an open filter sheet, CLEAR ALL sits behind the modal, and the sheet has no done or per-group clear button; it closes only by its ✕, its scrim or a drag.
  evidence: `_filter_row.html.erb` puts each group, then its status line, in the sheet; the form's clear link stays below the pastille row. A done button or a per-group clear is a UX choice for the author.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-card-list-that-scrolls-without-end-plan.md`
  summary: The system tests of the filter row and the bottom sheet were written but not run, at the author's request; the release's full system run covers them.
  evidence: `test/system/bottom_sheet_test.rb`, `test/system/library_test.rb` (the phone row, the filter row flow, arriving filtered, the state fallback) and `test/system/goal_bookmarks_test.rb` moved to the pastille sheets.

## Deferred from: build of story-sets-that-open-on-your-goals-plan (2026-11-03)

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-sets-that-open-on-your-goals-plan.md`
  summary: Back from a goal's album, nothing on the Sets tab carries the last-opened mark any more.
  evidence: `app/frontend/controllers/last_album_controller.ts` marks only `a.set-row, a.set-tile`; a goal set was marked through its EN COURS tile, which this story leaves out of EN COURS, and `a.goal-tile__link` has neither the mark nor a style for it.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-sets-that-open-on-your-goals-plan.md`
  summary: No test renders the Hall of fame or UFO group headings of EN COURS.
  evidence: the heading is the same `library.entry.kinds.<kind>` call tested for themes, franchises and studios, and both locales hold the keys; no test seeds a set of those kinds into EN COURS.

## Deferred from: build of story-a-trade-updated-since-you-last-looked-plan (2026-11-03)

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-trade-updated-since-you-last-looked-plan.md`
  summary: The player data export does not list the trade-seen markers.
  evidence: `Game::ExportOf` exports feed reactions and the daily claims; `game_trade_views` rows hold only a timestamp per trade and the deletion dialog names them, so the export was left unchanged.

## Deferred from: code review of story-a-header-that-fits-on-a-phone-plan (2026-11-04)

- iOS rubber-band scroll at the page bottom may reveal the header, the header stays pinned after keyboard focus, and toasts sit at the header offset while it is hidden. Settle on a real iPhone.
- The bank detail's countdown is rendered once and does not follow a bank change (low, cosmetic).
- The collection screen showed the G button without a capsule counter; the build already recorded it and the screen list has grown since, so re-check on the iPhone pass.

## Deferred from: code review of story-four-tabs-and-no-more-plan (2026-11-04)

- Tab-current state for the pack and custom-set screens is not pinned by a test — deferred: low, needs fixtures with tokens; add to the phone tabs table on the next touch
- Orphan pixel icons tab-hub and tab-collection may remain in the export script — deferred: check usage, then remove through the pixel export

## Deferred from: code review of story-a-bottom-sheet-for-every-choice-plan (2026-11-04)

- No flick dismissal: a short fast swipe down leaves the sheet open (distance only) — deferred: a behaviour choice for the author, settle on the iPhone pass
- A pen pointer released outside the dialog mid-drag, or a press that ends on the scrim, may leave a drag or close the sheet — deferred: unverified, settle on a real device
- Closing on Turbo cache, the Turbo restore of an open sheet and reduced-motion spring-back have no browser test — deferred: system tests are run once before release

## Deferred from: code review of story-a-card-list-that-scrolls-without-end-plan (2026-11-04)

- The card-art system test passes without the give-up behaviour; strengthen it to fail on the old code (no art drawn while away, queue released) — deferred: needs a browser run, do it with the system tests before release
- The filter sheets' client glue (pastille counts, sheet status, cache restore) is covered only by system tests that bin/rails test skips — deferred: run them once in the main tree before release
- Desktop loses the inline filters and no-JavaScript players lose filtering — deferred: a decision for the author, recorded with the pending approvals
- A sheet has no done or clear control and shows no result count button — deferred: a UX choice for the author
- The row may wrap in French with four counts at 390 px — deferred: check on the iPhone pass

## Deferred from: code review of story-sets-that-open-on-your-goals-plan (2026-11-04)

- The edition lookup behind the goal thumbnails scales with the missing cards of every goal — deferred: low until a goal on the Steam library or a very large set is slow
- The last-opened mark is lost after returning from a goal's album — deferred: already recorded, goal sets left EN COURS
- Nothing announces a successful Mark as goal and focus does not move to the new tile — deferred: accessibility polish, settle with the author

## Deferred from: code review of story-open-every-capsule-from-one-thumb-plan (2026-11-04)

- The hub's focus-on-sign-in lost its browser test and the daily-collect wiring (BankRefresh.dailyCollected) has no unit test — deferred: add a welcome-pending hub focus test and a BankRefresh vitest, then run the system tests once before release
- Skip is ignored while the previous hand sinks away, and finishAnimations finishes every finite animation under the booster root — deferred: behaviour choices, settle on the iPhone pass
- The opening request is sent before the retract, so a failure or disposal in between loses the answer — deferred: low odds, check on the iPhone pass
- A bare locale origin with a query string lands on the hub instead of the capsule screen — deferred: low, rare sign-in origin

## Deferred from: code review of story-an-empty-reserve-proposes-what-to-do-next-plan (2026-11-04)

- Hooks fail as a whole when one query raises, and the frame can run for a non-empty reserve or a nil season — deferred: low odds today, isolate each hook if the panel grows
- The panel's appearance is not announced and a failed fetch leaves a bare heading — deferred: accessibility and retry polish for the author
- The weak no-hook-read test greps SQL log names — deferred: replace by a stubbed NextSteps when the file is next touched

## Deferred from: code review of story-social-opens-on-trades-and-friends-plan (2026-11-04)

- Live refresh of the Social sections is asserted only as attributes — deferred: one system test next to the Social badge test, run before release
- ~~Open trades and friends are uncapped on Social~~ — resolved by story-social-on-every-width: five rows each, the fifth naming the rest
- Keyboard focus ring on quiet trade rows under hover, the wrapped feed opener at 320 px and the screen-reader reading of the rarity badge — deferred: settle on the iPhone pass

## Deferred from: code review of story-trade-from-a-missing-card-plan (2026-11-04)

- The Trade button shows when every holder is already asked, and holders are computed on every missing-card view — deferred: low, fold into the next touch of the card detail
- A forged POST for an owned card, two concurrent POSTs and an unpublished edition are accepted by the controller — deferred: ProposeTrade is the real guard, verify there
- A private player's card page has no test that the button is absent — deferred: low

## Deferred from: code review of story-a-bell-with-what-is-new-plan (2026-11-04)

- The lasting-line removal streams are pinned only for the success case — deferred: add the failed-collect and other-reward negative assertions
- Cache restore, morph and frame-missing reloads of the bell are asserted only as attribute strings — deferred: browser history system tests, run before release
- A middle click marks nothing and a click on a failed navigation marks the line seen; bursts of signals reload the frame many times — deferred: minor, settle with the author
- The counter never reaches zero while the daily or mission line stands — deferred: already an open question for the author

## Deferred from: code review of story-a-trade-updated-since-you-last-looked-plan (2026-11-04)

- The trade seen marker is missing from the player data export while the deletion text lists it — deferred: add it to the export or say so on the privacy page
- A reconnecting trade-seen controller posts again and each post publishes an event; a failed post is ignored — deferred: low until noticed, publish only when the marker changes
- An answer older than seven days leaves the bell unseen, against the commit title — deferred: the window is the plan's decision, confirm with the author
- The trade_id foreign key has no index of its own — deferred: add with the next migration touching the table

## Deferred from: code review of story-a-me-page-that-is-your-profile-edited-live-plan (2026-11-04)

- The owner has no link to the public profile visitors see, since the desktop menu entry became My profile — deferred: a UX choice for the author
- Me no longer opts out of the Turbo cache: a stale achievements badge and a dialog restored open after Back — deferred: already recorded, settle on the iPhone pass
- A showcase removal with no Referer lands on the card page instead of Me — deferred: low, pass a Me fallback if reported
- Naming still points at the removed Personalization page (partials, locale keys, routes) — deferred: a rename for the refactor sweep
- Desktop layout of the Me page and the sheets' accessibility names were not checked — deferred: iPhone and desktop pass

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-social-on-every-width-plan.md`
  summary: No system test at 390px and 1440px pins that a trade board keeps only "◀ LISTE" on the phone and that desktop hides the trail button beside "◀ SOCIAL".
  evidence: only markup is asserted in social_page_test; the outcome depends on two CSS rules in shell-screens.css and shell-top-bar.css. A system test at both widths would settle it.

## Deferred from: build of story-bring-the-rails-side-of-the-native-apps-onto-develop-plan (2026-11-04)

- source_plan: `_bmad-output/initiative-gameble/epic-hotwire-native-apps/story-bring-the-rails-side-of-the-native-apps-onto-develop-plan.md`
  summary: A native sign-in ticket is not single-use: anyone holding its URL and state can open a session several times within two minutes.
  evidence: `NativeSignIn.player_for` only verifies the signed ticket; nothing records it as redeemed; settle with the sign-in hand-off hardening (app links instead of a custom scheme).
- source_plan: `_bmad-output/initiative-gameble/epic-hotwire-native-apps/story-bring-the-rails-side-of-the-native-apps-onto-develop-plan.md`
  summary: A push device stays linked to the last player who registered it after the session ends, and the shell does not register again after a new sign-in.
  evidence: the device token is remembered in the session and forgotten only on sign-out; settle in the shells story and the push story on real devices.
- source_plan: `_bmad-output/initiative-gameble/epic-hotwire-native-apps/story-bring-the-rails-side-of-the-native-apps-onto-develop-plan.md`
  summary: `FrenchTypographyTest` fails on develop: `fr.landings.show.share_image_alt` has a plain space before a colon.
  evidence: the failure is identical on the baseline commit; the key comes from the landing's share-image commit.
- source_plan: `_bmad-output/initiative-gameble/epic-instant-capsule-opening/story-a-capsule-opens-and-reveals-at-once-while-its-confirmation-g-plan.md`
  summary: A confirmation that lands once its hand is off the screen (reload before confirmation, hand put away or reserve switched first) drops the set celebration; goal toasts still play.
  evidence: `openingConfirmed` in `app/frontend/lib/booster_held.ts` copies only `goalsReached` when the hand on screen is not the confirmed one; online the confirmation lands well before a hand is put away, so it bites mostly offline.
- source_plan: `_bmad-output/initiative-gameble/epic-instant-capsule-opening/story-a-capsule-opens-and-reveals-at-once-while-its-confirmation-g-plan.md`
  summary: Leaving an unconfirmed (offline) hand for a card's detail loses the hand on return, since the booster page only restores an opened capsule by token.
  evidence: `CardExit.leaveFor` calls `rememberPack(token)` and `BoostersController#show` reads `OpenedPackByToken`, which finds nothing for an unopened capsule.
- source_plan: `_bmad-output/initiative-gameble/epic-instant-capsule-opening/story-a-capsule-opens-and-reveals-at-once-while-its-confirmation-g-plan.md`
  summary: The opening confirmation queue in localStorage is not tied to a player; after another account signs in on the same browser, the first player's queued token is sent, refused and dropped (nothing is lost on the server, the capsule stays unopened).
  evidence: `QUEUE_STORAGE_KEY` in `app/frontend/lib/opening_queue.ts` is a single key; clearing it on sign-out belongs with the offline-screen story's sign-out cleanup.

- source_plan: `_bmad-output/initiative-gameble/plan-season-names.md`
  summary: A timer of `annonce_controller.ts` (line 106, `postLive`) fires after its test is torn down and throws "Cannot read properties of undefined (reading 'posted')" at `lib/annonce.ts:67`, failing `npm run test:js` at random.
  evidence: Seen in 3 of 7 full vitest runs on 2026-11-15, with all 1388 tests passing; the file alone passes, and later runs on both the baseline and the branch came out clean, so it is load- or order-dependent and predates this change.

- source_plan: none
  summary: Achievements for actions that leave no trace today — complete 10/25/50 goals (reached goals are deleted silently, so a counter from 0), change avatar 1/5 times, look at the GitHub repo and the support page (clicks on SOURCE_CODE_URL and DONATION_URL in ExternalLinksHelper, recorded by a POST since GETs never write).
  evidence: Split on 2026-11-16 from the achievements-wave request; it needs new per-player counters and a click beacon, independent of the metrics built on existing data.
- source_plan: none
  summary: Profile-visit achievements — view another player's profile 1/5/20 times and receive 10/50/100 visits, one visit at most per visitor/profile per hour, recorded by a POST beacon from the public profile; deletion, export and the legal text must cover the new data.
  evidence: Split on 2026-11-16 from the achievements-wave request; it adds a personal-data table and its privacy coverage.
- source_plan: none
  summary: A "join the gameble Discord" achievement verified by a Discord bot that checks guild membership of the player's linked Discord identity (Clerk oauth_discord); the author creates the bot and adds its token and the guild id to the credentials.
  evidence: Split on 2026-11-16 from the achievements-wave request; it is an external integration that waits on the author's bot setup.
- source_plan: none
  summary: A "contribute to the code" achievement the author grants by hand from the back office.
  evidence: Split on 2026-11-16 from the achievements-wave request; it needs a new back-office action, independent of the metric-based achievements.

- source_plan: `_bmad-output/initiative-gameble/plan-repost-set-tiers.md`
  summary: FeedsControllerTest "the counters of a page are read in one query whatever the number of entries" fails when run alone or with few files (2 reaction queries instead of 1).
  evidence: fails on baseline e34e9da0 with `bin/rails test test/controllers/feeds_controller_test.rb:777`; passes in the full run, so it is order-dependent.
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-every-card-s-detail-shows-its-duel-profile-recomputed-each-m-plan.md`
  summary: `Game::DuelMeasures` treats every published season as regular; when the tribute season of exotic cards lands, its card-seasons must get no duel stats row.
  evidence: no season kind or tribute season exists yet (exotic cards parked); the measures filter only `status = 'published'` and `rarity IS NOT NULL` (`app/domains/game/app/queries/game/duel_measures.rb`).
  resolved: no longer applies: the exotic cards and their tribute season are dropped (author, 2026-12-07).
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-every-card-s-detail-shows-its-duel-profile-recomputed-each-m-plan.md`
  summary: `LibraryControllerTest` "a player sees their unique cards…" fails on develop: it still expects the all-seasons rarity legend figure ("3 / 155") that the shell commit dropping the all-seasons column removed.
  evidence: `test/controllers/library_controller_test.rb:119`, Expected ["3 / 150", "3 / 155"], Actual ["3 / 150"]; the commit `f22bf3b7` changed the legend and its shell and booster tests but not this one; unrelated to the duel stats.
  resolved: `f62dd90d` brought the test level; it expects "3 / 150" alone (refactor sweep of the duel stats and decks epic, 2026-11-16).
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-every-card-s-detail-shows-its-duel-profile-recomputed-each-m-plan.md`
  summary: After a season publication between two Mondays, the next Monday's last weekly percentiles are the season run's values, not the previous Monday's, so the Monday feed entry and the editor's arrows miss what moved between that Monday and the publication.
  evidence: a `first` or `weekly` run copies the row's current percentiles into the weekly ones (`Game::DuelStatRows#weekly_percentiles`), and a `season` run has already replaced those current percentiles; the row keeps one previous set only. Two ways out, an author's choice: a second set of stored percentiles (the last weekly run's), or a season run that keeps the rows of card-seasons already ranked and ranks only the new season (groups are per season, so the old rows stay consistent). The Monday feed entry story reads these percentiles first; it bites from the first season published after the duel stats ship.

## Deferred from: build of story-a-player-builds-a-deck-of-twelve-cards-in-the-deck-editor-plan (2026-11-15)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-a-player-builds-a-deck-of-twelve-cards-in-the-deck-editor-plan.md`
  summary: Deck-blocked copies read as "in a trade" on the collection grid, the set album and the card page until `Game::ReservedCopies` gains the in-deck share.
  evidence: the deck operations raise `game_holdings.reserved` and `Game::ReservedCopies` computes `in_trade` as reserved minus listings (`app/domains/game/app/queries/game/reserved_copies.rb`); the epic gives the in-deck share to the story naming deck cards on the trade, sale and entrust screens; staging only, since release 1.4 ships the epic together.
  resolved: `Game::ReservedCopies` returns the in-deck share, and the grid, album and card page read "Dans un deck" (story-a-deck-card-s-copy-is-named-and-freed-on-the-trade-sale-and-plan, 2026-11-15).
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-a-player-builds-a-deck-of-twelve-cards-in-the-deck-editor-plan.md`
  summary: `npm run test:js` sometimes exits 1 on an unhandled error from `annonce_controller.test.ts` (`posted` reading `state` of a disconnected controller from a timer), while every test passes.
  evidence: reproduced on the baseline `ad7a35b8` in a clean worktree (132 files, 1388 tests passed, 1 unhandled error, exit 1); `app/frontend/controllers/annonce_controller.ts:180` `postLive` runs from a timer after disconnect; unrelated to the deck editor.

## Deferred from: build of story-each-monday-the-feed-says-the-cards-standing-has-moved-plan (2026-11-15)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-each-monday-the-feed-says-the-cards-standing-has-moved-plan.md`
  summary: After a season publication between two Mondays, the Monday feed post (and later the deck editor's arrows) compares with the season run's percentiles, not the previous Monday's, so the moves of the first part of that week are never reported.
  evidence: `Game::DuelStatRows` rotates the last weekly percentiles on every non-season run from the previous row's percentiles, which a mid-week season run has replaced; the post reads the stored `*_weekly_percentile` (`Game::DuelProfiles.weekly_changes`). Keeping last Monday's values across a season run needs a second set of columns in `game_duel_stats`; seasons are published a few times a year.

## Deferred from: build of story-the-duels-tab-the-duels-screen-with-the-player-s-decks-and-e-plan (2026-11-15)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-the-duels-tab-the-duels-screen-with-the-player-s-decks-and-e-plan.md`
  summary: The native apps' five tabs (DUELS in MARCHÉ's place, ÉCHANGES starting at `/exchanges`) were changed in code only and never compiled or run; a build of both apps must check the tabs, the `atRoot` rule for `/trades` and `/market`, and the new `tab-duels` icon before the apps are submitted.
  evidence: no Swift or Kotlin toolchain on the build machine; `mobile/ios/Gameble/Tabs.swift`, `mobile/android/app/src/main/java/net/gameble/app/Tabs.kt`, `res/layout/activity_main.xml` (`duels_host`), `res/values{,-fr}/strings.xml` (`tab_duels`); submitting the apps is the author's.
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-the-duels-tab-the-duels-screen-with-the-player-s-decks-and-e-plan.md`
  summary: On the market screens a gap shows between the ÉCHANGES sub-tab bar and the market panel, since the market keeps its own top padding.
  evidence: `app/views/exchanges/_tabs.html.erb` renders above the `market-tab` frame, whose `.market-screen` keeps its padding (`app/frontend/styles/exchanges-tabs.css`); cosmetic.

## Deferred from: build of story-refactor-sweep-plan (2026-11-16)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-refactor-sweep-plan.md`
  summary: A failed or throttled deck deletion, and a deck removal with no referer, land on the new-deck editor rather than the Duels screen.
  evidence: `app/controllers/decks_controller.rb` (`throttle_player ... path: -> { new_deck_path }`, `redirect_refused(..., new_deck_path)`) and `app/controllers/deck_removals_controller.rb` (`throttle_player` path, `redirect_back_or_to new_deck_path`); the removal's two are asserted in `test/controllers/deck_blocked_copies_test.rb:127,138`, the deletion's two by no test; a leftover of the editor being built before the Duels screen; moving them changes where a player lands, so it is a story, not cleanup.
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-refactor-sweep-plan.md`
  summary: `TradeSuggestions.still_spared` and the suggestions' `Spare.copies` still count free copies through `FreeEditions`, beside the one spare rule of `Game::SpareCopies`.
  evidence: `app/domains/game/app/queries/game/trade_suggestions.rb` (`still_spared`, `DUPLICATE_COPIES`); the two differ only on unrated editions, so reading `SpareCopies` there changes which suggestions survive.
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-refactor-sweep-plan.md`
  summary: The duel profile's bar copies the progress-bar rules other screens repeat, and its day format the `:long_day` / `:long_day_first` choice four other helpers repeat.
  evidence: `app/frontend/styles/duel-profile.css` beside `hub-daily-sets.css` (`.set-row__bar`) and the other stylesheets styling `progress`; `DuelProfileHelper#duel_profile_date` beside `card_details_helper.rb`, `card_backs_helper.rb`, `custom_sets_helper.rb` and `market_health_helper.rb`; one shared class and one helper touch screens outside the epic.

## Deferred from: build of story-the-phone-duel-screen-calls-answers-and-reveals-each-round-a-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-the-phone-duel-screen-calls-answers-and-reveals-each-round-a-plan.md`
  summary: After ANNONCER or RÉPONDRE fires, the button stays `aria-disabled` if the request fails at the network level, so the player must change a choice to retry.
  evidence: `app/frontend/controllers/duel_controller.ts` (`release` disables the button and calls `requestSubmit()`); the retry and "ENVOI…" state belong to the dropped-connection entry (43.7).
  resolved: entry 43.7 (2026-11-17): `duel#failed` shows the sending label on the button and sends the same form again every 2 s while the move's timer runs; a resent move refused by its `move_number` comes back without an alert.
- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-the-phone-duel-screen-calls-answers-and-reveals-each-round-a-plan.md`
  summary: "Joué" over a 12-column deck thumbnail (about 26 px wide at 390 px, about 22 px at 320) may clip; unverified, needs a real-phone look.
  evidence: `app/views/duels/_deck.html.erb`, `app/frontend/styles/duel-board.css` (`.duel-deck__played`, `overflow: hidden` on the item); hitl follow-up with the 400 ms touch guard, the flip, the drawn-card slide and a screen-reader pass.
- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-the-phone-duel-screen-calls-answers-and-reveals-each-round-a-plan.md`
  summary: The rematch's availability is read when the result is rendered; a friend going offline later shows on reload only.
  evidence: `app/models/duel_screen.rb` (`rematch` reads `Game::ReachableFriends` at render; the result board is pushed once at the finishing move).

## Deferred from: build of story-a-dropped-connection-or-a-reload-never-breaks-a-duel-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-a-dropped-connection-or-a-reload-never-breaks-a-duel-plan.md`
  summary: The native apps are not changed: a native tab or top-bar destination does not yet count as a disconnection through native code, and the native DUELS tab badge is not wired.
  evidence: no Swift or Kotlin toolchain on the build machine; `mobile/` untouched; on the web the lease lapses 20 s after the page leaves.
- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-a-dropped-connection-or-a-reload-never-breaks-a-duel-plan.md`
  summary: After a move's timer has run out the button keeps its sending label until a board arrives; a cable that never connects shows no own-connection banner; the resume bell line also shows on the duel's own page.
  evidence: `app/frontend/controllers/duel_controller.ts` (`resend`), `app/frontend/lib/duel_link.ts` (`linkChecked`), `Game::BellItems.duel_seats`.
- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-a-dropped-connection-or-a-reload-never-breaks-a-duel-plan.md`
  summary: Every board push also renders the connection slot and the absence sweep re-pushes an unchanged slot every 10 s while a seat is away; the load is unmeasured.
  evidence: `app/jobs/duel_stream_job.rb`, `app/jobs/duel_absence_job.rb`; epic Unknown: live duel load.

## Deferred from: build of story-refactor-sweep-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-refactor-sweep-plan.md`
  summary: `CallRound` and `AnswerRound` open their locked block with the same four steps (`role_of`, `duel.rules`, a turn check, `card_in_hand`) and differ only in the turn predicate; a shared step would need a turn-kind argument that reads no better than the two short blocks.
  evidence: `app/domains/game/app/operations/game/call_round.rb` (`calling`), `app/domains/game/app/operations/game/answer_round.rb` (`answering`).
- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-refactor-sweep-plan.md`
  summary: `duel_sheet_controller.ts` and `duel_received_controller.ts` both carry `guard` and the open-attribute `keepOpen`, and the two clock controllers both set `TICK_MS = 250`; each is a one-to-three-line copy between two Stimulus controllers.
  evidence: `app/frontend/controllers/duel_sheet_controller.ts`, `duel_received_controller.ts`, `duel_clock_controller.ts`, `duel_link_controller.ts`.

## Deferred from: build of story-ten-duel-achievements-and-the-duelliste-card-back-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-ten-duel-achievements-and-the-duelliste-card-back-plan.md`
  summary: Built before the duel capsule ticket, on purpose; nothing of this ticket needs the duel pack kind, `duel_day` or the Fortune columns, but the capsule ticket's emblem grid and its `origin_canisters.mjs` entry are still to come, and the Duelliste back draws its own crossed blades.
  evidence: `script/pixel_art/named_backs.mjs` (the `duelliste` design) and `script/pixel_art/origin_canisters.mjs` (no duel origin yet); the capsule ticket may reuse the DESIGN.md emblem grid for both.
  resolved: the duel capsule ticket added the DESIGN.md emblem grid and the duel origin to `origin_canisters.mjs`; the Duelliste back keeps its own motif, seven rows of blades over two cards in the back's own palette, because the emblem's 17 × 17 grid leaves no room for the cards; the two blade drawings do not share data and nothing contradicts DESIGN.md (2026-11-17).
- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-ten-duel-achievements-and-the-duelliste-card-back-plan.md`
  summary: The ticket names a flavour per achievement, but the achievement locale structure has only a name and a condition per key, so no flavour was added.
  evidence: `config/locales/en.yml` and `config/locales/fr.yml` (`achievements.names`, `achievements.conditions`); no flavour key exists for any of the 30 earlier achievements.

## Deferred from: build of story-the-first-real-win-of-the-day-gives-a-duel-capsule-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-the-first-real-win-of-the-day-gives-a-duel-capsule-plan.md`
  summary: The winner's top-bar capsule chips do not update on the duel's closing push; they read the new capsule on the next page load.
  evidence: `PlayerStream` turns `Game::DuelFinished` into a duels notice only, and the event carries no capsule case.
- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-the-first-real-win-of-the-day-gives-a-duel-capsule-plan.md`
  summary: A published season with an empty tier makes `Game::DrawPool.current` raise inside the finishing move, as it already does when a capsule opens; the duel then cannot finish until the season is repaired.
  evidence: `Game::DuelCapsule.award` calls `Game::DrawPool.current` only for a granted win; a season cannot be published with an empty tier.

## Deferred from: build of story-the-profile-and-the-duels-screen-show-the-player-s-record-an-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-the-profile-and-the-duels-screen-show-the-player-s-record-an-plan.md`
  summary: DERNIERS DUELS reads each row's opponent with its own query, up to ten per Duels screen load, because the accounts domain has no query for several players at once.
  evidence: `DuelHistory#rows` calls `Accounts::PlayerById` per result; `Accounts::PlayersById` does not exist.
  resolved: `Accounts::PlayersById` reads the opponents of all rows in one query (refactor sweep of the epic, 2026-11-17).

## Deferred from: build of story-refactor-sweep-plan (2026-11-17, epic-duel-capsule-record-and-achievements)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-refactor-sweep-plan.md`
  summary: Three drawings of crossed blades exist (the 17 × 17 canister emblem, the 7 × 7 achievement glyph, the Duelliste back's motif) and the DUELS tab icon is a fourth; they differ in size and palette on purpose, so a shared grid would change the art.
  evidence: `script/pixel_art/origin_canisters.mjs` (`BLADES`), `script/pixel_art/export.mjs` (`ACHIEVEMENT_GLYPHS.blades`), `script/pixel_art/named_backs.mjs` (`duelliste`).
- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-refactor-sweep-plan.md`
  summary: `Game::DuelCapsule.award` returns `nil` both when nobody won and when the winner is removed or the pool is missing; a named constant for it would add a value no caller reads.
  evidence: `app/domains/game/app/models/game/duel_capsule.rb`, `app/domains/game/app/operations/game/answer_round.rb` (`finish`).

## Deferred from: code review of plan-grand-inventaire-screen (2026-11-19)

- The pace-line pioneer link for a friend of a friends-only pioneer has no test; only `GrandInventoriesController` builds the friends set. Resolved 2026-11-19: test added.
- The back link to a Grand Inventaire page past 60 cards has no test; it needs a 61-card fixture. Resolved 2026-11-19: test added.
- source_plan: `_bmad-output/initiative-gameble/epic-market-volume/story-the-confier-wanted-table-applies-every-choice-in-one-validat-plan.md`
  summary: ApplyWantedChoices' `stamp_not_covered` and `start_below_minimum` refusals reuse keys needing `%{amount}`/`%{rarity}` that `Refused(line:, code:)` does not carry.
  evidence: `t("errors.game.#{code}")` on those codes raises MissingInterpolationArgument; the Confier table view must either get the values on `Refused` or new keys.
  resolved: the Confier wanted table story (2026-11-23): `Refused` gains `amount:` (the rarity's minimum on `start_below_minimum`, the validation's whole stamp shortfall on `stamp_not_covered`); `Market::WantedChoicesController` interpolates it with the line's rarity name, and the operation test asserts both messages render.
- source_plan: `_bmad-output/initiative-gameble/epic-market-volume/story-the-confier-wanted-table-applies-every-choice-in-one-validat-plan.md`
  summary: ApplyWantedChoices tests miss the deleted-seller `:player_required` path and `no_rarity` on auction and order lines.
  evidence: apply_wanted_choices_test.rb sets only `banned_at` and asserts `no_rarity` only on an entrust line.
- source_plan: `_bmad-output/initiative-gameble/epic-market-volume/story-the-confier-wanted-table-applies-every-choice-in-one-validat-plan.md`
  summary: ApplyWantedChoices and SellToOrder read `now` before taking locks, so an order expiring during the lock wait can still be served.
  evidence: `now = Time.current` precedes `TradeLocks.players`; the recheck and `served_at` use it.

## Deferred from: code review of the market-volume epic (2026-11-23)

- The non-Turbo HTML response of `Market::ArchivePurchasesController#create` has no test; the form lives in a turbo frame, so the fallback is rarely reached. Model it on the slot purchase "without Turbo" test.
- The wanted result panel is both a live region (`role="status"`) and receives focus on its heading; whether a screen reader reads it twice is unverified. A screen-reader pass settles it.
- Capsule quick entrust (`EntrustmentsController#create`, JSON) entrusts wanted copies without the set-apart step. Decided 2026-11-23: leave as is.

- source_plan: `_bmad-output/initiative-gameble/plan-back-office-settings-help.md`
  summary: The back-office labels of feed_threshold_multiple and unusual_maximum_multiple say "multiple of the average" but the code multiplies the rarity minimum price and the current auction price.
  evidence: `feed_entry.rb:102` uses `feed_threshold_multiple * minimum_price`; `annonce_confirm.ts:8` uses `unusualMultiple * price`; the new help texts state this, beside the contradicting labels.

- source_plan: `_bmad-output/initiative-gameble/plan-vip-badge-beyond-profiles.md`
  summary: Duel, Grand Inventaire and home views call `Game::SupporterStatus.for_players` from the template instead of a helper or controller.
  evidence: `duels/_header.html.erb`, `duels/_history.html.erb`, `duels/_online.html.erb`, `grand_inventories/_pioneer_boards.html.erb`, `pages/_grand_inventory_panel.html.erb`; the duel header runs it on every board broadcast.

## URGENT, next session: the author, testing v1.4.1-rc.1 (2026-11-25)

- The buy-order form does not say which editions an order covers or why its minimum is what it is. On Wizard101 the form shows the goal's edition (S5, Rare) on the left, yet asks "Au moins 13", the Common minimum, because an order covers every published edition of the card and the lowest rarity sets the floor (`Market::OrdersController#load_terms`, `Catalog::PublishedCardRarities`). The author read it as a broken minimum. Make it clear on the form, for a new and an existing order: which editions and rarities the order reaches, which one its price can buy at the price typed, and why the floor is that rarity's minimum; the "rarities reached" line removed earlier after the author's feedback hid exactly this, so the fix must stay short. Author: "c'est vraiment pas clair cette partie il faudra l'améliorer".
- source_plan: `_bmad-output/initiative-gameble/plan-long-lists-pages.md`
  summary: A `rel=next` link opened as HTML (new tab, middle-click, Hotwire Native tap) shows page N alone; `/inventory/sets` HTML drops `page`; a worn title listed on page 1 is missing from page N.
  evidence: same fallback as `decks/_pages` and `markets/_pages`; the automatic load through `next-page` is unaffected. Accepted as is by the author (2026-11-30). Native: `^/(en|fr)/me/sheets/` would open page 2 of the titles as a new modal sheet.
- source_plan: `_bmad-output/initiative-gameble/plan-deck-editor-local-index.md`
  summary: The deck editor's sort options keep `?sort=` hrefs the server ignores; middle-click opens the default order.
  evidence: `DeckEditorHelper#deck_sort_links`; `DecksController` no longer reads `sort`.
- source_plan: `_bmad-output/initiative-gameble/plan-duel-first-feedback.md`
  summary: The spec and duel rules still say a live shot lasts 8 seconds; it is now 30.
  evidence: spec-gameble.md and duel-rules.md name 8 seconds, and duel-rules.md derives a 3-minute longest duel from it.
- source_plan: `_bmad-output/initiative-gameble/epic-menu-themes/story-refactor-sweep-plan.md`
  summary: Without script, choosing a menu theme redirects to Me with the theme sheet closed, where the card back's sheet reopens on the back just chosen.
  evidence: `MenuThemesController#chosen` sets no flash, while `own_profiles/_back_sheet` reopens from `flash[:chosen_back]`; new behaviour, left out of the cleanup sweep.
- source_plan: `_bmad-output/initiative-gameble/epic-menu-themes/story-refactor-sweep-plan.md`
  summary: The menu theme picker was never tried in the native apps, where its sheet is its own document.
  evidence: the root's `data-menu-theme` is kept in step with each rendered page and with the `gameble:menu-theme-chosen` event; whether the page under a native modal sheet takes the new colours is unverified. Settle it on a device, with the native release checklist.

## Deferred from: build of story-the-contract-release-after-the-beta-plan (2026-12-09)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-beta-rewards-record-and-release/story-the-contract-release-after-the-beta-plan.md`
  summary: Drop `game_duels.practice`, `game_duels.bot_archetype` (with `game_duels_bot_archetype_check`) and `game_feed_entries.moves` in the next contract release, once a release whose `Game::Duel` and `Game::FeedEntry` carry them in `ignored_columns` is deployed; each drop is then a plain `remove_column` under `safety_assured`, and no check needs replacing (`game_duels_version_2_shape_check` already names neither column, and the `duel_stats` checks that named `moves` are gone).
  evidence: `v1.4.9`'s models load every column and, with `partial_inserts` off under `load_defaults 8.1`, `Duel.create!` and `FeedEntry.create!` (`record_repost`) insert them; Kamal boots the new container (`db:prepare` in its entrypoint) while the old one still serves, so dropping the columns in the same release breaks the old container's challenges and reposts until the switch.
