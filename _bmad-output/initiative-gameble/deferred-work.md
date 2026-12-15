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
  summary: `Catalog::UpsertDraftCard` given texts under both `"en"` and `:en` keeps one silently.
  evidence: Story 2.2 review finding 7, rejected (low). `Steam::CardMapping`, the only caller, builds string keys; a guard would add a branch for no current caller.
  note: `Catalog::UpsertDraftCard` is now `Catalog::UpsertCardIdentity`; the key folding is in `Catalog::CardWriting#validate_texts`.
- source_plan: `_bmad-output/initiative-gameble/epic-steam-catalog/story-refactor-sweep-plan.md`
  summary: No test makes the real `Catalog::UpsertDraftCard` fail inside its own transaction under `Steam::ImportCardsPage`'s per-card savepoint; the refused-card test uses a double that fails after a real upsert.
  evidence: Story 2.5 review note, rejected (low). The path is covered by the double's rollback and by the reading of dry-operation's ActiveRecord `transaction`.
  note: `Catalog::UpsertDraftCard` is now `Catalog::UpsertCardIdentity` plus `Catalog::StageCardSeason`, under the savepoint in `Steam::ImportCardsPage#write_card`.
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
  note: the write is now `Accounts::SignInThroughIdentity#store_persona_name`.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-architecture-conformance-plan.md`
  summary: Enqueuing from a GET under the read-only role is proven only with the test queue adapter: in development and production Solid Queue writes through `SolidQueue::Record`, its own connection class (`config.solid_queue.connects_to`), which the `reading` role switch on `ApplicationRecord` does not touch. No GET enqueues today; check it in development the first time one does.
  evidence: `test/controllers/read_only_requests_test.rb` ("a GET may enqueue a job") runs on the `:test` adapter; the test environment configures no Solid Queue database.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-architecture-conformance-plan.md`
  summary: No test builds the CSP `report-uri` (Sentry) or the development Vite policy; both are decided at boot. Before reading the report-only release's violations, check once that the deployed response's `Content-Security-Policy-Report-Only` header carries `report-uri https://…/api/<project>/security/?sentry_key=…`. Mission Control's inline scripts will report on every `/back-office/jobs` load meanwhile (administrators only).
  evidence: Story 8.4 review (verification gap); `test/initializers/sentry_test.rb` keeps `SENTRY_DSN` blank in the suite, so the branch never runs.
- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/story-booster-island-phone-plan.md`
  summary: On the phone the stage leaves about 16px above the large card at 510px, so a Légendaire's jump is about 9px (60 % of that room) and every reveal's swell is damped to a quarter (`phoneSwell`) to stay clear of the caption plate 8px below; a taller stage on taller phones would give the jump its room.
  evidence: Story 8.12; `app/frontend/lib/booster.ts` (`phoneJump`, `phoneSwell`), `app/frontend/styles/booster.css` (the phone's `.booster__shake` rows).
  note: `phoneJump` and `phoneSwell` are now in `app/frontend/lib/booster_motion.ts`.

- source_plan: `_bmad-output/initiative-gameble/epic-friends-and-trades/story-fixes-from-the-epic-retrospective-plan.md`
  summary: "One unanswered invitation per sender and recipient" is enforced only by app code under the pair lock; the unique index covers pending rows only.
  evidence: `index_game_invitations_one_pending_per_pair` is partial on `status = 'pending'`, while `SendInvitation` now refuses `:already_sent` for ignored rows too. An index on `status IN ('pending', 'ignored')` needs an expand/contract migration.
- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-a-searchable-list-of-players-in-the-back-office-plan.md`
  summary: The back-office players search reads `persona_name ILIKE '%…%'` with no index, so each search scans `accounts_players`.
  evidence: Story 7.18 added no migration (its plan rules out a search index); a scan is instant at launch's player count. Once players number in the hundreds of thousands, a `pg_trgm` GIN index on `persona_name` (the extension in one migration, the index built concurrently in its own) keeps the search fast.

## Deferred from: code review of story-themes-franchises-studios-hall-of-fame-and-the-ufos-replace-plan (2026-10-12)

- No test renders the French back-office season preview with zero UFOs, which relies on the plural `zero` form of `back_office.seasons.preview.ufos`; add it to the French verdict test of `test/controllers/back_office/seasons_controller_test.rb` with a draft whose every card has a theme.

## Deferred from: closure of epic-space-terminal-redesign and epic-space-terminal-screens (2026-10-13)

- source_plan: `_bmad-output/initiative-gameble/epic-space-terminal-redesign/epic-space-terminal-redesign-retrospective.md`
  summary: The card tilt still registers a non-passive `touchmove` listener, which can delay scrolling on a phone.
  evidence: `app/frontend/` tilt.ts registers it; its earlier deferred entry was removed in the 2026-10-12 triage (7285ddc) with no other home. Found by the epic's closure check.

## Deferred from: build of story-rarity-follows-popularity-the-rating-only-orders-games-of-eq (2026-10-13)

- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/story-rarity-follows-popularity-the-rating-only-orders-games-of-eq-plan.md`
  summary: The development seeds stamp the current prestige VERSION on scores the formula never computed (`prestige_score: number.to_f`, review counts set apart), so local rarities contradict the rule the how-it-works screen states.
  evidence: `db/seeds.rb:31-34`. Pre-existing; more visible now that the score is the review count. A fix computes the score with `Steam::PrestigeScore.call(percent_positive:, review_count:)`.

## Deferred from: split of story 7.10 at the start of its build (2026-10-14)

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/story-the-phone-tray-s-thumbnails-in-pixel-art-plan.md`
  summary: Cover the phone tray's filtered thumbnails with a test (a filled slot marked `data-art="drawn"` or `"plain"`, a failed cover leaving the canvas hidden and the frame and rarity icon).
  evidence: Vitest runs in a node environment with no DOM, so no component test can render the tray, and the system tests that would assert it are disabled until they are rebuilt; the quick review found no test of the thumbnail beyond the palette prop.

## Deferred from: refactor sweep of epic-easier-trades (2026-10-19)

- source_plan: `_bmad-output/initiative-gameble/epic-easier-trades/story-refactor-sweep-plan.md`
  summary: The trade picker's worst scroll frame stays close to the 100 ms bound 18.4 set: 78 to 94 ms at 390 px with a 4× CPU slowdown and 3,000 cards a side, the cost being a page of 36 picker cards and then their 36 faces, each with its `card-art` and `tilt` controllers, inserted at once.
  evidence: 18.4 measured 83 to 107 ms in single runs; the sweep re-measured a median of 89 ms on a re-seeded database. Levers left: smaller pages or face batches, or fewer controllers per picker face; `content-visibility` on the picker cards would clip the picked ring and the focus outline. Worth settling on a real phone on staging before acting.

## Deferred from: the retrospective of epic-brotherhood (2026-10-21)

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Reconcile the epic file's R2, R3 and Done when 1 with the claim model of ticket 6.17: the reward is earned as a waiting reward, claimed by a button and refused while the reserve holds ten packs; tell `epic-card-backs.md` that the pack-bearing event is `Game::GoalRewardClaimed`.
  evidence: Action item 1 (finding F4): the epic still says the reward pack lives outside the cap of ten and that every contributor receives it; the author decided otherwise in 6.17 (`claim_goal_reward.rb:39,65`, `reserve.rb:17`).

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Fold the epic 6 leftovers into `epic-human-readable-codebase`: the planning ids still in `weekly_goal.rb`, `sum_weekly_goal_job.rb`, `grant_goal_rewards_job.rb`, `pack_opened_feed.rb`, `event_store.rb`, and the five friends-and-trades migrations; optionally read the rarity tier through `Catalog::CardSeasonTiers` in `pack_opened_feed.rb` and `trade_accepted.rb`, and share the feed visibility rule between `FeedEntries` and `NewFeedEntries`.
  evidence: Action item 3 (findings F1, F2, F3; previous-retro item 9): `pack_opened_feed.rb:15-16`, `trade_accepted.rb:15-16`, `feed_entry.rb:93` against `card_season_tiers.rb:10-13`; `feed_entries.rb:55-60` against `new_feed_entries.rb:22-23`.

- source_plan: `_bmad-output/initiative-gameble/epic-brotherhood/epic-brotherhood-retrospective.md`
  summary: Cover the live paths in the rebuilt system tests: the hub gauge refresh, the ticker (placement, window width, red square, loop join), the achievement toast during a reveal, the repost toast in the phone zoom; and check the three layout items the sweep did not verify.
  evidence: Action item 5 (finding F14): the live paths rest on model and vitest tests and on the author's staging walk; the system tests run only before a production release now.

## Deferred from: the retrospective of epic-public-launch-readiness (2026-10-21)

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Reconcile ticket 7.39 with what was built: amend its Verify and description (the suite runs once before a production release, agents run targeted tests), record the deviation in the epic notes, record the first real run of the gate after the first production release past e1cf6b75, and decide whether the release checks in `deploy-production.yml` run before the suite.
  evidence: Action item AI-2: the closed Verify asked for ten local and five CI runs; only one manual run of `system-tests.yml` exists and the path called by the production deploy has never run on a real release.

- source_plan: `_bmad-output/initiative-gameble/epic-public-launch-readiness/epic-public-launch-readiness-retrospective.md`
  summary: Review the three pieces no lens saw twice: the self-dismiss refusal and the `ReportQueue.rows` skip (7.5), the idleness rule `GREATEST(last_seen_at, updated_at)` and the synchronous `last_seen_at` write in `SignIn` (7.14), and the legal page copy (7.3).
  evidence: Action item AI-5: tickets 7.3, 7.5 and 7.14 closed with `followup_review_recommended: true` and no second pass.

- source_plan: `_bmad-output/initiative-gameble/epic-visitor-landing/epic-visitor-landing-retrospective.md`
  summary: The `deferred` entries of the epic's fourteen plans that stay at `built` never reached this file.
  evidence: Retrospective F17: only one entry for the epic is recorded here; the plans' `deferred` frontmatter (the motion switch's pixel icon, the roadmap page's date and sentence, the reveal demo's DOM test, the typography figures of the hub goal) is the rest.
- source_plan: `_bmad-output/initiative-gameble/epic-visitor-landing/epic-visitor-landing-retrospective.md`
  summary: Verification gaps left open: the reveal demo has no DOM test, the caches are not seen at the request level (the cache is null in tests), and `readable` swallows `ReadOnlyError`.
  evidence: Retrospective F8, F14, F15 and F9.

- source_plan: `_bmad-output/initiative-gameble/epic-card-catalog/epic-card-catalog-retrospective.md`
  summary: The epic's text still says a not-owned card shows the real card for everyone (R2, Done when 3) and that set albums keep missing slots (Done when 1); walkthrough tickets 16.26 and 16.24 changed both.
  evidence: Reconciliation section of the retrospective, 2026-10-27.
- source_plan: `_bmad-output/initiative-gameble/epic-season-preparation/epic-season-preparation-retrospective.md`
  summary: Epic 11 is accepted by the author on 2026-10-27 with open items: no dedicated test proves a published season never changes, and promote or discard and the themes page were never tried on staging with a real import.
  evidence: Retrospective, acceptance decision.

## Deferred from: the staging deploy of the 1.2.0 candidate (2026-10-28)

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-sign-in-with-clerk-and-with-a-provider-other-than-steam-plan.md`
  summary: Prove that every screen renders for a player with no Steam id and a generated handle.
  evidence: No view dereferences steam_id, but no request test signs in such a player; slice 2 adds the sign-in that makes it testable.

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan.md`
  summary: A Clerk user who signs in again between its erasure commit and the erasure job is deleted with its new account.
  evidence: The new sign-in registers a player keyed on the Clerk user id, then the job deletes that Clerk user; only possible within seconds of an erasure.

- source_plan: `_bmad-output/initiative-gameble/epic-cleanup-1-2-0/story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan.md`
  summary: Name Clerk and the identities in the data export file itself.
  evidence: ExportOf lists identities by provider; the privacy notice names Clerk but the export carries no processor wording.

## Deferred from: code review of story-the-sign-in-screen-offers-discord-google-and-email-through-clerk-plan (2026-10-29)

- The Stimulus controller `clerk_sign_in_controller.ts` has no test of its wiring (submit on `signedIn`, buttons re-enabled after a failure, the Discord and Google strategy whitelist). A mocked vitest of the controller fits.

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

## Deferred from: build of story-a-card-list-that-scrolls-without-end-plan (2026-11-03)

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-card-list-that-scrolls-without-end-plan.md`
  summary: Without JavaScript the card list's pastilles open nothing: each is a link to its sheet, a closed `<dialog>`, so its chips cannot be reached; only the search and the APPLY button remain. The set album and the public profile collection keep the FILTRES zone, which works without script.
  evidence: `bottom_sheet_opener` gives the pastille an `href` to the dialog's id, and a closed dialog does not open on its fragment. A page rule such as `.bottom-sheet:target` showing the dialog in place, with the noscript APPLY button, is the cheap way back; still waiting on the author.
- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-a-card-list-that-scrolls-without-end-plan.md`
  summary: In an open filter sheet, CLEAR ALL sits behind the modal, and the sheet has no done or per-group clear button; it closes only by its ✕, its scrim or a drag.
  evidence: `_filter_row.html.erb` puts each group, then its status line, in the sheet; the form's clear link stays below the pastille row. A done button or a per-group clear is a UX choice for the author.

## Deferred from: code review of story-a-header-that-fits-on-a-phone-plan (2026-11-04)

- iOS rubber-band scroll at the page bottom may reveal the header, the header stays pinned after keyboard focus, and toasts sit at the header offset while it is hidden. Settle on a real iPhone.
- The bank detail's countdown is rendered once and does not follow a bank change (low, cosmetic).
- The collection screen showed the G button without a capsule counter; the build already recorded it and the screen list has grown since, so re-check on the iPhone pass.

## Deferred from: code review of story-four-tabs-and-no-more-plan (2026-11-04)

- Tab-current state for the pack and custom-set screens is not pinned by a test — deferred: low, needs fixtures with tokens; add to the phone tabs table on the next touch

## Deferred from: code review of story-a-bottom-sheet-for-every-choice-plan (2026-11-04)

- No flick dismissal: a short fast swipe down leaves the sheet open (distance only) — deferred: a behaviour choice for the author, settle on the iPhone pass
- A pen pointer released outside the dialog mid-drag, or a press that ends on the scrim, may leave a drag or close the sheet — deferred: unverified, settle on a real device
- Closing on Turbo cache, the Turbo restore of an open sheet and reduced-motion spring-back have no browser test — deferred: system tests are run once before release

## Deferred from: code review of story-a-card-list-that-scrolls-without-end-plan (2026-11-04)

- The card-art system test passes without the give-up behaviour; strengthen it to fail on the old code (no art drawn while away, queue released) — deferred: needs a browser run, do it with the system tests before release
- Desktop loses the inline filters and no-JavaScript players lose filtering — deferred: a decision for the author, recorded with the pending approvals
- A sheet has no done or clear control and shows no result count button — deferred: a UX choice for the author
- The row may wrap in French with four counts at 390 px — deferred: check on the iPhone pass

## Deferred from: code review of story-sets-that-open-on-your-goals-plan (2026-11-04)

- The edition lookup behind the goal thumbnails scales with the missing cards of every goal — deferred: low until a goal on the Steam library or a very large set is slow
- Nothing announces a successful Mark as goal and focus does not move to the new tile — deferred: accessibility polish, settle with the author

## Deferred from: code review of story-open-every-capsule-from-one-thumb-plan (2026-11-04)

- The hub's focus-on-sign-in lost its browser test and the daily-collect wiring (BankRefresh.dailyCollected) has no unit test — deferred: add a welcome-pending hub focus test and a BankRefresh vitest, then run the system tests once before release
- Skip is ignored while the previous hand sinks away, and finishAnimations finishes every finite animation under the booster root — deferred: behaviour choices, settle on the iPhone pass
- The opening request is sent before the retract, so a failure or disposal in between loses the answer — deferred: low odds, check on the iPhone pass
- A bare locale origin with a query string lands on the hub instead of the capsule screen — deferred: low, rare sign-in origin

## Deferred from: code review of story-social-opens-on-trades-and-friends-plan (2026-11-04)

- Live refresh of the Social sections is asserted only as attributes — deferred: one system test next to the Social badge test, run before release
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

- A reconnecting trade-seen controller posts again and each post publishes an event; a failed post is ignored — deferred: low until noticed, publish only when the marker changes
- An answer older than seven days leaves the bell unseen, against the commit title — deferred: the window is the plan's decision, confirm with the author
- The trade_id foreign key has no index of its own — deferred: add with the next migration touching the table

## Deferred from: code review of story-a-me-page-that-is-your-profile-edited-live-plan (2026-11-04)

- Me no longer opts out of the Turbo cache: a stale achievements badge and a dialog restored open after Back — deferred: already recorded, settle on the iPhone pass
- A showcase removal with no Referer lands on the card page instead of Me — deferred: low, pass a Me fallback if reported
- Naming still points at the removed Personalization page (partials, locale keys, routes) — deferred: a rename for the refactor sweep
- Desktop layout of the Me page and the sheets' accessibility names were not checked — deferred: iPhone and desktop pass

- source_plan: `_bmad-output/initiative-gameble/epic-phone-first-web/story-social-on-every-width-plan.md`
  summary: No system test at 390px and 1440px pins that a trade board keeps only "◀ LISTE" on the phone and that desktop hides the trail button beside "◀ SOCIAL".
  evidence: only markup is asserted in social_page_test; the outcome depends on two CSS rules in shell-screens.css and shell-top-bar.css. A system test at both widths would settle it.

## Deferred from: build of story-bring-the-rails-side-of-the-native-apps-onto-develop-plan (2026-11-04)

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
  summary: A "join the gameble Discord" achievement verified by a Discord bot that checks guild membership of the player's linked Discord identity (Clerk oauth_discord); the author creates the bot and adds its token and the guild id to the credentials.
  evidence: Split on 2026-11-16 from the achievements-wave request; it is an external integration that waits on the author's bot setup.

- source_plan: `_bmad-output/initiative-gameble/plan-repost-set-tiers.md`
  summary: FeedsControllerTest "the counters of a page are read in one query whatever the number of entries" fails when run alone or with few files (2 reaction queries instead of 1).
  evidence: fails on baseline e34e9da0 with `bin/rails test test/controllers/feeds_controller_test.rb:777`; passes in the full run, so it is order-dependent.

## Deferred from: build of story-a-player-builds-a-deck-of-twelve-cards-in-the-deck-editor-plan (2026-11-15)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-a-player-builds-a-deck-of-twelve-cards-in-the-deck-editor-plan.md`
  summary: `npm run test:js` sometimes exits 1 on an unhandled error from `annonce_controller.test.ts` (`posted` reading `state` of a disconnected controller from a timer), while every test passes.
  evidence: reproduced on the baseline `ad7a35b8` in a clean worktree (132 files, 1388 tests passed, 1 unhandled error, exit 1); `app/frontend/controllers/annonce_controller.ts:180` `postLive` runs from a timer after disconnect; unrelated to the deck editor.

## Deferred from: build of story-the-duels-tab-the-duels-screen-with-the-player-s-decks-and-e-plan (2026-11-15)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-the-duels-tab-the-duels-screen-with-the-player-s-decks-and-e-plan.md`
  summary: The native apps' five tabs (DUELS in MARCHÉ's place, ÉCHANGES starting at `/exchanges`) were changed in code only and never compiled or run; a build of both apps must check the tabs, the `atRoot` rule for `/trades` and `/market`, and the new `tab-duels` icon before the apps are submitted.
  evidence: no Swift or Kotlin toolchain on the build machine; `mobile/ios/Gameble/Tabs.swift`, `mobile/android/app/src/main/java/net/gameble/app/Tabs.kt`, `res/layout/activity_main.xml` (`duels_host`), `res/values{,-fr}/strings.xml` (`tab_duels`); submitting the apps is the author's.
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-the-duels-tab-the-duels-screen-with-the-player-s-decks-and-e-plan.md`
  summary: On the market screens a gap shows between the ÉCHANGES sub-tab bar and the market panel, since the market keeps its own top padding.
  evidence: `app/views/exchanges/_tabs.html.erb` renders above the `market-tab` frame, whose `.market-screen` keeps its padding (`app/frontend/styles/exchanges-tabs.css`); cosmetic.

## Deferred from: build of story-refactor-sweep-plan (2026-11-16)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-refactor-sweep-plan.md`
  summary: `TradeSuggestions.still_spared` and the suggestions' `Spare.copies` still count free copies through `FreeEditions`, beside the one spare rule of `Game::SpareCopies`.
  evidence: `app/domains/game/app/queries/game/trade_suggestions.rb` (`still_spared`, `DUPLICATE_COPIES`); the two differ only on unrated editions, so reading `SpareCopies` there changes which suggestions survive.
- source_plan: `_bmad-output/initiative-gameble/epic-duel-stats-and-decks/story-refactor-sweep-plan.md`
  summary: The duel profile's bar copies the progress-bar rules other screens repeat, and its day format the `:long_day` / `:long_day_first` choice four other helpers repeat.
  evidence: `app/frontend/styles/duel-profile.css` beside `hub-daily-sets.css` (`.set-row__bar`) and the other stylesheets styling `progress`; `DuelProfileHelper#duel_profile_date` beside `card_details_helper.rb`, `card_backs_helper.rb`, `custom_sets_helper.rb` and `market_health_helper.rb`; one shared class and one helper touch screens outside the epic.

## Deferred from: build of story-a-dropped-connection-or-a-reload-never-breaks-a-duel-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-a-dropped-connection-or-a-reload-never-breaks-a-duel-plan.md`
  summary: The native apps are not changed: a native tab or top-bar destination does not yet count as a disconnection through native code, and the native DUELS tab badge is not wired.
  evidence: no Swift or Kotlin toolchain on the build machine; `mobile/` untouched; on the web the lease lapses 20 s after the page leaves.
- source_plan: `_bmad-output/initiative-gameble/epic-live-friend-duels/story-a-dropped-connection-or-a-reload-never-breaks-a-duel-plan.md`
  summary: After a move's timer has run out the button keeps its sending label until a board arrives; a cable that never connects shows no own-connection banner; the resume bell line also shows on the duel's own page.
  evidence: `app/frontend/controllers/duel_controller.ts` (`resend`), `app/frontend/lib/duel_link.ts` (`linkChecked`), `Game::BellItems.duel_seats`.

## Deferred from: build of story-ten-duel-achievements-and-the-duelliste-card-back-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-ten-duel-achievements-and-the-duelliste-card-back-plan.md`
  summary: The ticket names a flavour per achievement, but the achievement locale structure has only a name and a condition per key, so no flavour was added.
  evidence: `config/locales/en.yml` and `config/locales/fr.yml` (`achievements.names`, `achievements.conditions`); no flavour key exists for any of the 30 earlier achievements.

## Deferred from: build of story-the-first-real-win-of-the-day-gives-a-duel-capsule-plan (2026-11-17)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-the-first-real-win-of-the-day-gives-a-duel-capsule-plan.md`
  summary: A published season with an empty tier makes `Game::DrawPool.current` raise inside the finishing move, as it already does when a capsule opens; the duel then cannot finish until the season is repaired.
  evidence: `Game::DuelCapsule.award` calls `Game::DrawPool.current` only for a granted win; a season cannot be published with an empty tier.

## Deferred from: build of story-refactor-sweep-plan (2026-11-17, epic-duel-capsule-record-and-achievements)

- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-refactor-sweep-plan.md`
  summary: Three drawings of crossed blades exist (the 17 × 17 canister emblem, the 7 × 7 achievement glyph, the Duelliste back's motif) and the DUELS tab icon is a fourth; they differ in size and palette on purpose, so a shared grid would change the art.
  evidence: `script/pixel_art/origin_canisters.mjs` (`BLADES`), `script/pixel_art/export.mjs` (`ACHIEVEMENT_GLYPHS.blades`), `script/pixel_art/named_backs.mjs` (`duelliste`).
- source_plan: `_bmad-output/initiative-gameble/epic-duel-capsule-record-and-achievements/story-refactor-sweep-plan.md`
  summary: `Game::DuelCapsule.award` returns `nil` both when nobody won and when the winner is removed or the pool is missing; a named constant for it would add a value no caller reads.
  evidence: `app/domains/game/app/models/game/duel_capsule.rb`, `app/domains/game/app/operations/game/answer_round.rb` (`finish`).

## Deferred from: code review of plan-grand-inventaire-screen (2026-11-19)

- source_plan: `_bmad-output/initiative-gameble/epic-market-volume/story-the-confier-wanted-table-applies-every-choice-in-one-validat-plan.md`
  summary: ApplyWantedChoices tests miss the deleted-seller `:player_required` path and `no_rarity` on auction and order lines.
  evidence: apply_wanted_choices_test.rb sets only `banned_at` and asserts `no_rarity` only on an entrust line.

## Deferred from: code review of the market-volume epic (2026-11-23)

- The non-Turbo HTML response of `Market::ArchivePurchasesController#create` has no test; the form lives in a turbo frame, so the fallback is rarely reached. Model it on the slot purchase "without Turbo" test.
- The wanted result panel is both a live region (`role="status"`) and receives focus on its heading; whether a screen reader reads it twice is unverified. A screen-reader pass settles it.


- source_plan: `_bmad-output/initiative-gameble/plan-vip-badge-beyond-profiles.md`
  summary: Duel, Grand Inventaire and home views call `Game::SupporterStatus.for_players` from the template instead of a helper or controller.
  evidence: `duels/_header.html.erb`, `duels/_history.html.erb`, `duels/_online.html.erb`, `grand_inventories/_pioneer_boards.html.erb`, `pages/_grand_inventory_panel.html.erb`; the duel header runs it on every board broadcast.

## Deferred from: later plans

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
- source_plan: none
  summary: The Organigramme tab of the La Confrérie screen (your post, the Executive Committee, one column per service, the members without a post), from mockups/brotherhood-screen/Main and Phone.
  evidence: split from the La Confrérie build on 2026-12-14 at the author's choice (three chained plans); builds second, on the screen and tabs of the first plan.
- source_plan: none
  summary: The hub's Grand Inventaire panel renamed La Confrérie (one link to the screen, members and trend, the inventory gauge and latest discovery, the viewer's post and gap to the seat), from mockups/brotherhood-screen/Hub.
  evidence: split from the La Confrérie build on 2026-12-14 at the author's choice (three chained plans); builds third.
- source_plan: `_bmad-output/initiative-gameble/plan-brotherhood-inventory-tiles.md`
  summary: Count the pioneers' week (`Game::PioneerBoard.of_period(:week)`) from the first discovery per card, as the Inventory's week scope does, so the Pioneers tile never credits a re-found edition.
  evidence: `of_period(:week)` is `FirstDiscovery.where(discovered_at: monday..)` over every edition, while `GrandInventory#discoveries_sql` for `:week` keeps one first discovery per card; a card found in season 1 and its season 2 edition found today credits the finder in the tile but not in the head.

## Deferred from plan-frames-market-sorts (2026-12-14)

- The sell/entrust "all cards" link is still a full visit. Loading it in a frame would also need, outside the grid, the "Only X" line, the hidden `card` field, the form action and the slot-purchase link to follow it. On entrust the doubles default would need to keep working too.
- source_plan: none
  summary: The pioneer ranking takes the approved mockup's shape (one period switch, a pioneer search, the Votre place tile, the fortune register's board with podium edges, reading width).
  evidence: Split from the detail-screens redesign so the sets page and the pioneer ranking each get their own plan; built right after plan-brotherhood-sets-page-redesign.

- source_plan: `_bmad-output/initiative-gameble/epic-daily-pixel/story-today-s-puzzle-is-drawn-and-its-cover-served-pixelated-plan.md`
  summary: A Daily Pixel game whose cover is permanently unusable leaves that day's puzzle never playable, so the draw needs a rule to pick another game after the render keeps failing.
  evidence: `DailyPixelStepsJob#perform` rescues `CardShareImage::Art::Unusable` and `Vips::Error`, reports and returns, and `DailyPixelJob` enqueues the same render every 10 minutes; `Current` stays nil. Medium: one bad cover costs a whole day of puzzle for every player.

## Deferred from: final review of epic-daily-pixel (2026-12-15)

- source_plan: `_bmad-output/initiative-gameble/epic-daily-pixel/story-the-puzzle-screen-modal-on-desktop-screen-on-phone-plan.md`
  summary: The open puzzle screen refreshes only its board frame each minute, so at the UTC reset it keeps yesterday's attempts and reveal until a reload, and a game finished in another tab leaves the board playable until an answer is refused.
  evidence: `daily_pixel_controller.ts` reloads `daily-pixel-board` and `keepBoard` swallows `frame-missing`; no timer runs once the board frame is gone. Refresh the whole `daily-pixel` frame (or reload it when the puzzle token or the finished state changes).
- source_plan: `_bmad-output/initiative-gameble/epic-daily-pixel/story-the-hub-panel-in-three-states-plan.md`
  summary: The hub panel is rendered once and keeps its old state after the player answers in the modal, until the next navigation.
  evidence: `daily_pixels/_entry.html.erb` is not in a frame; reload it in a turbo-frame when the dialog closes.
- source_plan: `_bmad-output/initiative-gameble/epic-daily-pixel/story-today-s-puzzle-is-drawn-and-its-cover-served-pixelated-plan.md`
  summary: `DailyPixelJob` re-enqueues the render every 10 minutes while one is queued or running, so duplicates download and render the cover again; and every hub load, search and answer checks nine stored step files through `Catalog::PixelStepTokens`.
  evidence: no uniqueness on `DailyPixelStepsJob`; `Pending` and `Current` both call `service.exist?` nine times. Add a concurrency limit keyed on the card-season and check the files only in `Pending`.
- source_plan: `_bmad-output/initiative-gameble/epic-daily-pixel/story-the-pixel-capsule-is-a-pack-kind-plan.md`
  summary: The profile odds table shows the `pixel` row at the standard odds while the fortune credits the capsule at its own odds, so the rows no longer add up to the stored expected points.
  evidence: `LuckOdds::EXPECTATIONS["pixel"]` is `card(DrawOdds::REGULAR) * Pack::PIXEL_SIZE`; `Fortune.contribution_of` uses `LuckOdds.table(odds, 3)`. Show the row as varying or derive it from the stored totals.
