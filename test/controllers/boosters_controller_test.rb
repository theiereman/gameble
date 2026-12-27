require "test_helper"
require_relative "../support/game_packs"
require_relative "../support/game_sets"
require_relative "../support/market"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/catalog/test/support/season_records"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/game/test/support/set_tiers"
require_relative "../../app/domains/game/test/support/cosmetics"
require_relative "../../app/domains/game/test/support/player_states"

# The booster screen: the `booster` root controller's markup and values,
# an opened pack shown again, the booster top bar, the no-JavaScript
# fallback, the bank in JSON, and the visitor's refusal.
class BoostersControllerTest < ActionDispatch::IntegrationTest
  include GamePacks
  include GameSets
  include MarketSettings
  include SteamSignIn
  include CatalogSets
  include SeasonRecords
  include Holdings
  include SetTiers
  include Cosmetics
  include PlayerStates

  ROOT = "section#booster.booster[data-controller=booster]".freeze

  setup do
    @player = accounts_players(:player)
  end

  def root
    css_select(ROOT).sole
  end

  def value(name)
    root["data-booster-#{name}-value"]
  end

  def strings
    JSON.parse(value("strings"))
  end

  def bank_data(name)
    css_select("#{ROOT} template[data-booster-target=bank]").sole["data-#{name}"]
  end

  def market_template
    css_select("#{ROOT} template[data-booster-target=market]").first
  end

  def card_template_parts
    Nokogiri::HTML5.fragment(css_select("#{ROOT} template[data-booster-stage-target=card]").first.inner_html)
  end

  def card_actions
    card_template_parts.css(".booster-card__action[data-market]")
  end

  def held_templates
    css_select("#{ROOT} template[data-booster-target=held]").to_h { [ it["data-reserve"], it ] }
  end

  def held_parts(template, part)
    Nokogiri::HTML5.fragment(template.inner_html).css("template[data-part=#{part}]")
  end

  def opened(name)
    css_select("#{ROOT} template[data-booster-target=#{name}]")
  end

  def fragment(selector)
    Nokogiri::HTML5.fragment(css_select(selector).sole.inner_html)
  end

  # Attribute names that would carry a database id (`data-id`, `data-pack-id`…), in the root and its templates.
  def id_attributes
    nodes = css_select("#{ROOT}, #{ROOT} *").to_a + css_select("#{ROOT} template").flat_map { Nokogiri::HTML5.fragment(it.inner_html).css("*").to_a }
    nodes.flat_map { it.attributes.keys }.grep(/-id\z/)
  end

  # Two sets the opened `pack` reached a tier of: a ranked theme (expert)
  # and a metal theme (bronze), both of ten cards.
  def reach_set_tiers(pack)
    members = fixture_tier_ids + unheld_cards(5)
    reached = { insert_ranked_theme(members, key: "roguelike", season: catalog_seasons(:one)) => "expert",
                insert_theme(members, key: "horror", season: catalog_seasons(:one)) => "bronze" }
    reached.each do |set_id, tier|
      record_set_tier!(@player, set_id, tier, reached_by: "pack", pack_id: pack.id, reached_at: Time.current, held: 5)
    end
  end

  # Every key of a JSON document, at any depth.
  def json_keys(node)
    case node
    when Hash then node.keys + node.values.flat_map { json_keys(it) }
    when Array then node.flat_map { json_keys(it) }
    else []
    end
  end

  test "the French counts say the same at zero as at one" do
    %w[summary canister_facts].each do |key|
      plural = I18n.t("booster.strings.#{key}", locale: :fr)
      assert_equal plural[:one], plural[:zero], key
    end
  end

  test "a visitor is sent to the landing" do
    get booster_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
    assert_nil flash[:alert]
  end

  test "a player gets the screen with the bank, the season and every word, and the booster top bar" do
    now = Time.utc(2026, 10, 6, 14, 22)
    travel_to(now) { Game::FillBank.new.call(player: @player).value! }
    travel_to(now) { Game::OpenPack.new.call(player: @player).value! }
    sign_in(@player)

    travel_to(now) { get booster_path(locale: :en) }

    assert_response :success
    assert_select "title", "Capsule opening"
    assert_select "main h1.visually-hidden", "Capsule opening"
    assert_select ".top-bar .top-bar__title", "Capsule opening"
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_select "[style]", 0

    assert_equal "booster-panel-title", root["aria-labelledby"]
    assert_equal "/en/packs", value("open-url")
    assert_equal "/en/cards/SLUG", value("card-url")
    assert_equal "/en/cards/SLUG/seasons/NUMBER/repost", value("repost-url")
    assert_equal "/en/booster.json", value("bank-url")
    assert_equal ",", value("delimiter")
    assert_equal [ "1", "5" ], [ value("season"), value("pack-size") ]
    assert_equal %w[9 false 2026-10-06T14:32:00.000Z 2026-10-06T14:22:00.000Z 5],
      %w[available reserve-full next-available-at server-time next-pack-size].map { bank_data(it) }
    assert_equal [ nil ] * 3, %w[bank market held].map { root["data-booster-#{it}-value"] }
    BoostersHelper::BOOSTER_ACTIONS.each do |child, events|
      events.each { |event, method| assert_includes root["data-action"].split, "#{child}:#{event}->booster##{method}" }
      assert_select "#{ROOT} [data-controller~=#{child}]"
      assert_equal "#booster [data-controller~='#{child}']", root["data-booster-#{child}-outlet"]
    end
    assert_select "#{ROOT} [data-controller=booster-info]", 2
    assert_equal "#booster [data-controller~='booster-info']", root["data-booster-booster-info-outlet"]
    assert_select "#{ROOT} .booster-tray[data-booster-tray-palette-width-value='109'][data-booster-tray-palette-height-value='112']"
    assert_select "#{ROOT} [data-controller=booster-celebration]", 2
    assert_select "#{ROOT} template[data-booster-target=pack]", 0

    # The panel and the strip: the season and the capsule's size, the title and the reserve.
    assert_select "#{ROOT} .booster__info" do
      assert_select ".booster__kicker", "Capsule · Season 1 · 5 cards"
      assert_select ".booster__kicker [data-booster-info-target=size]", "5"
      assert_select "h2#booster-panel-title", "Grand catalogue"
      assert_select ".booster__count", "9"
      assert_select ".booster__unit", "capsules in reserve"
      assert_select ".booster__pip", 10
      assert_select ".booster__pip[data-lit]", 9
      assert_select ".booster__state-word", 0
    end
    assert_select "#{ROOT} .booster-strip h2#booster-title", "Season 1 · Grand catalogue"
    assert_select "#{ROOT} .booster__actions button.booster__open" do |(button)|
      assert_equal [ "Open the capsule", "Open the next one", "Reserve empty", "Skip" ], %w[open next empty skip].map { button["data-#{it}-label"] }
    end
    assert_select "#{ROOT} .booster__actions button.booster__reveal-all[disabled]", "Reveal all"
    assert_select "#{ROOT} .booster__actions a", 0

    # The canister, its words and the card a pack deals, cloned by the controllers.
    assert_select "#{ROOT} template[data-booster-canister-target=canister]"
    canister = Nokogiri::HTML5.fragment(css_select("#{ROOT} template[data-booster-canister-target=canister]").sole.inner_html)
    assert_equal "Open the capsule Season 1, grand catalogue, 5 cards", canister.at_css("button.booster-canister")["aria-label"]
    assert_equal "Grand catalogue", canister.at_css(".booster-canister__line--title").text
    assert_equal "grand catalogue", value("season-name")
    assert_select "#{ROOT} .booster__canister-facts", "5 cards"
    assert_select "#{ROOT} template[data-booster-stage-target=card]"
    assert_select "#{ROOT} dialog.booster-zoom[aria-labelledby=booster-zoom-title]"

    # Each tier's name, label and icon.
    rarities = css_select("#{ROOT} template[data-booster-target=rarity]")
    assert_equal %w[common uncommon rare epic legendary], rarities.map { it["data-tier"] }
    assert_equal %w[Common Uncommon Rare Epic Legendary], rarities.map { it["data-name"] }
    assert_equal "Legendary!", rarities.last["data-label"]
    rarities.each { assert_equal 1, Nokogiri::HTML5.fragment(it.inner_html).css("svg.pixel-icon.booster-card__label-icon[aria-hidden=true]").size }

    # The celebration's icons, with each rank's mark.
    assert_select "#{ROOT} template[data-booster-celebration-target=rank]", 10
    ranks = css_select("#{ROOT} .booster__info template[data-booster-celebration-target=rank]")
    assert_equal %w[novice apprentice adept expert master], ranks.map { it["data-rank"] }
    ranks.each do |rank|
      assert_equal 1, Nokogiri::HTML5.fragment(rank.inner_html).css("svg.rank-mark.rank-mark--#{rank["data-rank"]}:not(.rank-mark--fine)").size
    end
    folded = fragment("#{ROOT} .booster__info template[data-booster-celebration-target=folded]")
    assert_equal "/en/library", folded.at_css("a.booster-celebration__banner")["href"]
    assert folded.at_css(".booster-celebration__hint .booster-celebration__icon-wrap svg.pixel-icon.booster-celebration__icon")
    result = fragment("#{ROOT} .booster__info template[data-booster-celebration-target=result]")
    assert result.at_css(".booster-celebration__icon-wrap.booster-celebration__hint--arrow svg.pixel-icon.booster-celebration__icon[aria-hidden=true]")
    phone_result = fragment("#{ROOT} .booster-plate-band template[data-booster-celebration-target=result]")
    assert phone_result.at_css(".booster-celebration__icon-wrap.booster-celebration__arrow svg.pixel-icon.booster-celebration__icon")
    step = fragment("#{ROOT} .booster-plate-band template[data-booster-celebration-target=step]")
    assert_equal "Next result", step.at_css("button.booster-celebration__next")["aria-label"]
    assert step.at_css("button.booster-celebration__next svg.pixel-icon.booster-celebration__icon")
    check = fragment("#{ROOT} .booster__info template[data-booster-celebration-target=check]")
    assert check.at_css(".booster-celebration__icon-wrap.booster-celebration__check svg.pixel-icon.booster-celebration__icon")

    # The zoom's arrows.
    assert_select "#{ROOT} dialog.booster-zoom .card-detail__nav svg.pixel-icon.card-detail__nav-icon[aria-hidden=true]", 2
    assert_equal [ "Previous card", "Next card" ], css_select("#{ROOT} .booster-zoom .card-detail__nav").map { it["aria-label"] }

    # No database id.
    assert_empty id_attributes

    # The run-time templates, each a word of booster.strings.
    assert_equal "Card %{position} of %{total}, face down. Reveal.", strings["faceDown"]
    assert_equal({ "one" => "capsule in reserve", "other" => "capsules in reserve" }, strings["reserveUnit"])
    assert_equal [ "%{tier} TIER", "SET COMPLETE", "Next result" ], strings["celebration"].values_at("tierTitle", "completeTitle", "next")
    assert_equal({ "bronze" => "BRONZE", "silver" => "SILVER", "gold" => "GOLD", "novice" => "NOVICE", "apprentice" => "APPRENTICE",
      "adept" => "ADEPT", "expert" => "EXPERT", "master" => "MASTER", "complete" => "COMPLETE" }, strings.dig("celebration", "tiers"))
    assert_equal "%{tier} tier reached: %{set}, %{owned} cards out of %{total}.", strings.dig("celebration", "announceTier")
    assert_equal I18n.t("booster.strings", locale: :en).keys.map { it.to_s.camelize(:lower) }.sort, strings.keys.sort

    # The top bar: back, title, rarity counter and the static reserve chip, no packs chip link.
    assert_select ".top-bar .top-bar__start[data-controller=navigation-lock] a.button[href='/en']"
    assert_select ".top-bar .rarity-counter[data-controller=rarity-counter][data-rarity-counter-delimiter-value=','][data-rarity-counter-legend-url-value='/en/rarity-legend']"
    assert_select ".top-bar .rarity-counter__count[data-rarity-counter-target=count][data-tier]", 5
    assert_equal %w[common uncommon rare epic legendary], css_select(".top-bar .rarity-counter__count").map { it["data-tier"] }
    assert_select ".top-bar #rarity-legend tbody tr", 5
    assert_select ".top-bar #rarity-legend [data-rarity-counter-target]", false
    assert_select ".top-bar .packs-chips#reserve-chip[data-controller=reserve-chip] div.packs-chip--static" do
      assert_select ".packs-chip__count[data-reserve-chip-target=count]", "9"
      assert_select ".packs-chip__label[data-reserve-chip-target=label]", "in reserve"
      assert_select ".packs-chip__next[data-controller=countdown][data-countdown-refresh-value=false] .packs-chip__fill [data-countdown-target=segment]"
      assert_select ".packs-chip__next [data-countdown-target=clock]", /\A\d\d:\d\d\z/
    end
    assert_equal "/en/packs-chip?reserve=true", css_select(".packs-chip--static .packs-chip__next").sole["data-countdown-refresh-url-value"]
    chip = css_select(".packs-chips").sole
    assert_equal [ "/en/packs-chip?reserve=true", "false" ], [ chip["data-reserve-chip-refresh-url-value"], chip["data-reserve-chip-full-value"] ]
    assert_equal({ "one" => "%{number} in reserve", "other" => "%{number} in reserve" }, JSON.parse(chip["data-reserve-chip-templates-value"]))
    assert_select ".top-bar a.packs-chip", 0
    assert_select ".tab-bar[data-controller~=navigation-lock] a.tab-bar__tab[href='/en/booster'][aria-current=page]"

    # Without JavaScript, the form and the way back; hidden once the screen draws.
    assert_select "#{ROOT} + .booster__fallback" do
      assert_select "form[action='/en/packs'][method=post] button.button--primary", "Open the capsule"
      assert_select "a", 0
    end
  end

  test "with the market open the root carries what a quick entrust or sale posts, the sale only for Rare and above" do
    settings = open_market!(first_opened_at: 1.day.ago)
    sign_in(@player)

    get booster_path(locale: :en)

    market = market_template
    assert_equal [ market_entrustments_path(locale: :en), market_sales_path(locale: :en), settings.token ], %w[entrust-url sell-url settings].map { market["data-#{it}"] }
    assert_equal settings.preselected_duration_hours.to_s, market["data-duration"]
    assert_equal Catalog::Rarity::TIERS.values.map(&:to_s).sort, market.attributes.keys.grep(/\Adata-entrustment-/).map { it.delete_prefix("data-entrustment-") }.sort
    assert_equal %w[epic legendary rare], market.attributes.keys.grep(/\Adata-minimum-price-/).map { it.delete_prefix("data-minimum-price-") }.sort
    assert_equal settings.minimum_price(:rare).to_s, market["data-minimum-price-rare"]
    assert_equal settings.entrustment(:common).to_s, market["data-entrustment-common"]
    assert_equal %w[entrust sell], card_actions.map { it["data-market"] }
    assert_equal "rare epic legendary", card_actions.find { it["data-market"] == "sell" }["data-tiers"]
    assert_nil card_actions.find { it["data-market"] == "entrust" }["data-tiers"]
  end

  test "with the market closed the root carries no market" do
    close_market!(first_opened_at: 1.day.ago)
    sign_in(@player)

    get booster_path(locale: :en)

    assert_nil market_template
    assert_empty card_actions
    assert_equal 1, card_template_parts.css(".booster-card__repost").size
  end

  test "in JSON, a player gets the bank alone, as the root's values carry it, and nothing is written" do
    now = Time.utc(2026, 10, 6, 14, 22)
    travel_to(now) { Game::FillBank.new.call(player: @player).value! }
    travel_to(now) { Game::OpenPack.new.call(player: @player).value! }
    sign_in(@player)

    assert_no_difference -> { unopened_pack_count(@player) } do
      travel_to(now + 4.minutes) { get booster_path(locale: :en, format: :json) }
    end

    assert_response :success
    assert_equal "application/json", response.media_type
    assert_equal %w[bank held], response.parsed_body.keys
    assert_equal({ "available" => 9, "special" => 0, "openable" => 9, "reserveFull" => false, "nextSpecialKind" => nil, "nextAvailableAt" => "2026-10-06T14:32:00.000Z",
      "serverTime" => "2026-10-06T14:26:00.000Z", "nextPackSize" => 5, "nextSpecialSize" => nil }, response.parsed_body["bank"])
    standard = Nokogiri::HTML5.fragment(response.parsed_body.dig("held", "standard")).at_css("template[data-booster-target=held]")
    assert_equal Game::Reserve.available(@player.id, "standard", now:).first.token, standard["data-token"]
    assert_nil response.parsed_body.dig("held", "special")
    assert_empty json_keys(response.parsed_body).grep(/\Aid\z|Id\z/)
  end

  test "in JSON, a visitor is refused and asked to sign in" do
    get booster_path(locale: :en, format: :json)

    assert_response :unauthorized
    assert_equal({ "error" => { "code" => "sign_in_required", "message" => I18n.t("authorization.sign_in_required", locale: :en) } }, response.parsed_body)
  end

  test "a named season shows its name in the reader's language in place of the fallback" do
    create_pack(@player, available_at: 1.hour.ago)
    catalog_seasons(:one).update_columns(name_en: "Winter", name_fr: "Hiver")
    sign_in(@player)

    { fr: [ "Hiver", "Saison 1 · Hiver", "Ouvrir la capsule Saison 1, Hiver, 5 cartes" ],
      en: [ "Winter", "Season 1 · Winter", "Open the capsule Season 1, Winter, 5 cards" ] }.each do |locale, (title, strip, label)|
      get booster_path(locale:)

      assert_select "#{ROOT} h2#booster-panel-title", title
      assert_select "#{ROOT} .booster-strip h2#booster-title", strip
      assert_equal title, value("season-name")
      canister = fragment("#{ROOT} template[data-booster-canister-target=canister]")
      assert_equal title, canister.at_css(".booster-canister__line--title").text
      assert_equal label, canister.at_css("button.booster-canister")["aria-label"]
    end
  end

  test "without a published season, the screen gets no season number nor repost, and the fallback stays" do
    create_pack(@player, available_at: 1.hour.ago)
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)
    sign_in(@player)

    get booster_path(locale: :en)

    assert_response :success
    assert_equal [ "0", "" ], [ value("season"), value("repost-url") ]
    assert_select "#{ROOT} .booster__kicker", "Capsule · 5 cards"
    assert_select "#{ROOT} .booster-strip h2#booster-title", "Grand catalogue"
    canister = Nokogiri::HTML5.fragment(css_select("#{ROOT} template[data-booster-canister-target=canister]").sole.inner_html)
    assert_equal "Open the capsule, grand catalogue, 5 cards", canister.at_css("button.booster-canister")["aria-label"]
    assert_nil canister.at_css(".booster-canister__line--season")
    assert_select ".booster__fallback form[action='/en/packs'] button", "Open the capsule"
    assert_select ".booster__fallback a", 0
  end

  test "an empty reserve: no form in the fallback, the screen told so, in French with its delimiter" do
    create_pack(@player, available_at: 1.day.from_now)
    sign_in(@player)

    get booster_path(locale: :fr)

    assert_response :success
    assert_equal "0", bank_data("available")
    assert_equal "\u00A0", value("delimiter")
    assert_select "#{ROOT} .booster__empty:not([hidden]) .booster__empty-title", "Réserve vide"
    assert_select "#{ROOT} button.booster__open[data-open-label='Ouvrir la capsule'][data-empty-label='Réserve vide']"
    assert_select "#{ROOT} .booster__count", "0"
    assert_select "#{ROOT} .booster__unit", "capsule en réserve"
    celebration = strings["celebration"]
    assert_equal [ "PALIER %{tier}", "SET COMPLET", "Résultat suivant", "\u202F; " ], celebration.values_at("tierTitle", "completeTitle", "next", "announceSeparator")
    assert_equal({ "zero" => "%{count} PALIER ATTEINT", "one" => "%{count} PALIER ATTEINT", "other" => "%{count} PALIERS ATTEINTS" }, celebration["folded"])
    assert_equal "argent", celebration.dig("spokenTiers", "silver")
    assert_equal "/fr/cards/SLUG", value("card-url")
    assert_select ".booster__fallback form", 0
    assert_select ".booster__fallback a", 0
    assert_select ".packs-chip--static .packs-chip__label", "en réserve"
  end

  test "each reserve tells the size of its own next capsule, the older daily one not counting for the standard reserve" do
    create_pack(@player, kind: :bonus, available_at: 2.hours.ago)
    create_pack(@player, available_at: 1.hour.ago)
    sign_in(@player)

    get booster_path(locale: :en)

    assert_response :success
    assert_equal %w[5 3 5], [ bank_data("next-pack-size"), bank_data("next-special-size"), value("pack-size") ]
    assert_select "#{ROOT} .booster__canister-facts", "5 cards"

    get booster_path(locale: :en, reserve: :special)

    assert_select "#{ROOT} .booster__kicker [data-booster-info-target=size]", "3"
    assert_select "#{ROOT} .booster__canister-facts", "3 cards"
  end

  test "given one of the player's opened packs, the screen carries it: its cards in drawn order, their faces, the current bank" do
    pack = create_pack(@player, cards: fixture_tier_ids, opened_at: 1.minute.ago)
    reach_set_tiers(pack)
    create_pack(@player, available_at: 1.hour.ago)
    sign_in(@player)

    assert_no_difference -> { unopened_pack_count(@player) } do
      get booster_path(locale: :fr, pack: pack.token)
    end

    assert_response :success
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_select "[style]", 0
    shown = opened("pack").sole
    assert_equal [ pack.token, "regular", "standard", "/fr/packs/#{pack.token}" ], %w[data-token data-kind data-card-back data-url].map { shown[it] }
    cards = opened("card")
    assert_equal %w[tin-soldier green-hills blue-depths portal golden-crown], cards.map { it["data-slug"] }
    assert_equal %w[0 1 2 3 4], cards.map { it["data-index"] }
    assert_equal "Soldat de plomb", cards.first["data-title"]
    assert_equal [ "1" ] * 5, cards.map { it["data-season"] }
    faces = opened("face")
    assert_equal 15, faces.size
    assert_equal %w[s m xl], faces.first(3).map { it["data-size"] }
    assert_equal 1, Nokogiri::HTML5.fragment(faces.first.inner_html).css(".card.card--s").size
    rows = Game::PackSetTiers.call(pack)
    refute_empty rows
    assert_equal rows.size, opened("setTier").size
    opened("setTier").zip(rows).each do |shown_row, row|
      expected = [ row.kind, row.key, I18n.with_locale(:fr) { SetLabel.for(row) }, row.tier, row.required, row.held, row.total, library_set_path(locale: :fr, kind: row.kind, key: row.key) ]
      assert_equal expected.map(&:to_s), %w[kind key name tier required held total url].map { shown_row["data-#{it}"] }
      refute_empty row.thresholds
      assert_equal row.thresholds.map { |tier, required| "#{tier}:#{required}" }.join(" "), shown_row["data-thresholds"]
    end
    assert_equal "1", bank_data("available")
    assert_empty id_attributes
    assert_select ".booster__fallback form[action='/fr/packs']"
  end

  test "a pack shown again after a new season is published keeps each card's own season" do
    pack = create_pack(@player, cards: fixture_tier_ids, opened_at: 1.minute.ago)
    published_season!(number: 2)
    sign_in(@player)

    get booster_path(locale: :en, pack: pack.token)

    assert_response :success
    assert_equal "2", value("season")
    assert_equal [ "1" ] * 5, opened("card").map { it["data-season"] }
  end

  test "another player's pack, one not opened or an unknown token shows the canister as without one" do
    foreign = create_pack(accounts_players(:moderator), cards: fixture_tier_ids, opened_at: 1.minute.ago)
    sealed = create_pack(@player, available_at: 1.hour.ago)
    sign_in(@player)

    [ foreign.token, sealed.token, "nope", "" ].each do |token|
      get booster_path(locale: :en, pack: token)

      assert_response :success, token
      assert_empty opened("pack"), token
      assert_empty opened("card"), token
      assert_equal "1", bank_data("available"), token
    end
    get booster_path(locale: :en, pack: [ foreign.token ])
    assert_empty opened("pack")
  end

  test "with no standard pack the screen opens on the special reserve and names its origin" do
    create_pack(@player, kind: :bonus, available_at: 1.hour.ago)
    sign_in(@player)

    get booster_path(locale: :en)

    assert_equal "special", value("reserve")
    assert_equal "bonus", bank_data("next-special-kind")
    assert_select "#{ROOT} [role=tab][aria-selected=true]", text: /SPECIAL · 1/
    assert_select "#{ROOT} [role=tab][data-reserve=standard][disabled]", text: /No standard capsule yet/
    assert_select "#{ROOT} .booster__origin:not([hidden])", "DAILY CAPSULE"
  end

  test "with only special capsules the no-JS fallback opens the special reserve" do
    create_pack(@player, kind: :bonus, available_at: 1.hour.ago)
    sign_in(@player)

    get booster_path(locale: :en)

    assert_select ".booster__fallback form[action=?] button", "/en/packs?reserve=special", text: "Open the capsule"
  end

  test "with both kinds the screen opens on standard unless the special reserve is asked for" do
    create_pack(@player, available_at: 1.hour.ago)
    create_pack(@player, kind: :reward, available_at: 1.hour.ago)
    sign_in(@player)

    get booster_path(locale: :en)
    assert_equal "standard", value("reserve")
    assert_select "#{ROOT} [role=tab]:not([disabled])", 2

    get booster_path(locale: :en, reserve: "special")
    assert_equal "special", value("reserve")
    assert_select "#{ROOT} .booster__origin:not([hidden])", "QUOTA CAPSULE"

    get booster_path(locale: :en, reserve: "nonsense")
    assert_equal "standard", value("reserve")
  end

  %i[daily_mission weekly_mission].each do |kind|
    test "a #{kind.to_s.humanize(capitalize: false)} capsule shows as a mission capsule, on its label and in the origin's name, in both languages" do
      create_pack(@player, kind:, available_at: 1.hour.ago)
      sign_in(@player)

      { fr: "CAPSULE DE MISSION", en: "MISSION CAPSULE" }.each do |locale, name|
        get booster_path(locale:, reserve: "special")

        assert_select "#{ROOT}[data-origin=mission]"
        assert_select "#{ROOT} .booster__origin:not([hidden])", name
        assert_select "#{ROOT} .booster-canister__kind--mission", name
      end
    end
  end

  test "a referral capsule is named on the capsule screen, in both languages" do
    create_pack(@player, kind: :referral, available_at: 1.hour.ago)
    sign_in(@player)

    { fr: "CAPSULE DE PARRAINAGE", en: "REFERRAL CAPSULE" }.each do |locale, name|
      get booster_path(locale:, reserve: "special")

      assert_select "#{ROOT}[data-origin=referral]"
      assert_select "#{ROOT} .booster__origin:not([hidden])", name
      assert_select "#{ROOT} .booster-canister__kind--referral", name
    end
  end

  test "asking for the special reserve while it is empty falls back to standard" do
    create_pack(@player, available_at: 1.hour.ago)
    sign_in(@player)

    get booster_path(locale: :en, reserve: "special")

    assert_equal "standard", value("reserve")
    assert_select "#{ROOT} [role=tab][data-reserve=special][disabled]", text: /No special capsule yet/
  end

  # --- The capsule each reserve holds ------------------------------

  test "the screen and its JSON carry the held capsule of each reserve from one partial: the equipped back, the cards with their faces, the counts now" do
    travel_to Time.utc(2026, 10, 6, 14, 22)
    common, portal = %i[common_card_one portal_one].map { catalog_card_seasons(it).id }
    hold(@player, portal, 2)
    unlock_card_back!(@player, "set-theme-rpg")
    wear_card_back!(@player, "set-theme-rpg")
    standard = create_pack(@player, cards: [ common, portal, common, portal, portal ], available_at: 2.minutes.ago)
    create_pack(@player, available_at: 1.minute.ago)
    special = create_pack(@player, kind: :bonus, cards: fixture_tier_ids.last(3))
    open_market!(first_opened_at: 1.day.ago)
    sign_in(@player)

    assert_no_difference -> { unopened_pack_count(@player) } do
      get booster_path(locale: :en)
    end

    assert_response :success
    held = held_templates
    assert_equal %w[standard special], held.keys
    assert_equal [ standard.token, special.token ], held.values.map { it["data-token"] }
    assert_equal %w[regular bonus], held.values.map { it["data-kind"] }
    assert_equal "/en/packs/#{standard.token}/reveal", held["standard"]["data-reveal-url"]
    assert_equal "/en/packs/#{standard.token}", held["standard"]["data-url"]
    assert_equal [ "set-theme-rpg" ] * 2, held.values.map { it["data-card-back"] }
    assert_equal [ true ] * 2, held.values.map { it["data-card-back-s"].present? && it["data-card-back-xl"].present? }
    cards = held_parts(held["standard"], "card")
    assert_equal %w[tin-soldier portal tin-soldier portal portal], cards.map { it["data-slug"] }
    assert_equal %w[true false false false false], cards.map { it["data-first-copy"] }
    assert_equal [ nil ] * 5, cards.map { it["data-goals"].presence }
    assert_equal (0..4).to_a.flat_map { [ it.to_s ] * 3 }, held_parts(held["standard"], "face").map { it["data-index"] }
    assert_equal %w[s m xl] * 5, held_parts(held["standard"], "face").map { it["data-size"] }
    assert_equal 1, Nokogiri::HTML5.fragment(held_parts(held["standard"], "face")[1].inner_html).css(".card.card--m.card--booster").size
    counts = Game::HeldGames.by_rarity(@player).transform_keys { Catalog::Rarity::TIERS.fetch(it).to_s }
    assert_equal 1, counts.values.sum
    held.each_value do |template|
      assert_equal counts, Catalog::Rarity::TIERS.values.to_h { [ it.to_s, template["data-tier-count-#{it}"].to_i ] }.select { |tier, _| counts.key?(tier) }
    end
    assert_empty id_attributes
    assert_html_fixture "booster_page", ROOT

    get booster_path(locale: :en, format: :json)
    assert_equal held.values.map { Nokogiri::HTML5.fragment(it.to_html).to_html }, response.parsed_body["held"].values.map { Nokogiri::HTML5.fragment(it).to_html }
    assert_html_fixture "booster_held", "template[data-booster-target=held]", html: response.parsed_body.dig("held", "standard")
  end

  test "a capsule of the next standard pack is captured for the browser tests" do
    travel_to Time.utc(2026, 10, 6, 14, 22)
    create_pack(@player, cards: [ catalog_card_seasons(:uncommon_card_one).id ] * 5, available_at: 2.minutes.ago)
    sign_in(@player)

    get booster_path(locale: :en, format: :json)

    assert_html_fixture "booster_held_uncommons", "template[data-booster-target=held]", html: response.parsed_body.dig("held", "standard")
  end

  test "an empty reserve with a booster on its way is captured for the browser tests" do
    travel_to Time.utc(2026, 10, 6, 14, 22)
    create_pack(@player, available_at: 5.seconds.from_now)
    sign_in(@player)

    get booster_path(locale: :en)

    assert_select "#{ROOT} template[data-booster-target=bank][data-available='0'][data-next-available-at]"
    assert_html_fixture "booster_page_waiting", ROOT
  end

  test "an empty reserve or a capsule of an earlier season holds nothing" do
    create_pack(@player, available_at: 1.hour.from_now)
    sign_in(@player)

    get booster_path(locale: :en)
    assert_empty held_templates

    create_pack(@player)
    publish_sets_draft
    reset_draw_pool!
    get booster_path(locale: :en, format: :json)
    assert_equal({ "standard" => nil, "special" => nil }, response.parsed_body["held"])
  end

  test "the held capsule carries what its opening answers for the same cards" do
    create_pack(@player, cards: fixture_tier_ids, available_at: 2.minutes.ago)
    create_pack(@player)
    sign_in(@player)
    get booster_path(locale: :en, format: :json)
    held = Nokogiri::HTML5.fragment(response.parsed_body.dig("held", "standard")).at_css("template")

    post packs_path(locale: :en), params: { pack: held["data-token"] },
      headers: { "Accept" => "application/json", "Idempotency-Key" => "3c1f9a2e-7d4b-4c8a-b5e6-0f2d9e8a1b7c" }

    assert_response :ok
    answer = response.parsed_body
    cards = Nokogiri::HTML5.fragment(held.inner_html).css("template[data-part=card]")
    faces = Nokogiri::HTML5.fragment(held.inner_html).css("template[data-part=face]")
    assert_equal answer["cards"].map { it.values_at("slug", "title", "tier", "label") }, cards.map { |card| %w[slug title tier label].map { card["data-#{it}"] } }
    assert_equal answer["cards"].flat_map { it["faces"].values }.map { Nokogiri::HTML5.fragment(it).to_html }, faces.map { Nokogiri::HTML5.fragment(it.inner_html).to_html }
    assert_equal answer["tierCountsBefore"].transform_values(&:to_s), Catalog::Rarity::TIERS.values.to_h { [ it.to_s, held["data-tier-count-#{it}"] ] }
  end
end
