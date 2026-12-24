require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/game_packs"
require_relative "../support/game_sets"
require_relative "../support/game_trades"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/market"
require_relative "../support/market_listings"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/weekly_goals"
require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "../../app/domains/game/test/support/set_tiers"
require_relative "../../app/domains/market/test/support/market_wallets"
require_relative "../../app/domains/game/test/support/discoveries"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/game/test/support/player_states"

# The hub, "Pont de commandement", a player's page, as the server renders
# it; a visitor is sent to the landing.
class PagesControllerTest < ActionDispatch::IntegrationTest
  include Holdings
  include MarketListings
  include MarketSettings
  include CatalogSeeds
  include GamePacks
  include GameSets
  include GameTrades
  include SteamSignIn
  include CatalogSets
  include WeeklyGoals
  include AchievementRecords
  include SetTiers
  include MarketWallets
  include Discoveries
  include CardSeasons
  include PlayerStates

  COPY = {
    "fr" => {
      "terms.no_money" => "Aucun argent réel n'y circule\u202F: rien ne s'y achète avec de l'argent, et les cartes se vendent contre des PiCoins, la monnaie du jeu, jamais contre de l'argent.",
      "terms.no_property" => "Les cartes, capsules et dos de cartes sont des éléments du jeu\u202F: ils ne sont pas votre propriété et n'ont aucune valeur en argent, ni dans Gameble ni en dehors. Leur prix en PiCoins n'est qu'une règle du jeu.",
      "terms.real_money" => "Il est interdit d'échanger des cartes ou des PiCoins contre de l'argent réel, dans Gameble ou en dehors\u202F: ni vente, ni achat, ni cession, ni intermédiaire. Un compte qui le fait peut être suspendu.",
      "terms.picoins" => "Les PiCoins sont la monnaie du jeu\u202F: ils ne se gagnent qu'en confiant des cartes à la Confrérie ou en vendant aux enchères, ne s'achètent jamais et ne se retirent jamais.",
      "privacy.stored.market" => "votre activité sur le marché\u202F: votre portefeuille de PiCoins (solde disponible et solde engagé), chaque mouvement de PiCoins, vos annonces, vos enchères avec les maximums que vous avez fixés, vos ordres d'achat, vos ventes à des ordres, vos achats aux Archives, vos emplacements achetés, et vos notifications du marché\u202F;",
      "privacy.stored.signals" => "des signaux de comptes multiples, calculés chaque jour à partir de votre activité de capsules, d'échanges, de ventes et d'enchères, que seul le personnel de modération consulte, et dont aucune décision n'est tirée automatiquement\u202F; quand la modération examine une paire de comptes, sa décision, son auteur et sa date sont aussi conservés\u202F;",
      "privacy.market_visibility" => "Sur le marché, votre nom de profil figure sur vos annonces, dans l'historique des enchères où vous misez et dans les entrées du fil qui annoncent vos ventes, visibles de tous, y compris des visiteurs non connectés, quel que soit le réglage de votre profil. Vos maximums, eux, ne sont jamais montrés aux autres joueurs.",
      "privacy.retention.market" => "votre portefeuille, vos mouvements de PiCoins, vos annonces, vos enchères, vos ordres d'achat, vos ventes à des ordres, vos achats aux Archives et vos notifications du marché\u202F: tant que le compte existe\u202F; à la suppression du compte, les notifications du marché et les entrées du fil qui annoncent vos ventes sont supprimées, votre nom est effacé des historiques d'enchères et le solde est détruit, mais le registre des PiCoins reste, sans identité, tant que le jeu existe\u202F;",
      "privacy.retention.signals" => "les signaux de comptes multiples\u202F: remplacés chaque jour, ils ne gardent que les faits du dernier calcul\u202F; une décision de la modération sur une paire de comptes est gardée jusqu'à son annulation ou la suppression de l'un des deux comptes\u202F;",
      "privacy.market_deletion" => "Sur le marché, la suppression de votre compte supprime vos notifications du marché et les entrées du fil qui annoncent vos ventes, efface votre nom des historiques d'enchères, retire vos annonces et vos ordres d'achat en cours et libère vos maximums. Les ordres d'achat en cours d'un compte suspendu sont aussi retirés et leurs PiCoins rendus à son solde. Votre solde de PiCoins est détruit sans remboursement, une fois vos annonces, vos enchères en tête et vos ordres d'achat réglés. Le registre des PiCoins est conservé sans identité, pendant la durée indiquée plus haut.",
      "updated" => "Dernière mise à jour\u202F: 22 décembre 2026"
    },
    "en" => {
      "terms.no_money" => "No real money flows through it: nothing is bought with money, and cards are sold for PiCoins, the game's currency, never for money.",
      "terms.no_property" => "Cards, capsules and card backs are parts of the game: they are not your property and have no value in money, in Gameble or outside it. Their price in PiCoins is only a rule of the game.",
      "terms.real_money" => "Trading cards or PiCoins for real money is forbidden, in Gameble or outside it: no sale, no purchase, no transfer, no go-between. An account that does so may be suspended.",
      "terms.picoins" => "PiCoins are the game's currency: they are earned only by entrusting cards to the Brotherhood or by selling at auction, and they are never bought and never withdrawn.",
      "privacy.stored.market" => "your market activity: your PiCoin wallet (available and committed balance), every PiCoin entry, your listings, your bids with the maximums you set, your buy orders, your sales to orders, your Archive purchases, your bought slots, and your market notices;",
      "privacy.stored.signals" => "alt-account signals, worked out each day from your capsule, trade, sale and bid activity, which only the moderation staff read and from which no decision is taken automatically; when the staff review a pair of accounts, their decision, who took it and when are also stored;",
      "privacy.market_visibility" => "On the market, your profile name appears on your listings, in the bid histories where you bid and in the feed entries announcing your sales, visible to everyone, signed-out visitors included, whatever your profile setting. Your maximums, though, are never shown to other players.",
      "privacy.retention.market" => "your wallet, your PiCoin entries, your listings, your bids, your buy orders, your sales to orders, your Archive purchases and your market notices: as long as the account exists; when the account is deleted, the market notices and the feed entries announcing your sales are deleted, your name is erased from the bid histories and the balance is destroyed, but the PiCoin record stays, without identity, as long as the game exists;",
      "privacy.retention.signals" => "alt-account signals: replaced every day, they keep only the facts of the latest calculation; a staff decision on a pair of accounts is kept until it is undone or one of the two accounts is deleted;",
      "privacy.market_deletion" => "On the market, deleting your account deletes your market notices and the feed entries announcing your sales, erases your name from the bid histories, withdraws your open listings and your open buy orders and releases your maximums. A suspended account's open buy orders are withdrawn too and their PiCoins returned to its balance. Your PiCoin balance is destroyed without refund, once your listings, leading bids and buy orders are resolved. The PiCoin record is kept without identity, for the period stated above.",
      "updated" => "Last updated: 22 December 2026"
    }
  }.freeze

  PLAYER_HUB_QUERIES = 55

  OWNERSHIP_NOTICE = "Toutes les illustrations appartiennent aux éditeurs des jeux et à leurs artistes, que nous respectons."

  setup do
    @player = accounts_players(:player)
    @legal = Rails.configuration.x.legal
  end

  teardown do
    Rails.configuration.x.legal = @legal
  end

  def configure_legal(contact_email: "contact@example.test", host_name: "Example Hosting", host_address: "France")
    Rails.configuration.x.legal = ActiveSupport::OrderedOptions.new.update(contact_email:, host_name:, host_address:)
  end

  def epic_name(locale)
    I18n.t("catalog.rarity.#{Catalog::Rarity::TIERS.fetch(4)}", locale:)
  end

  def trade_away_only_copy(card_season_id)
    set_copies(@player, card_season_id, 0)
    received = fixture_tier_ids.first
    conclude_trade(@player, accounts_players(:moderator), offer: { card_season_id => 1 }, request: { received => 1 })
    set_last_gained_at(@player, received, 1.day.ago)
  end

  def written_statements(&request)
    statements = []
    recorder = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/\A\s*(INSERT|UPDATE|DELETE)\b/i) }
    ActiveSupport::Notifications.subscribed(recorder, "sql.active_record", &request)
    statements
  end

  def main_menu_items
    css_select(".hub-menu > ol:not([hidden]) .menu-item")
  end

  test "the showcase's line names the card's main theme as its genre" do
    hold(@player, catalog_card_seasons(:portal_one).id, gained_at: 1.hour.ago)
    set_main_theme(catalog_card_seasons(:portal_one).id, "puzzle")
    sign_in(@player)

    get home_path(locale: :fr)
    assert_select ".hub-showcase__rarity span", "#{epic_name(:fr)} · Réflexion · S1 · #4"
  end

  test "a showcased card traded away gives way to the previous one held, and the hub writes nothing" do
    hold(@player, catalog_card_seasons(:portal_one).id, gained_at: 2.hours.ago)
    legendary = catalog_card_seasons(:legendary_card_one).id
    hold(@player, legendary, gained_at: 1.hour.ago)
    sign_in(@player)

    get home_path(locale: :en)
    assert_select ".hub-showcase h2", "Golden Crown"

    trade_away_only_copy(legendary)
    assert_empty written_statements { get home_path(locale: :en) }

    assert_response :success
    assert_select ".hub-showcase h2", "Portal"
    assert_select ".hub-showcase a.hub-showcase__card[href='/en/cards/portal/seasons/1']"
  end

  test "the hub's menu is captured for the browser tests" do
    travel_to(Time.current.utc.change(hour: 9)) do
      sign_in(@player)

      get home_path(locale: :en)
      get home_path(locale: :en)

      assert_html_fixture "hub", ".hub"
    end
  end

  test "the hub's extras list, hidden behind its back button: how it works, the release notes, then support, GitHub and Discord in a new tab" do
    sign_in(@player)

    get home_path(locale: :fr)

    assert_select ".hub-menu > ol#hub-menu-extras.hub-menu__list[hidden][aria-label=Extras][data-hub-menu-target=extras]" do
      assert_select "li:first-child button.menu-item--back[type=button][aria-keyshortcuts=Escape][data-action='hub-menu#closeExtras']" do
        assert_select "svg.menu-item__back"
        assert_select ".menu-item__label", "Retour au menu"
      end
      assert_select "a.menu-item[href='/fr/how-it-works'][aria-keyshortcuts='1'][data-hub-menu-target=item][data-action='hub-menu#remember'][data-turbo-prefetch=false]" do
        assert_select ".menu-item__number", "01"
        assert_select ".menu-item__label", "Comment ça marche"
      end
      assert_select "a.menu-item[href='/fr/release-notes'][aria-keyshortcuts='2'][data-hub-menu-target=item][data-action='hub-menu#remember'][data-turbo-prefetch=false]" do
        assert_select ".menu-item__number", "02"
        assert_select ".menu-item__label", "Notes de version"
      end
      assert_select "a.menu-item[href='/fr/credits'][aria-keyshortcuts='6'][data-hub-menu-target=item][data-action='hub-menu#remember'][data-turbo-prefetch=false]" do
        assert_select ".menu-item__number", "06"
        assert_select ".menu-item__label", "Crédits"
      end
    end
    external = css_select("#hub-menu-extras a.menu-item[target=_blank]")
    assert_equal [ [ "3", "03", "Soutenir", "https://fr.tipeee.com/gameble-trading-card-game" ], [ "4", "04", "GitHub", "https://github.com/theiereman/gameble" ],
      [ "5", "05", "Discord", "https://discord.gg/B5utMfwEN" ] ],
      external.map { [ it["aria-keyshortcuts"], it.at_css(".menu-item__number").text, it.at_css(".menu-item__label").text, it["href"] ] }
    external.each do |link|
      assert_equal %w[noopener noreferrer external], link["rel"].split
      assert_equal "(nouvel onglet)", link.at_css(".visually-hidden").text.strip
      assert link.at_css("svg.menu-item__external")
      assert_equal link["href"] == "https://discord.gg/B5utMfwEN", link["data-action"].nil?
      assert_includes link["data-action"], "link-open#record" unless link["href"] == "https://discord.gg/B5utMfwEN"
    end
  end

  test "a player's hub: the menu, the latest card held and the daily panel; without a goal, no goals block at all" do
    gained = 1.hour.ago.change(usec: 0)
    hold(@player, catalog_card_seasons(:portal_one).id, 2, gained_at: gained)
    insert_reached_tiers!([ { player_id: @player.id, set_id: catalog_sets(:valve_one).id, tier: "complete", reached_by: "trade",
      reached_at: gained, created_at: gained, updated_at: gained } ])
    3.times { create_pack(@player) }
    sign_in(@player)

    get home_path(locale: :fr)

    assert_response :success
    assert_select ".hub[data-controller~=hub-menu]"
    assert_select "nav.hub-menu[aria-label=?] > ol.hub-menu__list:not([hidden]) > li", "Menu du pont", count: 9
    assert_equal %w[1 2 3 4 5 6 7 8 9], main_menu_items.map { it["aria-keyshortcuts"] }
    assert_equal %w[01 02 03 04 05 06 07 08 09], css_select(".hub-menu > ol:not([hidden]) .menu-item__number").map(&:text)

    # 01: the booster screen, its reserve in a lime badge.
    assert_select ".hub-menu a.menu-item[href='/fr/booster'][data-hub-menu-target=item][data-turbo-prefetch=false]" do
      assert_select ".menu-item__label", "Ouvrir une capsule"
      assert_select ".menu-item__badge[aria-hidden=true]", "3"
      assert_select ".visually-hidden", "3 capsules en réserve"
      assert_select "svg.menu-item__arrow"
    end
    # 02: the collection, unique cards owned out of the season's.
    assert_select ".hub-menu a.menu-item[href='/fr/library'][aria-keyshortcuts='2']" do
      assert_select ".menu-item__label", "Collection"
      assert_select ".menu-item__meta", "1/5"
      assert_select ".visually-hidden", "1 carte unique sur 5"
    end
    assert_select ".hub-menu a.menu-item[href='/fr/library/cards']", 0
    # 03: the trades between friends, their badge hidden when nothing waits.
    assert_select ".hub-menu a.menu-item[href='/fr/trades'][aria-keyshortcuts='3'][data-hub-menu-target=item][data-turbo-prefetch=false]" do
      assert_select ".menu-item__label", "Échanges"
      assert_select "#menu-trades-badge.stream-slot", 1
      assert_select ".menu-item__badge, .visually-hidden", 0
    end
    # 04: the market, its badge hidden when no auction is outbid.
    assert_select ".hub-menu a.menu-item[href='/fr/market'][aria-keyshortcuts='4'][data-hub-menu-target=item][data-turbo-prefetch=false]" do
      assert_select ".menu-item__label", "Marché"
      assert_select "#menu-market-badge.stream-slot", 1
      assert_select ".menu-item__badge, .visually-hidden", 0
    end
    assert_select ".hub-menu a.menu-item[href='/fr/exchanges']", 0
    # 05: the duels, tagged beta, with no badge.
    assert_select ".hub-menu a.menu-item[href='/fr/duels'][aria-keyshortcuts='5'][data-hub-menu-target=item][data-turbo-prefetch=false]" do
      assert_select ".menu-item__label", "Duels"
      assert_select ".beta-tag", "BÊTA"
      assert_select ".menu-item__badge, .visually-hidden", 0
    end
    # 06: the squad, the directory for a player in none, with no badge.
    assert_select ".hub-menu a.menu-item[href='/fr/squads'][aria-keyshortcuts='6'][data-hub-menu-target=item][data-turbo-prefetch=false]" do
      assert_select ".menu-item__label", "Escouade"
      assert_select ".menu-item__badge, .visually-hidden", 0
    end
    # 07: the activity feed.
    assert_select ".hub-menu a.menu-item[href='/fr/feed'][aria-keyshortcuts='7'][data-hub-menu-target=item][data-turbo-prefetch=false]" do
      assert_select ".menu-item__label", "Fil d'activité"
    end
    assert_select ".hub-menu a.menu-item[href='/fr/register']", 0
    # 08: the achievements screen, none earned yet.
    assert_select ".hub-menu a.menu-item[href='/fr/achievements'][aria-keyshortcuts='8'][data-hub-menu-target=item][data-turbo-prefetch=false]" do
      assert_select ".menu-item__label", "Succès"
      assert_select ".menu-item__meta[aria-hidden=true]", "0/#{offered_achievement_count}"
      assert_select ".visually-hidden", "0 succès obtenu sur #{offered_achievement_count}"
    end
    # 09: the extras, a button that swaps the list in place for the hidden one.
    assert_select ".hub-menu button.menu-item[type=button][aria-keyshortcuts='9'][aria-expanded=false][aria-controls=hub-menu-extras][data-hub-menu-target~=extrasEntry][data-action='hub-menu#openExtras']" do
      assert_select ".menu-item__label", "Extras"
    end
    assert_select ".hub-menu [aria-disabled]", false

    # The showcase: the tier 4 card held, its line (rarity and
    # number; no main theme, so no genre) and its page.
    assert_select ".hub-showcase:not(.hub-showcase--empty)" do
      assert_select ".hub-showcase__kicker", "Dernière obtention"
      assert_select ".card.card--xl", 1
      assert_select "h2.hub-showcase__name", "Portal"
      assert_select ".hub-showcase__rarity.hub-showcase__rarity--4 svg.pixel-icon"
      assert_select ".hub-showcase__rarity span", "#{epic_name(:fr)} · S1 · #4"
      assert_select "a.hub-showcase__card[href='/fr/cards/portal/seasons/1'][aria-haspopup=dialog][data-dialog-opener-dialog-value=hub-card-window-portal-1] .card"
      assert_select ".button", false
    end
    assert_select "dialog#hub-card-window-portal-1.card-window-dialog .card-window" do
      assert_select ".card-detail__number", "S1 · #4"
      assert_select "h2", "Portal"
      assert_select ".card-window__close", 1
      assert_select "turbo-frame#card-facts[loading=lazy][src='/fr/cards/portal/seasons/1']", ""
    end

    # The daily panel, its button the view's one primary.
    assert_select "section.daily-booster.panel--quiet[aria-labelledby=daily-booster-title]" do
      assert_select "h2#daily-booster-title", "Capsule quotidienne"
      assert_select ".daily-booster__state--ready", "Prête"
      assert_select ".daily-booster__text", "Une capsule offerte chaque jour. Elle rejoint votre réserve."
      assert_select "form[action='/fr/daily-bonus'][method=post] button.button--primary.button--small", "Récupérer"
    end
    assert_select "main .button--primary", 1

    # No goal: neither the goals block nor its title.
    assert_select ".hub-goals", false

    # A player has no sign-in panel; the page carries no inline style.
    assert_select "#sign-in-panel", false
    assert_select "[style]", false
  end

  test "the hub's showcase shows the latest find under DERNIÈRE OBTENTION, whatever cards the player chose for the profile" do
    common, rare, portal = catalog_card_seasons(:common_card_one, :rare_card_one, :portal_one).map(&:id)
    hold(@player, common, gained_at: 3.hours.ago)
    hold(@player, rare, gained_at: 2.hours.ago)
    hold(@player, portal, gained_at: 1.hour.ago)
    [ rare, common ].each { Game::AddToShowcase.new.call(player: @player, card_season_id: it).value! }
    sign_in(@player, origin: "/fr")

    get home_path(locale: :fr)
    assert_select ".hub-showcase:not(.hub-showcase--empty)" do
      assert_select ".hub-showcase__kicker", "Dernière obtention"
      assert_select "h2.hub-showcase__name", "Portal"
      assert_select "a.hub-showcase__card[href='/fr/cards/portal/seasons/1']"
    end
  end

  test "a player holding no card sees the empty showcase, its primary opening a booster" do
    create_pack(@player)
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".hub-showcase.hub-showcase--empty" do
      assert_select ".hub-showcase__kicker", false
      assert_select ".hub-showcase__frame[aria-hidden=true] .hub-showcase__outline svg.hub-showcase__wordmark"
      assert_select ".hub-showcase__outline [data-controller~=wordmark-shine], .hub-showcase__outline .wordmark-sweep__frames", false
      assert_select "h2.hub-showcase__name", "Open your first capsule"
      assert_select ".hub-showcase__line", "Your finest card will show here."
      assert_select "a.button.button--primary[href='/en/booster']", "Open a capsule"
    end
    # One lime action: the daily panel's button turns secondary.
    assert_select ".daily-booster form button.button--secondary.button--small", "Collect"
    assert_select "main .button--primary", 1
  end

  test "a player holding only commons sees the best of the latest in the showcase" do
    hold(@player, fixture_tier_ids.first, gained_at: 1.hour.ago)
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".hub-showcase:not(.hub-showcase--empty)"
  end

  test "an empty reserve shows no badge on menu 01 and disables the empty showcase's button, saying why" do
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".hub-menu a.menu-item[href='/en/booster'][aria-keyshortcuts='1']:not([aria-disabled])" do
      assert_select ".menu-item__badge", false
      assert_select ".visually-hidden", "Reserve empty"
    end
    assert_select ".hub-menu form[action='/en/packs']", false
    assert_select ".hub-showcase--empty button.button[type=button][disabled]", "Open a capsule"
    assert_select ".hub-showcase--empty .hub-showcase__reason", "Reserve empty"
    assert_select "main form[action='/en/packs']", false
  end

  test "special capsules get their own badge beside the standard one on menu 01 and their own count in the packs chip" do
    2.times { create_pack(@player) }
    create_pack(@player, kind: :bonus)
    create_pack(@player, kind: :reward)
    sign_in(@player)

    get home_path(locale: :en)

    assert_select "#hub-menu-booster .menu-item" do
      assert_select ".menu-item__badge--standard", "2"
      assert_select ".menu-item__badge--special", "2"
      assert_select ".visually-hidden", text: "2 special capsules"
    end
    assert_select "div#packs-chip .packs-chip__count", "2"
    assert_select "div#packs-chip .packs-chip__special-count", "2"
    assert_select "div#packs-chip a#special-chip[href='/en/booster?reserve=special']:not([aria-disabled])"
  end

  test "with no special capsule the special chip stays shown, greyed, left out of the tab order and named by its reason" do
    create_pack(@player)
    sign_in(@player)

    get home_path(locale: :en)

    assert_select "div#packs-chip a#special-chip[aria-disabled=true][tabindex='-1'][data-empty]" do
      assert_select ".packs-chip__special-count", "0"
      assert_select ".visually-hidden:not([hidden])", "No special capsule"
    end
  end

  test "only special capsules show no standard badge on menu 01 and a standard count of zero in the packs chip" do
    create_pack(@player, kind: :bonus)
    sign_in(@player)

    get home_path(locale: :en)

    assert_select "#hub-menu-booster .menu-item .menu-item__badge--standard", false
    assert_select "#hub-menu-booster .menu-item .menu-item__badge--special", "1"
    assert_select "div#packs-chip .packs-chip__special-count", "1"
    assert_select "div#packs-chip .packs-chip__count", "0"
  end

  test "on the hub the packs chip's countdown refreshes the page; elsewhere it refreshes the chip alone" do
    create_pack(@player, available_at: 5.minutes.from_now)
    sign_in(@player)

    get home_path(locale: :en)
    assert_select ".top-bar .packs-chip__next[data-controller=countdown][data-countdown-refresh-value=true]"
    assert_select ".top-bar .packs-chip__next[data-countdown-refresh-url-value='/en/packs-chip']"

    get card_path(locale: :en, slug: "portal")
    assert_select ".top-bar .packs-chip__next[data-controller=countdown][data-countdown-refresh-value=false][data-countdown-refresh-url-value='/en/packs-chip']"
  end

  test "once the day's booster is collected, the daily panel folds behind a toggle: a check, collected, the countdown to 00:00 UTC and its bar" do
    travel_to(Time.current.utc.change(hour: 22, min: 30, sec: 15)) do
      Game::CollectDailyBonus.new.call(player: @player).value!
      sign_in(@player)
      get home_path(locale: :en)
      next_day = Time.current.utc.tomorrow.beginning_of_day

      assert_select ".daily-booster.daily-booster--collected" do
        assert_select ".daily-booster__state", "Collected"
        assert_select ".daily-booster__state.visually-hidden", "Collected"
        assert_select ".daily-booster__head > button.hub-fold[type=button][aria-expanded=false][data-controller=hub-fold][data-action='hub-fold#toggle']" do
          assert_select ".visually-hidden", "Daily capsule: details"
          assert_select "svg.pixel-icon.hub-done-icon[aria-hidden=true] + svg.pixel-icon.hub-fold__chevron[aria-hidden=true]"
        end
        assert_select ".daily-booster__text", "A capsule joins your reserve. The next one will be ready on #{next_day.strftime("%Y-%m-%d")} 00:00 UTC."
        assert_select ".daily-booster__text time[datetime='#{next_day.iso8601}'][data-controller=local-time]"
        assert_select ".daily-booster__next[data-controller=countdown][data-countdown-seconds-value='5385'][data-countdown-hours-value=true]" do
          assert_select ".daily-booster__next-label", "Next in"
          assert_select ".daily-booster__clock[data-countdown-target=clock]", "01:29:45"
          assert_select ".daily-booster__bar-clock[aria-hidden=true][data-countdown-target=clock]", "01:29:45"
          assert_select ".gauge[aria-hidden=true] .gauge__segment[data-countdown-target=segment]", count: 24
          assert_select ".gauge__segment--lit", count: 22
          assert_select ".visually-hidden", "Next capsule: #{next_day.strftime("%Y-%m-%d")} 00:00 UTC"
          assert_select ".visually-hidden time[datetime='#{next_day.iso8601}']"
        end
        assert_select "button:not(.hub-fold), a.button, form", false
      end
    end
    assert_select ".hub-menu a.menu-item[href='/en/booster'] .menu-item__badge"
  end

  test "the collection's meta counts the games held in any edition, out of the published season's cards" do
    player = accounts_players(:player)
    hold(player, catalog_card_seasons(:portal_one).id, 1)
    published = publish_sets_draft
    mark_allocation_seen!(player, published.number)
    sign_in(player)

    get home_path(locale: :en)

    assert_select ".hub-menu a.menu-item[href='/en/library'] .menu-item__meta", "1/150"
  end

  test "a visitor is sent from the Me screen to the landing, in its locale, without an alert" do
    get me_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
    assert_response :see_other
    assert_nil flash[:alert]
  end

  test "a player's goals in progress, in number order, each row one link to its album, and See all leads to the collection's goals" do
    season, cards = published_cards(24)
    roguelike, horror = cards.each_slice(12).to_a
    insert_theme(roguelike, key: "roguelike", season:)
    insert_theme(horror, key: "horror", season:)
    hold_all(@player, roguelike.first(3) + horror.first(1))
    [ "horror", "roguelike" ].each { Game::AddGoal.new.call(player: @player, kind: "theme", key: it).value! }
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".hub-goals[aria-labelledby=hub-goals-title][data-controller=last-album] h2#hub-goals-title", "Goals in progress"
    rows = css_select(".hub-goals .goal-row")
    assert_equal [ "/en/library/theme/horror", "/en/library/theme/roguelike" ], rows.map { it["href"] }
    assert_equal [ "1", "2" ], rows.map { it.at_css(".goal-bookmark").text.squish }
    assert_equal [ "1/12", "3/12" ], rows.map { it.at_css(".goal-row__count").text.squish }
    assert_select ".hub-goals a.button--link[href=?]", "/en/library?goals=all#goals", text: "See all"
  end

  test "the hub lists three goals at most, just under the Daily Pixel panel" do
    season, cards = published_cards(60)
    cards.each_slice(12).to_a.each_with_index do |slice, index|
      insert_theme(slice, key: "theme-#{index}", season:)
      hold_all(@player, slice.first(2))
      Game::AddGoal.new.call(player: @player, kind: "theme", key: "theme-#{index}").value!
    end
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".hub-goals .goal-row", 3
    assert_select ".hub__pixel + .hub-goals"
    assert_select ".hub__pixel #daily-pixel-panel"
  end

  test "no published season: no goals block and no collection meta" do
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    sign_in(@player)
    get home_path(locale: :en)
    assert_select ".hub-goals", false
    assert_select "#player-menu .player-menu__meta", "0 online"
    assert_select ".daily-booster", false
    assert_select ".hub-showcase--empty"
  end

  test "the hub shows the goal panel with the Brotherhood line and the real target, in both languages" do
    weekly_contribution!(@player, week_start: week_of(Time.current) - 7, openings: 1)
    sum_weekly_goal!
    change_weekly_goal!(week_of(Time.current), total: 100, target: 50_000)
    sign_in(accounts_players(:moderator))

    get home_path(locale: :en)
    assert_select "#community-goal .hub-goal__title + .hub-goal__figures", text: "100 / 50,000"
    assert_select "#community-goal .hub-goal__line", text: "Open 50,000 capsules this week."
    assert_select "#community-goal .hub-goal__reward", text: "Reward: rare capsule i"
    assert_select "#community-goal .hub-goal__status", false
    assert_select "#community-goal button.help-button[popovertarget=goal-odds]"
    assert_select "#goal-odds[popover] .goal-odds__row", count: 4
    assert_select "#goal-odds .goal-odds__row--5 .goal-odds__name", text: "Legendary"
    assert_select "#community-goal .gauge__segment", count: 24
    assert_select "#community-goal .gauge__segment--lit", count: 0
    assert_select "#community-goal .hub-fold", false

    get home_path(locale: :fr)
    assert_select "#community-goal .hub-goal__line", text: /\AOuvrez 50[\s\u00a0\u202f]000 capsules cette semaine\.\z/
    assert_select "#community-goal .hub-goal__reward", text: "Récompense\u202F: capsule rare i"
  end

  test "a reached goal folds behind its title bar and reads Accomplie on its reward line with a full lime gauge, in both languages" do
    week = week_of(Time.current)
    weekly_goal!(week_start: week, total: 210, target: 200)
    sign_in(accounts_players(:moderator))

    get home_path(locale: :en)
    assert_select "#community-goal .hub-goal__progress--reached .hub-goal__reward", text: "Accomplished · rare capsule i" do
      assert_select ".hub-goal__status", text: "Accomplished"
    end
    assert_select "#community-goal .hub-goal__figures", text: "210 / 200"
    assert_select "#community-goal .gauge__segment--lit", count: 24
    assert_select "#community-goal .hub-goal__previous", false
    assert_select "#community-goal > button.hub-fold[type=button][aria-expanded=false][data-controller=hub-fold] .visually-hidden",
      "#{I18n.t("pages.home.goal.title", locale: :en)}: details"

    sign_in(@player, origin: "/fr")
    get home_path(locale: :fr)
    assert_select "#community-goal .hub-goal__reward", text: "Accomplie · capsule rare i"
    assert_select "#community-goal .gauge__segment--lit", count: 24
  end

  test "after the rollover the panel shows the new week's empty gauge and target, and last week's final count" do
    week = week_of(Time.current)
    weekly_goal!(week_start: week - 7, total: 180, target: 200)
    weekly_goal!(week_start: week, total: 0, target: 250)
    sign_in(accounts_players(:moderator))

    get home_path(locale: :fr)
    assert_select "#community-goal .hub-goal__status", false
    assert_select "#community-goal .hub-goal__figures", text: "0 / 250"
    assert_select "#community-goal .gauge__segment--lit", count: 0
    assert_select "#community-goal .hub-goal__previous", text: "Semaine dernière\u202F: 180\u00A0/\u00A0200, manquée"

    change_weekly_goal!(week - 7, total: 260)
    get home_path(locale: :en)
    assert_select "#community-goal .hub-goal__previous", text: "Last week: 260\u00A0/\u00A0200"
  end

  def earn_goal_reward(player = @player)
    week = week_of(Time.current) - 7
    ensure_weekly_goal!(week_start: week, total: 200, target: 200)
    weekly_contribution!(player, week_start: week, openings: 1)
    Game::GrantGoalReward.new.call(player:, week_start: week).value!
    week
  end

  test "a contributor's waiting goal reward shows its claim slot in the goal panel, outside the broadcast part" do
    week = earn_goal_reward
    weekly_goal!(week_start: week + 7, total: 0, target: 250)

    get home_path(locale: :en)
    assert_select "#goal-reward", false

    sign_in(@player, origin: "/fr")
    get home_path(locale: :fr)

    assert_select "#community-goal > #community-goal-progress + #goal-reward.hub-goal__claim--ready" do
      assert_select "form[action='/fr/goal-rewards/#{week.iso8601}'][method=post] button.button--secondary.button--small" \
                    "[aria-label=?]", "Récupérer la capsule de récompense", text: "Récupérer"
    end
    assert_select "#community-goal-progress #goal-reward", false
    assert_select "#community-goal-progress .hub-goal__previous", text: "Semaine dernière\u202F: 200\u00A0/\u00A0200"
    assert_select "#toasts .toast[data-toast-once]", false
    assert_select "[style]", 0

    sign_in(accounts_players(:moderator))
    get home_path(locale: :en)
    assert_select "#goal-reward", false
  end

  # The page's public streams, without the signed-in player's own.
  def stream_names
    css_select("turbo-cable-stream-source:not([channel=PlayerStreamChannel])").map { Turbo::StreamsChannel.verified_stream_name(it["signed-stream-name"]) }
  end

  def open_pack_of(player, card_season_id)
    create_pack(player, cards: [ card_season_id ] * 5)
    Game::OpenPack.new.call(player:).value!
  end

  test "the hub's LIVE ticker shows pulls of Epic or better, first discoveries, trades and sets, never a repost nor a filler" do
    @player.update!(persona_name: "Hugo")
    quiet = accounts_players(:moderator).tap { it.update!(persona_name: "Quiet") }
    open_pack_of(quiet, catalog_card_seasons(:rare_card_one).id)
    open_pack_of(@player, fixture_tier_ids[3])
    forget_discoveries!(fixture_tier_ids[2])
    open_pack_of(@player, fixture_tier_ids[2])
    partner = accounts_players(:administrator).tap { it.update!(persona_name: "Léa") }
    conclude_trade(@player, partner, offer: { fixture_tier_ids[2] => 1 }, request: { fixture_tier_ids[1] => 1 })
    hold(@player, fixture_tier_ids[4], 1)
    Game::RepostCard.new.call(player: @player, card_season_id: fixture_tier_ids[4]).value!
    sign_in(@player)

    get home_path(locale: :en)

    assert_select "body > main#main + #live-ticker.ticker[data-turbo-permanent][data-controller=ticker]:has(> .ticker__inner[aria-hidden=true])" do
      assert_select ".live-marker .live-marker__text", "Live"
      assert_select ".ticker__run .ticker__item", 8
      assert_select ".ticker__item .ticker__separator"
      assert_select ".ticker__item .ticker__first", count: 1, text: "First discovery"
      assert_select ".ticker__rarity--epic", count: 5, text: "Epic"
      assert_select ".ticker__item", count: 1, text: /Hugo and Léa traded Blue Depths for Green Hills/
      assert_select ".ticker__trade", count: 1, text: "Trade"
      assert_select ".ticker__item", count: 1, text: /Hugo completes the Valve set\./ do
        assert_select ".ticker__tier.feed__tier--complete .feed__tier-stamp"
        assert_select ".ticker__tier", "Complete"
        assert_select ".ticker__rarity, .card", 0
      end
      assert_select ".ticker__item", text: /reposted/, count: 0
      assert_select ".ticker__item", text: /Quiet/, count: 0
      assert_select "#live-ticker-queue[hidden]"
      assert_select "a.ticker__open[href=?]", feed_path(locale: :en)
      assert_select ".ticker__inner a, .ticker__inner button, .ticker__inner [tabindex]", 0
    end
    assert_select "[style]", 0
    assert_equal %w[goal:en live:en], stream_names
  end

  test "the hub listens to the French streams in French" do
    sign_in(@player, origin: "/fr")
    get home_path(locale: :fr)
    assert_equal %w[goal:fr live:fr], stream_names
    assert_select "#live-ticker .live-marker__text", "Live"
    assert_select "#community-goal"
  end

  def assert_hub_queries(count)
    ActiveRecord::Base.connection.clear_query_cache
    assert_queries_count(count) { get home_path(locale: :en) }
    assert_response :success
  end

  test "a hub load costs a fixed number of queries, however long the player's history" do
    travel_to Time.current.utc.next_occurring(:thursday).change(hour: 1)
    hold(@player, catalog_card_seasons(:portal_one).id, 2)
    sign_in(@player)
    earn_goal_reward
    sum_weekly_goal!

    # Player lookup, published season, the allocation check (the seen
    # marker), the weekly goal (one read once the job
    # has created the week's row), bank (count, next pack, daily claim), the
    # goal reward's claim slot,
    # showcase (card held, card view), collection (owned, total), the
    # player's goals (none here, so nothing to measure),
    # the top bar's copies per tier and rarity legend, the player menu's friends online, menu 08's
    # achievements earned and the rewards waiting to be claimed, the trades
    # waiting (menu 03 and the Trades tab share one count), the invitations waiting
    # (the player menu's), the LIVE ticker's entries and the feed strip's
    # (none here, so no players or cards), the Flukeometer panel's standing and
    # neighbours, the market settings in force, the Daily Pixel panel's capsule left from an earlier day,
    # the Pont's war panel (the squad lookup, then the open squads, none here), and La Confrérie panel (two counts, the latest discovery, its card, its pioneer and whether they are a supporter,
    # and the week's figures, uncached in tests).
    assert_hub_queries(PLAYER_HUB_QUERIES)
    assert_select ".hub-showcase .card"

    # Many more opened packs add no query.
    common = Array.new(Game::PackRules.call.size, catalog_card_seasons(:common_card_one).id)
    60.times { |index| create_pack(@player, cards: common, opened_at: (index + 1).minutes.ago) }
    assert_hub_queries(PLAYER_HUB_QUERIES)
    assert_select ".hub-showcase .card"
  end

  test "in the personal window a hub load adds a fixed number of queries, however long the history and the language, and none for the other hours" do
    travel_to Time.current.utc.next_occurring(:thursday).change(hour: 1)
    sign_in(@player)
    base = hub_query_count(:en)

    travel_to Time.current.utc.change(hour: 12, min: 30)
    personal = hub_query_count(:fr)
    assert_operator personal, :>, base
    assert_equal personal, hub_query_count(:en)

    Game::PersonalTemplates.library(:new_player, :direction, locale: :fr).each_key.with_index do |mechanism, index|
      Game::RecordPersonalMessageSeen.new.call(player: @player, situation: :new_player, register: :direction, mechanism:, now: Time.current.beginning_of_day - (index % 6 + 1).days).value!
    end
    assert_equal personal, hub_query_count(:fr)
  end

  def hub_query_count(locale)
    ActiveRecord::Base.connection.clear_query_cache
    count = 0
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, payload| count += 1 unless %w[SCHEMA TRANSACTION].include?(payload[:name]) || payload[:cached] }
    get home_path(locale:)
    ActiveSupport::Notifications.unsubscribe(subscriber)
    assert_response :success
    count
  end

  test "sets and cards are addressed by kind, key and slug, never by database id" do
    create_pack(@player, opened_at: 1.hour.ago)
    sign_in(@player)

    get home_path(locale: :en)

    body = css_select("main").sole.to_html
    ids = [ catalog_card_seasons(:portal_one).id, catalog_sets(:valve_one).id, catalog_seasons(:one).id ].map(&:to_s)
    assert ids.none? { |id| body.match?(/["\/=]#{id}["\/&]/) }, "no database id in the hub"
  end

  test "a sign-in awaiting the welcome lands on the hub, asking it to focus the first menu item" do
    @player.update!(welcome_pending: true)
    sign_in(@player, origin: "/fr/library")

    assert_redirected_to "/fr"
    follow_redirect!
    assert_equal "/fr", path
    assert_select ".hub[data-hub-menu-focus-first-value=true]"

    get home_path(locale: :fr)
    assert_select ".hub[data-hub-menu-focus-first-value=false]"
  end

  test "a pending welcome sits above the menu at no query's cost, and the sign-in still focuses the first menu item" do
    sign_in(@player, origin: "/fr")
    get home_path(locale: :en)
    queries_without_welcome = count_hub_queries
    assert_operator queries_without_welcome, :>, 0

    @player.update_columns(welcome_pending: true)
    sign_in(@player, origin: "/fr")
    follow_redirect!

    assert_select ".hub[data-hub-menu-focus-first-value=true] > header + #welcome-panel + .hub-menu"
    assert_equal queries_without_welcome, count_hub_queries
  end

  def count_hub_queries
    ActiveRecord::Base.connection.clear_query_cache
    queries = 0
    counter = ->(*, payload) { queries += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get home_path(locale: :en) }
    queries
  end

  test "an unknown locale segment answers not found" do
    get "/de"

    assert_response :not_found
  end

  test "a visitor reads the French legal page: six sections, the exact ownership notice, the donation link in a new tab" do
    configure_legal

    get legal_path(locale: :fr)

    assert_response :success
    assert_select "html[lang=fr]"
    assert_select "title", "Mentions légales et confidentialité"
    assert_select "main h1#legal-heading", "Mentions légales et confidentialité"
    assert_equal [ "Éditeur et hébergeur", "Steam, Valve et les jeux", "Conditions d'utilisation", "Confidentialité", "Code source", "Soutenir Gameble" ],
      css_select("main section.legal__section h2").map(&:text)
    assert_select ".legal__ownership", OWNERSHIP_NOTICE
    assert_select ".legal__affiliation", /n'est affilié ni à Valve ni à Steam/
    assert_select ".legal__section", text: /CNIL/
    donation = css_select("main a.legal__donation").sole
    assert_equal [ "https://fr.tipeee.com/gameble-trading-card-game", "_blank", "Soutenir (nouvel onglet)" ],
      [ donation["href"], donation["target"], donation.text.squish ]
    assert_includes donation["rel"].split, "noopener"
    assert_select "section[aria-labelledby=legal-support]", text: /Ils passent par Buy Me a Coffee/
    source = css_select("main a.legal__source").sole
    assert_equal [ "https://github.com/theiereman/gameble", "_blank", "Code source (nouvel onglet)" ],
      [ source["href"], source["target"], source.text.squish ]
    assert_includes source["rel"].split, "noopener"
    assert_select "section[aria-labelledby=legal-source]", text: /sous licence GNU AGPL v3\.0/
    assert_select "[style]", 0
  end

  test "the legal page names the reactions among the data kept and in the retention periods, in both languages" do
    configure_legal

    get legal_path(locale: :fr)
    assert_select ".legal__retention-reactions", /vos réactions aux entrées du fil/
    assert_select ".legal__stored-activity", /réactions/
    assert_select "p", text: /vos réactions sont effacés/

    get legal_path(locale: :en)
    assert_select ".legal__retention-reactions", /your reactions to feed entries/
    assert_select ".legal__stored-activity", /your reactions/
    assert_select "p", text: /your reactions are erased/
  end

  test "a visitor reads the French credits page: the four inspirations, the no-affiliation line, linked from the legal page" do
    configure_legal

    get credits_path(locale: :fr)

    assert_response :success
    assert_select "html[lang=fr]"
    assert_select "main h1#credits-heading", "Crédits"
    assert_select ".credits__intro", /jamais des affiliations/
    assert_equal [ "WikiMasters", "Helldivers 2", "Balatro et Dead Cells", "Hearthstone" ], css_select(".credits__name").map(&:text)
    assert_select "[style]", 0

    get legal_path(locale: :fr)

    assert_select "a.legal__link[href=?]", "/fr/credits", "Crédits"
  end

  test "the credits send their first page of donors and a link to the next, whose last page answers as a Turbo Stream, even past the end; the markdown keeps every donor" do
    35.times { Accounts::AddCreditDonor.new.call(staff: accounts_players(:administrator), name: format("Donor %02d", it)).value! }
    donors = ->(selector) { css_select("#{selector} .credits__donor").map(&:text) }

    get credits_path(locale: :en, page: "x")

    assert_equal (0...30).map { format("Donor %02d", it) }, donors.("#credits-donors")
    assert_select "section[data-controller=next-page] #credits-donor-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]",
      credits_path(locale: :en, page: 2), "Load more"

    get credits_path(locale: :en, page: 99), headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_equal Mime[:turbo_stream], response.media_type
    assert_equal (30...35).map { format("Donor %02d", it) }, donors.("turbo-stream[action=append][target=credits-donors] template")
    assert_select "turbo-stream[action=replace][target=credits-donor-pages] template nav#credits-donor-pages[hidden]"

    get credits_path(locale: :en), headers: { "Accept" => "text/markdown" }

    assert_equal "text/markdown; charset=utf-8", response.headers["Content-Type"]
    (0...35).each { assert_includes response.body, format("Donor %02d", it) }
    assert_not_includes response.body, "Load more"
  end

  test "the configured contact is a mailto link, and the host's name and address are shown" do
    configure_legal(contact_email: "contact@example.test", host_name: "Example Hosting", host_address: "1 rue de l'Exemple, 75000 Paris")

    get legal_path(locale: :en)

    assert_response :success
    assert_select ".legal__contact a[href=?]", "mailto:contact@example.test", "contact@example.test"
    assert_select ".legal__host-name", "Example Hosting"
    assert_select ".legal__host-address", "1 rue de l'Exemple, 75000 Paris"
    assert_select ".legal__access", 'access: from the settings, with "Export" under "My data", which downloads a copy of your data in a reusable file, your sign-in methods and your Steam library list, and your market data: your wallet, your PiCoin entries, your listings, your bids with your own maximums, your buy orders, your sales to orders, your Archive purchases and your bought slots, your finished Daily Pixel games and your service records (grades, standings, seats and promotions), included;'
    assert_select ".legal__access a", false
  end

  test "the processors list names the host in both languages" do
    configure_legal(host_name: "Example Hosting", host_address: "France")

    get legal_path(locale: :en)
    assert_select ".legal__processor-host", "The site runs on servers operated by Example Hosting, in France;"

    get legal_path(locale: :fr)
    assert_select ".legal__processor-host", "Le site tourne sur des serveurs exploités par Example Hosting, en France\u202F;"
  end

  test "with a contact configured, every line that sends the reader to the publisher carries the mailto link" do
    configure_legal(contact_email: "contact@example.test")

    get legal_path(locale: :fr)

    assert_response :success
    assert_select ".legal__updated", "Dernière mise à jour\u202F: 22 décembre 2026"
    %w[.legal__moderation .legal__notice .legal__rectification .legal__objection .legal__death .legal__banned].each do |line|
      assert_select "#{line} a.legal__link[href=?]", "mailto:contact@example.test", "contact@example.test"
    end
    assert_select ".legal__moderation", /La décision est toujours prise par une personne/
    assert_select ".legal__visibility", /public par défaut/
    assert_select ".legal__section li", /\ASentry .* Données hébergées dans l'Union européenne\u202F;\z/
  end

  test "the privacy section says how long each kind of data is kept, before the deletion paragraph that refers to it" do
    configure_legal

    get legal_path(locale: :fr)

    assert_response :success
    assert_select ".legal__retention li", 14
    assert_select ".legal__retention li", /\Ale nom d'escouade envoyé à Anthropic/
    assert_select ".legal__list li", /\AAnthropic, PBC vérifie, en tant que sous-traitant, chaque nom d'escouade/
    retention = css_select(".legal__retention").text
    [ "trois ans", "un an", "30 jours", "tant que la suspension dure" ].each { assert_includes retention, it }
    assert_select ".legal__retention li", "les erreurs techniques reçues par Sentry\u202F: 30 jours\u202F;"
    assert_select ".legal__retention li", "les sauvegardes de la base de données, chiffrées et conservées en France\u202F: les 7 dernières sauvegardes quotidiennes, soit 7 jours en temps normal\u202F; un compte supprimé en disparaît au bout de 7 jours, un peu plus si une sauvegarde a échoué\u202F;"
    assert_select ".legal__retention + p", /pendant les durées indiquées plus haut\.\z/

    get legal_path(locale: :en)

    assert_select ".legal__retention li", 14
    assert_select ".legal__retention li", /\Aa squad name sent to Anthropic/
    assert_select ".legal__list li", /\AAnthropic, PBC checks, as our processor, each squad name/
    retention = css_select(".legal__retention").text
    [ "three years", "one year", "30 days", "as long as the suspension lasts" ].each { assert_includes retention, it }
    assert_select ".legal__retention li", "technical errors received by Sentry: 30 days;"
    assert_select ".legal__retention li", "the database backups, encrypted and kept in France: the last 7 daily backups, that is 7 days in normal times; a deleted account is gone from them after 7 days, a little longer if a backup failed;"
    assert_select ".legal__retention + p", /for the periods given above\.\z/
  end

  test "the terms forbid trading cards or PiCoins for real money and call PiCoins the game's currency, with the market never opened, in both languages" do
    configure_legal
    delete_market_settings!

    { fr: "fr", en: "en" }.each do |locale, loc|
      get legal_path(locale:)

      assert_response :success
      assert_select ".legal__real-money", COPY[loc]["terms.real_money"]
      assert_select ".legal__picoins", COPY[loc]["terms.picoins"]
      assert_select ".legal__list li", COPY[loc]["terms.no_money"]
      assert_select ".legal__list li", COPY[loc]["terms.no_property"]
      assert_select ".legal__list li", text: /#{I18n.t("pages.legal.terms.free", locale:)}/
      assert_select ".legal__updated", COPY[loc]["updated"]
    end
  end

  test "the privacy section names the market data, the alt-account signals and what deletion does, in both languages" do
    configure_legal

    { fr: "fr", en: "en" }.each do |locale, loc|
      get legal_path(locale:)

      assert_select ".legal__stored-market", COPY[loc]["privacy.stored.market"]
      assert_select ".legal__stored-signals", COPY[loc]["privacy.stored.signals"]
      assert_select ".legal__market-visibility", COPY[loc]["privacy.market_visibility"]
      assert_select ".legal__retention-market", COPY[loc]["privacy.retention.market"]
      assert_select ".legal__retention-signals", COPY[loc]["privacy.retention.signals"]
      assert_select ".legal__retention + p + .legal__market-deletion", COPY[loc]["privacy.market_deletion"]
    end
  end

  test "the market deletion wording deletes notices and sale feed entries, erases names from bid histories and destroys the balance without refund" do
    configure_legal
    wording = {
      en: { paragraph: [ "market notices and the feed entries announcing your sales", "erases your name from the bid histories", "balance is destroyed without refund",
                         "once your listings, leading bids and buy orders are resolved", "withdraws your open listings and your open buy orders", "without identity" ],
            retention: [ "market notices and the feed entries announcing your sales are deleted", "your name is erased from the bid histories", "the balance is destroyed" ],
            signals: "replaced every day", not_erased: /erases your name from (your )?(market )?notices/ },
      fr: { paragraph: [ "notifications du marché et les entrées du fil qui annoncent vos ventes", "efface votre nom des historiques d'enchères", "détruit sans remboursement",
                         "une fois vos annonces, vos enchères en tête et vos ordres d'achat réglés", "retire vos annonces et vos ordres d'achat en cours", "sans identité" ],
            retention: [ "les notifications du marché et les entrées du fil qui annoncent vos ventes sont supprimées", "votre nom est effacé des historiques d'enchères", "le solde est détruit" ],
            signals: "remplacés chaque jour", not_erased: /efface votre nom des notifications/ }
    }

    wording.each do |locale, copy|
      get legal_path(locale:)

      paragraph = css_select(".legal__market-deletion").sole.text
      copy[:paragraph].each { assert_includes paragraph, it }
      assert_no_match copy[:not_erased], paragraph
      retention = css_select(".legal__retention-market").sole.text
      copy[:retention].each { assert_includes retention, it }
      assert_includes css_select(".legal__retention-signals").sole.text, copy[:signals]
    end
  end

  test "the access right names the Steam library and the market data the export covers, in both languages" do
    configure_legal
    words = {
      fr: [ "la liste de votre bibliothèque Steam", "votre portefeuille", "vos mouvements de PiCoins", "vos annonces", "vos enchères avec vos propres maximums", "vos ordres d'achat", "vos ventes à des ordres", "vos achats aux Archives", "vos emplacements achetés" ],
      en: [ "your Steam library list", "your wallet", "your PiCoin entries", "your listings", "your bids with your own maximums", "your buy orders", "your sales to orders", "your Archive purchases", "your bought slots" ]
    }

    words.each do |locale, terms|
      get legal_path(locale:)

      access = css_select(".legal__access").sole.text
      terms.each { assert_includes access, it }
    end
  end

  test "the stored data line and the deletion paragraph name the same game data" do
    configure_legal
    game_data = {
      fr: [ "collection", "vitrine", "paliers de sets", "sets perso", "objectifs", "succès", "dos de carte débloqués", "dos de carte actif", "thème de menu actif", "capsules", "bonus du jour",
            "récompenses de la mission hebdo", "amitiés", "invitations", "code ami", "entrées du fil d'activité", "dernière activité" ],
      en: [ "collection", "showcase", "set tiers", "custom sets", "goals", "achievements", "card back unlocks", "active card back", "active menu theme", "capsules", "daily bonuses",
            "weekly mission rewards", "friendships", "invitations", "friend code", "activity feed entries", "latest activity" ]
    }

    game_data.each do |locale, terms|
      get legal_path(locale:)

      stored = css_select(".legal__stored-activity").sole.text
      deletion = css_select(".legal__retention + p").text
      terms.each do |term|
        assert_includes stored, term
        assert_includes deletion, term
      end
    end
  end

  test "the privacy section names the stored Steam library list: what is kept, how long, what deletion erases, how to export or object" do
    configure_legal
    library = {
      fr: { stored: "si vous vous connectez avec Steam et laissez «\u202FSynchroniser mes jeux Steam\u202F» activé dans les paramètres\u202F: la liste des jeux du catalogue que contient votre bibliothèque Steam, lue chez Steam une fois par jour pour votre set «\u202FMa bibliothèque Steam\u202F», avec la date de sa dernière synchronisation et, quand Steam ne partage plus votre bibliothèque, depuis quand\u202F;",
            retention: "la liste des jeux de votre bibliothèque Steam\u202F: tant que le compte existe et que la synchronisation est activée\u202F; elle est effacée aussitôt que vous désactivez «\u202FSynchroniser mes jeux Steam\u202F» dans les paramètres ou supprimez votre compte\u202F;",
            list: "la liste de votre bibliothèque Steam", setting: "synchronisation des jeux Steam", objection: "désactivez «\u202FSynchroniser mes jeux Steam\u202F»",
            service: "Steam (Valve) gère la connexion et fournit votre nom de profil et, une fois par jour tant que la synchronisation est activée, les jeux de votre bibliothèque Steam\u202F;",
            updated: "Dernière mise à jour\u202F: 22 décembre 2026" },
      en: { stored: 'if you sign in with Steam and leave "Sync my Steam games" on in the settings: the list of the catalog games your Steam library holds, read from Steam once a day for your "My Steam library" set, with the date of its last sync and, when Steam stops sharing your library, since when;',
            retention: 'the list of your Steam library\'s games: as long as the account exists and the sync is on; it is erased at once when you turn "Sync my Steam games" off in the settings or delete your account;',
            list: "your Steam library list", setting: "Steam games sync", objection: 'turn "Sync my Steam games" off',
            service: "Steam (Valve) handles sign-in and provides your profile name and, once a day while the sync is on, the games of your Steam library;",
            updated: "Last updated: 22 December 2026" }
    }

    library.each do |locale, copy|
      get legal_path(locale:)

      assert_response :success
      assert_select ".legal__stored-steam-library", copy[:stored]
      assert_select ".legal__retention .legal__retention-steam-library", copy[:retention]
      assert_select ".legal__section li", text: /#{Regexp.escape(copy[:setting])}\)/
      assert_includes css_select(".legal__retention + p").text, "#{copy[:list]}, "
      assert_includes css_select(".legal__access").sole.text, copy[:list]
      assert_includes css_select(".legal__objection").sole.text, copy[:objection]
      assert_select ".legal__section li", copy[:service]
      assert_select ".legal__updated", copy[:updated]
    end
  end

  test "the outside services name OVH, which keeps the encrypted backups in France" do
    configure_legal

    get legal_path(locale: :fr)

    assert_response :success
    assert_select ".legal__backup_host", "OVH SAS conserve les sauvegardes de la base de données, chiffrées avant de quitter le serveur\u202F: il ne peut pas les lire. Données hébergées en France\u202F;"

    get legal_path(locale: :en)

    assert_select ".legal__backup_host", "OVH SAS stores the database backups, encrypted before they leave the server, so it cannot read them. Data hosted in France;"
  end

  test "neither locale calls a deleted account anonymised" do
    configure_legal

    %i[fr en].each do |locale|
      get legal_path(locale:)

      assert_response :success
      assert_no_match(/anonymis/i, response.body)
    end
  end

  test "the privacy section opens by naming the controller of the data, with the contact when there is one" do
    configure_legal(contact_email: "contact@example.test")

    get legal_path(locale: :fr)

    assert_select "#legal-privacy + p.legal__controller",
      "Le responsable du traitement de vos données est Thomas Eyermann, éditeur de Gameble, joignable à contact@example.test."
    assert_select ".legal__controller a.legal__link[href=?]", "mailto:contact@example.test"

    get legal_path(locale: :en)

    assert_select "#legal-privacy + p.legal__controller",
      "The controller of your data is Thomas Eyermann, publisher of Gameble, reachable at contact@example.test."
  end

  test "an older browser reads the legal page, which the public card page's footer links to" do
    configure_legal

    get legal_path(locale: :en), headers: { "User-Agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 11.6; rv:92.0) Gecko/20100101 Firefox/92.0" }

    assert_response :success
    assert_select ".legal__ownership"
  end

  test "once the market has opened, the hub shows the outbid offers and the listings ending soon, not the purse" do
    open_market!(first_opened_at: 1.day.ago)
    seller = accounts_players(:moderator)
    soon = listing!(seller:, card_season: catalog_card_seasons(:common_card_one), ends_at: 15.minutes.from_now)
    listing!(seller:, card_season: catalog_card_seasons(:rare_card_one), hours: 24)
    mint!(@player, 4_000)
    sign_in(@player)

    get home_path(locale: :en)

    assert_select ".hub-market .picoin-amount__figure", { text: "4,000", count: 0 }
    assert_select ".hub-market__alert", false
    assert_select ".hub-market__row[href=?]", market_listing_path(locale: :en, token: soon.token), 1
    assert_select ".hub-market__count", "2 listings open."
    assert_select ".hub-market .panel.hub-linked h2 a.hub-linked__link[href=?]", market_path(locale: :en), "Market"
    assert_select ".hub-market .button--link", false
    assert_select ".hub-volume", false
  end

  test "the hub market panel draws the PiCoins traded over the last two weeks" do
    open_market!(first_opened_at: 20.days.ago)
    seller = accounts_players(:moderator)
    sold = ->(price, at) { listing!(seller:, card_season: catalog_card_seasons(:common_card_one), status: "sold").update_columns(sold_at: at, final_price: price) }
    sold.call(3_000, 10.days.ago)
    sold.call(4_500, 1.day.ago)
    sign_in(@player)

    get home_path(locale: :fr)

    assert_select ".hub-volume" do
      assert_select ".hub-volume__amount .picoin-amount__figure", "4,5k"
      assert_select ".hub-volume__change--up .visually-hidden", "En hausse de 50 % par rapport aux 7 jours d'avant."
      assert_select ".chart.chart--spark[aria-hidden=true] canvas"
    end
    series = JSON.parse(css_select(".hub-volume [data-chart-series-value]").first["data-chart-series-value"])
    assert_equal "volume", series["kind"]
    assert_equal 14, series["series"]["volume"].size
    assert_equal [ 3_000, 4_500 ], series["series"]["volume"].select(&:positive?)
    assert_select "[style]", false
  end

  test "before the market opens the hub has no market panel" do
    sign_in(@player)
    get home_path(locale: :en)

    assert_select ".hub-market", false
  end
end
