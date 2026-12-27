require "test_helper"
require_relative "../support/market"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/season_records"
require_relative "../../app/domains/catalog/test/support/catalog_sets"

# The how-it-works screen: the rules of the game for a visitor and a player,
# every number checked against the constant the game applies, computed here
# rather than through the screen's helper.
class HowItWorksTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include MarketSettings
  include SeasonRecords
  include CatalogSets

  setup { delete_market_settings! }

  FRENCH_HEADINGS = [
    "Quels jeux deviennent des cartes", "La rareté", "Capsules et probabilités", "Le rythme des capsules",
    "La capsule quotidienne", "Les missions", "Le quota de la semaine", "Les saisons", "Les sets", "Compléter un set", "Les duels"
  ].freeze

  FRENCH_MARKET_HEADINGS = [ "Le marché", "Les ordres d'achat", "Les cartes voulues", "La boutique de la Confrérie" ].freeze

  ENGLISH_HEADINGS = [
    "Which games become cards", "Rarity", "Capsules and odds", "The pace of capsules",
    "The daily capsule", "Missions", "The weekly quota", "Seasons", "Sets", "Completing a set", "Duels"
  ].freeze

  ENGLISH_MARKET_HEADINGS = [ "The market", "Buy orders", "Wanted cards", "The Brotherhood's shop" ].freeze

  # `parts` out of `whole` as a percent with at most two decimals, written
  # the way the locale writes it.
  def expected_percent(parts, whole, locale)
    integer, fraction = (BigDecimal(parts) * 100 / whole).round(2).to_s("F").split(".")
    fraction = fraction.to_s.sub(/0+\z/, "")
    number = fraction.empty? ? integer : [ integer, fraction ].join(locale == :fr ? "," : ".")
    locale == :fr ? "#{number} %" : "#{number}%"
  end

  def shown_value(percent)
    BigDecimal(percent.delete("%  ").tr(",", "."))
  end

  def rarity_name(tier, locale)
    I18n.t("catalog.rarity.#{Catalog::Rarity::TIERS.fetch(tier)}", locale:)
  end

  def odds_tables
    {
      "regular" => Game::PackRules.call.regular_odds, "bonus" => Game::PackRules.call.bonus_odds,
      "reward" => Game::PackRules.call.reward_odds, "epic_or_better" => Game::PackRules.call.epic_or_better_odds,
      "pixel_top" => { 2 => 6_500, 3 => 2_500, 4 => 700, 5 => 300 }, "pixel_floor" => Game::PackRules.call.regular_odds,
      "daily_mission" => { 2 => 8_000, 3 => 1_800, 4 => 190, 5 => 10 }, "weekly_mission" => { 2 => 7_000, 3 => 2_400, 4 => 588, 5 => 12 }
    }
  end

  def rows_of(selector)
    css_select(selector).map { [ it.at_css(".how-it-works__name").text.strip, it.at_css(".how-it-works__percent").text.strip ] }
  end

  def assert_every_odds_table(locale)
    odds_tables.each do |name, odds|
      rows = rows_of("table.how-it-works__odds[data-odds=#{name}] tbody tr")
      expected = odds.sort.map { |tier, parts| [ rarity_name(tier, locale), expected_percent(parts, Game::PackRules.call.odds_total, locale) ] }
      assert_equal expected, rows, "the #{name} odds"
      assert_equal 100, rows.sum { |_, percent| shown_value(percent) }, "the #{name} odds sum to 100"
      assert_select "table[data-odds=#{name}] tbody svg.pixel-icon", odds.size
    end
  end

  def assert_rarity_shares(locale)
    shares = Catalog::RarityThresholds::SHARES
    basis = Catalog::RarityThresholds::BASIS
    common = Catalog::RarityThresholds::COMMON
    expected = Catalog::Rarity::TIERS.keys.sort.reverse.map do |tier|
      [ rarity_name(tier, locale), expected_percent(shares.fetch(tier) { basis - shares.values.sum }, basis, locale) ]
    end
    rows = rows_of("[data-rarity-shares] li")

    assert_equal expected, rows
    assert_equal shares.keys.sort.reverse + [ common ], css_select("[data-rarity-shares] li").map { Catalog::Rarity::TIERS.key(it["data-tier"].to_sym) }
    assert_equal 100, rows.sum { |_, percent| shown_value(percent) }
  end

  def assert_rarity_rule(locale)
    %w[rule score].each do |key|
      assert_select "section[aria-labelledby=how-it-works-rarity] p", I18n.t("pages.how_it_works.rarity.#{key}", locale:)
    end
  end

  def assert_numbers(locale)
    minutes = ->(count) { I18n.t("pages.how_it_works.minutes", count:, locale:) }
    reviews = ActiveSupport::NumberHelper.number_to_delimited(Steam::ReviewFloor.call, locale:)

    assert_select ".how-it-works__review-floor", /(?<![\d ,])#{Regexp.escape(reviews)}(?![\d ,])/
    assert_select ".how-it-works__pack-size", /\b#{Game::PackRules.call.size}\b/
    assert_select ".how-it-works__bank", /\b#{Game::PackRules.call.bank_size}\b/
    assert_select ".how-it-works__interval", /\b#{Regexp.escape(minutes.(Game::PackRules.call.interval.in_minutes.to_i))}/
    assert_select ".how-it-works__refill", /\b#{Regexp.escape(minutes.((Game::PackRules.call.bank_size * Game::PackRules.call.interval).in_minutes.to_i))}/
    assert_select ".how-it-works__bonus-size", /\b#{Game::PackRules.call.bonus_size}\b/
    assert_select ".how-it-works__reward-size", /\b#{Game::PackRules.call.size}\b/
    assert_select ".how-it-works__reserve", I18n.t("pages.how_it_works.daily.special", locale:)
    assert_select ".how-it-works__themes", /\b#{Catalog::Themes.keys.size}\b/
    assert_select ".how-it-works__franchises", /\b#{smallest_franchise_set}\b/
    assert_select ".how-it-works__studios",
      /#{Regexp.escape(ActiveSupport::NumberHelper.number_to_delimited(studio_set_review_floor, locale:))}/
    assert_select ".how-it-works__set-tiers", I18n.t("pages.how_it_works.sets.tiers", locale:)
    assert_duel_numbers(locale)
  end

  def assert_duel_numbers(locale)
    rules = Game::LanesRules
    assert_select "#how-it-works-duels"
    assert_duel_line "decks", rules.deck_sizes.min, rules.deck_sizes.max, rules.deck_budget, *rules.defence_prices
    assert_duel_line "placing", rules.most_cards_a_turn, *rules.turn_budgets, rules.cards_a_lane
    assert_duel_line "strike", rules.defence_weight
    assert_duel_line "live", rules.live_turn.to_i, rules.absence.to_i
    assert_duel_line "deferred", *rules.deferred_turn_days
    assert_duel_line "slots", Game::Capacity::FREE[:deck], Game::Capacity::CEILING[:deck]
    assert_select ".how-it-works__duel-capsule", 0
    assert_select "#how-it-works-duels ~ table.how-it-works__odds, table.how-it-works__odds[data-odds=duel]", 0
    assert_no_match(/\b(shots?|life|tirs?|PV)\b/i, css_select("section[aria-labelledby=how-it-works-duels]").text, locale.to_s)
  end

  def assert_duel_line(name, *numbers)
    assert_select ".how-it-works__duel-#{name}", Regexp.new(numbers.map { "\\b#{it}\\b" }.join(".*"))
  end

  # The tier sentence's rows, by their sizes, with the ranks each names.
  TIER_ROWS = {
    3..4 => [], 5..9 => %w[master], 10..19 => %w[expert master], 20..59 => %w[adept expert master],
    60..199 => %w[apprentice adept expert master], 200.. => %w[novice apprentice adept expert master]
  }.freeze

  test "each row of the tier sentence agrees with the tiers the game gives a set of its sizes" do
    english = I18n.t("pages.how_it_works.sets.tiers", locale: :en)
    french = I18n.t("pages.how_it_works.sets.tiers", locale: :fr)

    TIER_ROWS.each do |sizes, ranks|
      [ sizes.begin, sizes.end ].compact.each do |size|
        assert_equal ranks + [ "complete" ], Catalog::TierTable.tiers(size).keys, size
      end
      assert_includes english, sizes.end ? "#{sizes.begin} to #{sizes.end}" : "from #{sizes.begin}"
      assert_includes french, sizes.end ? "de #{sizes.begin} à #{sizes.end}" : "à partir de #{sizes.begin}"
    end
    assert_equal [
      [ 200, [ Rational(1, 10), Rational(1, 4), Rational(1, 2), Rational(3, 4), Rational(9, 10) ] ],
      [ 60, [ Rational(1, 10), Rational(1, 4), Rational(1, 2), Rational(3, 4) ] ],
      [ 20, [ Rational(1, 4), Rational(1, 2), Rational(3, 4) ] ],
      [ 10, [ Rational(1, 3), Rational(2, 3) ] ],
      [ 5, [ Rational(1, 2) ] ],
      [ 0, [] ]
    ], Catalog::TierTable::ROWS, "the sentence states these rows: change its copy with them"
    assert_equal [ "complete" ], Catalog::TierTable.tiers(4).keys
    assert_equal %w[master complete], Catalog::TierTable.tiers(5).keys
    Catalog::TierTable::RANKS.each do |rank|
      assert_includes english, I18n.t("library.set_progress.tiers.#{rank}", locale: :en)
      assert_includes french, I18n.t("library.set_progress.tiers.#{rank}", locale: :fr)
    end
  end

  test "a visitor reads every section in French, its numbers those the game applies" do
    get how_it_works_path(locale: :fr)

    assert_response :success
    assert_select "html[lang=fr]"
    assert_select "title", /Comment ça marche/
    assert_select ".top-bar__phone-back", false
    assert_select "main h1", "Comment ça marche"
    assert_equal FRENCH_HEADINGS, css_select("main section.how-it-works__section > h2").map { it.text.strip }
    css_select("main section.how-it-works__section").each do |section|
      assert_equal section["aria-labelledby"], section.at_css("h2")["id"]
    end
    assert_every_odds_table(:fr)
    assert_select ".how-it-works__pixel", /Capsule Pixel|capsule Pixel/
    assert_select "table[data-odds=pixel_top] tr[data-tier=commune]", 0
    assert_rarity_shares(:fr)
    assert_rarity_rule(:fr)
    assert_numbers(:fr)
    Catalog::HallOfFame.keys.each do |key|
      assert_select ".how-it-works__hall-of-fame li", /#{Regexp.escape(I18n.t("catalog.hall_of_fame.#{key}", locale: :fr))}/
    end
    assert_select ".how-it-works__ufos", /Les OVNI/
    assert_select "[style]", false
  end

  test "a player reads the same sections in English" do
    sign_in(accounts_players(:player))

    get how_it_works_path(locale: :en)

    assert_response :success
    assert_select "html[lang=en]"
    assert_select "main h1", "How it works"
    assert_equal ENGLISH_HEADINGS, css_select("main section.how-it-works__section > h2").map { it.text.strip }
    assert_every_odds_table(:en)
    assert_select ".how-it-works__pixel", /Pixel capsule/
    assert_select "table[data-odds=pixel_top] tr[data-tier=common]", 0
    assert_rarity_shares(:en)
    assert_rarity_rule(:en)
    assert_numbers(:en)
    assert_select "[style]", false
  end

  test "the day and week rules give the next day change and week start for the browser to show in its own time" do
    travel_to(Time.utc(2026, 10, 14, 10)) { get how_it_works_path(locale: :fr) }

    assert_select "p", "Une fois par jour, une capsule offerte vous attend sur le pont. Le jour change à 00:00 UTC."
    assert_select "p time[datetime='2026-10-15T00:00:00Z'][data-controller=local-time][data-local-time-style-value=time]" \
      "[data-local-time-suffix-value=', heure locale']", "00:00 UTC"
    assert_select "p time[datetime='2026-10-19T00:00:00Z'][data-controller=local-time][data-local-time-style-value=weekday-time]" \
      "[data-local-time-suffix-value=', heure locale']", "2026-10-19 00:00 UTC"
    assert_select "p", /\AChaque semaine, pendant sept jours à partir du 2026-10-19 00:00 UTC, tous les joueurs/
    assert_select "p", text: /heure locale/, count: 0
  end

  test "the missions section says when they change and what they pay, then lists the seven and what a duel must be to count" do
    copy = {
      fr: [ "Chaque jour à 00:00 UTC, trois missions changent, les mêmes pour tous les joueurs. Chacune rapporte une capsule de mission\u202F: 3 cartes, jamais de #{rarity_name(1, :fr)}.",
            [ "Ouvrir 20 capsules", "Faire un échange", "Terminer un duel", "Confier 5 cartes", "Mettre une carte en vente", "Jouer au Daily Pixel", "Terminer un entraînement" ],
            "Un duel compte s'il est joué jusqu'au bout." ],
      en: [ "Every day at 00:00 UTC, three missions change, the same for all players. Each one pays a mission capsule: 3 cards, never a #{rarity_name(1, :en)}.",
            [ "Open 20 capsules", "Make a trade", "Finish a duel", "Entrust 5 cards", "Put a card up for sale", "Play the Daily Pixel", "Finish a practice duel" ],
            "A duel counts when it is played to its end." ]
    }

    copy.each do |locale, (change, missions, duels)|
      get how_it_works_path(locale:)

      assert_select "section[aria-labelledby=how-it-works-missions]" do
        assert_select ".how-it-works__missions-change", change
        assert_select ".how-it-works__missions-change time[data-controller=local-time]", "00:00 UTC"
        assert_equal missions, css_select(".how-it-works__daily-missions li").map { it.text.strip }
        assert_select ".how-it-works__daily-missions + .how-it-works__missions-duels", duels
        assert_select "table[data-odds=daily_mission]"
      end
    end
  end

  test "the missions section goes on with the week's: when they change, what they pay, all three and their odds" do
    travel_to(Time.utc(2026, 10, 14, 10))
    {
      fr: [ "Chaque semaine, le 2026-10-19 00:00 UTC, deux missions plus longues changent à leur tour. Chacune rapporte une capsule de mission de 3 cartes, dont au moins une Épique ou mieux.",
            [ "Ouvrir 350 capsules", "Échanger avec 3 amis", "Terminer 5 duels" ], "Mission de la semaine" ],
      en: [ "Every week, on 2026-10-19 00:00 UTC, two longer missions change in turn. Each one pays a mission capsule of 3 cards, at least one of them Epic or better.",
            [ "Open 350 capsules", "Trade with 3 friends", "Finish 5 duels" ], "Weekly mission" ]
    }.each do |locale, (sentence, missions, table)|
      get how_it_works_path(locale:)

      assert_select "section[aria-labelledby=how-it-works-missions]" do
        assert_select "table[data-odds=daily_mission] ~ .how-it-works__missions-week", sentence
        assert_select ".how-it-works__missions-week time[data-local-time-style-value=weekday-time]"
        assert_equal missions, css_select(".how-it-works__weekly-missions li").map { it.text.strip }
        assert_select "table[data-odds=weekly_mission]", /#{table}/
      end
    end
  end

  test "the missions section ends on how long an uncollected capsule waits" do
    { fr: "Une capsule non récupérée vous attend 14 jours après le changement de mission.",
      en: "A capsule you have not collected waits for you 14 days after the mission changes." }.each do |locale, sentence|
      get how_it_works_path(locale:)

      assert_select "section[aria-labelledby=how-it-works-missions] > .how-it-works__missions-waiting:last-child", sentence
    end
  end

  test "the screen sits under no tab, its phone back to the profile" do
    sign_in(accounts_players(:player))
    get how_it_works_path(locale: :fr)

    assert_select "a.tab-bar__tab[aria-current]", false
    assert_select ".top-bar a.top-bar__phone-back[href='/fr/me']", /Mon profil/
  end

  test "the screen renders the same with no published season" do
    get how_it_works_path(locale: :en)
    published = css_select("main").sole.to_html

    unpublish_seasons!
    get how_it_works_path(locale: :en)

    assert_response :success
    assert_equal published, css_select("main").sole.to_html
  end

  def headings
    css_select("main section.how-it-works__section > h2").map { it.text.strip }
  end

  def exact(amount, locale)
    ActiveSupport::NumberHelper.number_to_delimited(amount, locale:)
  end

  def percent_of(basis_points, locale)
    expected_percent(basis_points, 10_000, locale)
  end

  def assert_market_numbers(settings, locale)
    rows = css_select("[data-market=rarities] tbody tr").map { |row| [ row.at_css(".how-it-works__name").text.strip ] + row.css("td").map { it.text.strip } }
    not_sold = "—#{I18n.t("pages.how_it_works.market.table.not_sold", locale:)}"
    expected = Catalog::Rarity::TIERS.sort.map do |_, key|
      sold = Game::Market::SoldRarities.rarity?(key)
      [ rarity_name(Catalog::Rarity::TIERS.key(key), locale), exact(settings.public_send(:"entrustment_#{key}"), locale),
        sold ? exact(settings.public_send(:"stamp_#{key}"), locale) : not_sold, sold ? exact(settings.public_send(:"minimum_price_#{key}"), locale) : not_sold ]
    end

    assert_equal expected, rows
    assert_select "[data-market=rarities] tbody svg.pixel-icon", 5
    assert_select ".how-it-works__fees", /#{Regexp.escape(percent_of(settings.commission_basis_points, locale))}/
    assert_select ".how-it-works__auction", /#{Regexp.escape(percent_of(settings.increment_basis_points, locale))}/
    assert_select ".how-it-works__entrust", /#{Regexp.escape(exact(settings.daily_cap, locale))}/
    assert_select ".how-it-works__maximum li", /#{Regexp.escape(I18n.t("pages.how_it_works.minutes", count: settings.soft_close_seconds / 60, locale:))}/
    assert_select ".how-it-works__maximum li", /\b#{settings.unusual_maximum_multiple}\b/
    assert_select "[style]", false
    assert_no_match(/[€$]/, css_select(".how-it-works__section:last-of-type").text)
  end

  test "before the first opening neither language shows a market section" do
    open_market!(open: false, first_opened_at: nil)

    get how_it_works_path(locale: :fr)

    assert_equal FRENCH_HEADINGS, headings
    assert_select "[data-market]", false

    sign_in(accounts_players(:player))
    get how_it_works_path(locale: :en)

    assert_equal ENGLISH_HEADINGS, headings
    assert_select "[data-market]", false
  end

  test "with no settings version the page is the ten sections" do
    get how_it_works_path(locale: :en)

    assert_equal ENGLISH_HEADINGS, headings
  end

  test "after the first opening a visitor reads the market section in French with the numbers of the version in force" do
    settings = open_market!(first_opened_at: Time.current)

    get how_it_works_path(locale: :fr)

    assert_response :success
    assert_equal FRENCH_HEADINGS + FRENCH_MARKET_HEADINGS, headings
    assert_market_numbers(settings, :fr)
    assert_select ".how-it-works__maximum li", 6
    assert_select ".how-it-works__fees", /Timbre Fiscal du Gamebler.*Effort de la Confrérie/m
  end

  test "after the first opening a player reads the market section in English" do
    settings = open_market!(first_opened_at: Time.current)
    sign_in(accounts_players(:player))

    get how_it_works_path(locale: :en)

    assert_equal ENGLISH_HEADINGS + ENGLISH_MARKET_HEADINGS, headings
    assert_market_numbers(settings, :en)
    assert_select ".how-it-works__fees", /Gamebler's Tax Stamp.*Brotherhood Effort/m
    assert_select "p + .how-it-works__maximum"
    assert_select "p", /To bid, you set My maximum/
    assert_select ".how-it-works__shop li", /auctions up to 5 Epics and 1 Legendary on the market, for 48 hours/
  end

  test "the market section says what the market sells and how many sales stay open, and the table dashes a Common's and an Uncommon's stamp and minimum" do
    open_market!(first_opened_at: Time.current)

    get how_it_works_path(locale: :en)

    assert_select ".how-it-works__picoins ~ .how-it-works__sold",
      "The market sells Rare, Epic and Legendary cards only. A Common or an Uncommon is entrusted, traded with a friend or bought at the Brotherhood's shop."
    assert_select "[data-market=rarities] + .how-it-works__slots",
      "You keep 5 sales open at once, up to 10 with bought slots: the sale form offers the next slot when all are taken."
    rows = css_select("[data-market=rarities] tbody tr")
    assert_equal %w[Common Uncommon], rows.select { it.at_css("td span[aria-hidden=true]") }.map { it.at_css(".how-it-works__name").text.strip }
    rows.first(2).each do |row|
      assert_match(/\A\d+\z/, row.at_css("td.how-it-works__entrustment").text.strip)
      %w[stamp minimum].each do |cell|
        assert_equal "—", row.at_css("td.how-it-works__#{cell} span[aria-hidden=true]").text
        assert_equal "not sold on the market", row.at_css("td.how-it-works__#{cell} .visually-hidden").text
      end
    end
  end

  test "the market section's new lines and the dashes read in French" do
    open_market!(first_opened_at: Time.current)

    get how_it_works_path(locale: :fr)

    assert_select ".how-it-works__sold", /\ALe marché ne vend que les cartes Rares, Épiques et Légendaires\./
    assert_select ".how-it-works__slots", /\AVous gardez 5 ventes ouvertes en même temps, jusqu'à 10 avec des emplacements achetés/
    assert_select "[data-market=rarities] td .visually-hidden", text: "non vendue au marché", count: 4
  end

  test "the buy orders section lists three rules, none of a direct sale, and the wanted section no sale to the order" do
    open_market!(first_opened_at: Time.current)

    get how_it_works_path(locale: :en)

    assert_select ".how-it-works__orders li", 3
    assert_select ".how-it-works__orders li", /A card published only as a Common or an Uncommon takes no order\./
    assert_select "#how-it-works-orders + p", /It waits for a player holding the card to put it up for auction\./
    assert_select "#how-it-works-wanted ~ p", /for each you choose to put it up for auction or to entrust it anyway\./
    assert_no_match(/straight to the order|sell it to the order/, response.body)
  end

  test "a newer settings version changes the numbers shown" do
    open_market!(first_opened_at: Time.current)
    settings = open_market!(first_opened_at: Time.current, commission_basis_points: 750, increment_basis_points: 300,
                            duration_long_hours: 96, entrustment_rare: 6_000)

    get how_it_works_path(locale: :en)

    assert_market_numbers(settings, :en)
    assert_select ".how-it-works__fees", /7\.5%/
    assert_select ".how-it-works__auction", /4 days/
  end

  test "a market closed again after its first opening still shows the section" do
    settings = open_market!(first_opened_at: 1.day.ago)
    close_market!(first_opened_at: 1.day.ago)

    get how_it_works_path(locale: :en)

    assert_equal ENGLISH_HEADINGS + ENGLISH_MARKET_HEADINGS, headings
    assert_market_numbers(settings, :en)
  end
end
