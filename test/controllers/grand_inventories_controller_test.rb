require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../support/supporters"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/discoveries"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/set_tiers"

# La Confrérie, open without an account: the fixture season's five
# cards, each first found by the banned player long ago.
class GrandInventoriesControllerTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include GameSets
  include SteamSignIn
  include Supporters
  include CatalogSets
  include Discoveries
  include Friendships
  include SetTiers

  STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    @player = accounts_players(:player)
    @player.update!(persona_name: "Hugo")
  end

  def pioneer(card_season, player, at: Time.current)
    game_first_discoveries(card_season).update!(player_id: player.id, discovered_at: at)
  end

  def slot_labels = css_select("#collection-slots .card-link").map { it["aria-label"] }

  test "a visitor reads the whole screen: the count, the rarities, the Sets and Pioneers tiles, every card under its pioneer" do
    get grand_inventory_path(locale: :en)

    assert_response :success
    assert_select "h1.visually-hidden", "The Brotherhood"
    assert_select ".brotherhood-week .brotherhood-week__figure", 5
    assert_select "nav.tabs .tabs__tab--current[aria-current=page]", "Inventory"
    assert_select "[role=group][aria-label='Great Inventory seasons'] button[aria-pressed=true]", "All seasons"
    assert_select "[role=group] button[aria-pressed=false]", "Current season"
    assert_select "[role=group] button[aria-pressed=false][name=seasons][value=week]", "This week"
    assert_select ".grand-inventory__found", "5"
    assert_select ".grand-inventory__gauge[role=img][aria-label=?]", "5 cards discovered of 5"
    assert_select "a.grand-inventory__rarity--epic[aria-label=?][href=?][data-turbo-frame=grand-inventory][data-turbo-action=advance]",
      "Epic: 1 discovered of 1, see these cards", grand_inventory_path(locale: :en, rarity: [ "epic" ])
    assert_select ".grand-inventory__tiles > a.grand-inventory__sets-tile[href=?]", grand_inventory_sets_path(locale: :en) do
      assert_select "h2", "Sets"
      assert_select ".grand-inventory__tile-arrow.chevron-icon"
      assert_select ".grand-inventory__tile-figure .visually-hidden", "1 set fully discovered of 1"
      assert_select ".grand-inventory__set-module", 1 do
        assert_select ".grand-inventory__module-name", "Valve"
        assert_select ".grand-inventory__module-done", "Discovered"
      end
    end
    assert_select ".grand-inventory__tiles > a.grand-inventory__pioneers-tile[href=?]", pioneer_ranking_path(locale: :en, period: "season") do
      assert_select "h2", "Pioneers"
      assert_select ".grand-inventory__tile-kicker", "Discoveries"
      assert_select ".grand-inventory__tile-empty", "No discovery yet."
    end
    assert_select ".grand-inventory__tile a, .grand-inventory__tile button", false
    assert_equal 5, slot_labels.size
    assert_includes slot_labels, "Portal, Valve, 2007, Epic, discovered by anonymous"
    assert_select ".grand-inventory-slot__pioneer", text: "anonymous", count: 5
    assert_select ".grand-inventory-slot__badge", false
    assert_select "input[name='state[]'][value=mine]", false
    assert_select "input[name='state[]'][value=missing]"
    assert_select ".grand-inventory__pace, nav.grand-inventory__switch", false
  end

  test "a player's own discoveries read Vous and carry the VOUS badge, first in the grid; MES DÉCOUVERTES keeps them" do
    pioneer(:rare_card_one, @player)
    wear_post(@player)
    sign_in(@player)

    get grand_inventory_path(locale: :en)

    assert_equal "Blue Depths, 2014, Rare, discovered by you", slot_labels.first
    assert_select "#collection-slots li:first-child .grand-inventory-slot__badge", "YOU"
    assert_select "#collection-slots li:first-child .grand-inventory-slot__pioneer", "You"
    assert_select ".grand-inventory__pioneers-tile li.grand-inventory__pioneer-row.grand-inventory__pioneer-row--1.grand-inventory__pioneer-row--mine" do
      assert_select ".grand-inventory__pioneer-rank", "1"
      assert_select ".grand-inventory__pioneer-name .player-name", "Hugo"
      assert_select ".grand-inventory__pioneer-you", "You"
      assert_select ".grand-inventory__pioneer-post", ACTIVE_TITLE_TEXT
      assert_select ".grand-inventory__pioneer-count .visually-hidden", "1 discovery"
    end

    get grand_inventory_path(locale: :en, state: %w[mine])
    assert_equal [ "Blue Depths, 2014, Rare, discovered by you" ], slot_labels
  end

  test "SAISON EN COURS is kept in the address; a card nobody found is a card to discover, listed after the found ones" do
    game_first_discoveries(:legendary_card_one).destroy!

    get grand_inventory_path(locale: :en, seasons: "current")

    assert_select "[role=group] button[aria-pressed=true]", "Current season"
    assert_select ".grand-inventory__found", "4"
    assert_select "[data-grand-inventory-status]", "Current season: 4 cards discovered of 5"
    assert_equal "Golden Crown, 1998, Legendary, to discover", slot_labels.last
    assert_select "#collection-slots li:last-child .card--not-owned"
    assert_select "#collection-slots li:last-child .grand-inventory-slot__pioneer", "To discover"
    assert_select "input[type=hidden][name=seasons][value=current]"
    assert_select "a.grand-inventory__pioneers-tile[href=?]", pioneer_ranking_path(locale: :en, period: "season", seasons: "current")
    assert_select "a.grand-inventory__sets-tile[href=?]", grand_inventory_sets_path(locale: :en, seasons: "current")

    get grand_inventory_path(locale: :en, seasons: "current", state: %w[missing])
    assert_equal [ "Golden Crown, 1998, Legendary, to discover" ], slot_labels
  end

  test "with nothing discovered, the count reads 0, the Sets tile 0 of 1 and the Pioneers tile its empty line, still a link" do
    forget_discoveries!

    get grand_inventory_path(locale: :fr)

    assert_select ".grand-inventory__found", "0"
    assert_select "a.grand-inventory__sets-tile .grand-inventory__tile-figure .visually-hidden", "0 set entièrement découvert sur 1"
    assert_select "a.grand-inventory__sets-tile .grand-inventory__module-done", false
    assert_select "a.grand-inventory__pioneers-tile .grand-inventory__tile-empty", "Aucune découverte pour l'instant."
    assert_select "#collection-slots .card--not-owned", 5
  end

  test "a pioneer is named in plain text in the tile, even for a friend who may open their profile" do
    @player.update!(visibility: :friends_only)
    pioneer(:portal_one, @player)
    friend = accounts_players(:moderator)
    make_friends(@player, friend)
    sign_in(friend)

    get grand_inventory_path(locale: :en)

    assert_select "a.grand-inventory__pioneers-tile .grand-inventory__pioneer-name span.player-name", "Hugo"
    assert_select ".grand-inventory__pioneer-you", false
  end

  test "an old address with a view renders the tab as ever, the view ignored" do
    get grand_inventory_path(locale: :en, view: "pioneers")

    assert_response :success
    assert_select ".grand-inventory__tiles > a", 2
    assert_select "#collection-slots"
    assert_select "[name=view]", false
  end

  test "this week counts the cards first discovered since Monday midnight UTC, and its Pioneers tile leads to the week's ranking" do
    now = Time.utc(2031, 1, 15, 12)
    travel_to now
    pioneer(:portal_one, @player, at: now - 1.hour)
    pioneer(:common_card_one, @player, at: now.beginning_of_week(:monday))
    pioneer(:rare_card_one, @player, at: now - 1.week)

    get grand_inventory_path(locale: :en, seasons: "week")

    assert_select "[role=group] button[aria-pressed=true]", "This week"
    assert_select ".grand-inventory__found", "2"
    assert_select "[data-grand-inventory-status]", "This week: 2 cards discovered of 5"
    assert_select "a.grand-inventory__rarity--rare[aria-label=?]", "Rare: 0 discovered of 1, see these cards"
    assert_equal 2, css_select("#collection-slots .grand-inventory-slot:not(.grand-inventory-slot--missing)").size
    assert_select "a.grand-inventory__pioneers-tile[href=?]", pioneer_ranking_path(locale: :en) do
      assert_select ".grand-inventory__pioneer-count [aria-hidden=true]", "2"
    end
    assert_select "a.grand-inventory__sets-tile[href=?]", grand_inventory_sets_path(locale: :en, seasons: "week")
    assert_select "input[type=hidden][name=seasons][value=week]"

    get grand_inventory_sets_path(locale: :en, seasons: "week")

    assert_select "form#grand-inventory-sets-scopes[data-turbo-frame=grand-inventory-sets][data-turbo-action=advance] button[aria-pressed=true]", "This week"
    assert_select "form[role=search][data-turbo-frame=grand-inventory-sets-results] input[type=hidden][name=seasons][value=week]"
    assert_select ".grand-inventory-sets__panel a.grand-inventory-sets__module[href=?]", brotherhood_set_path(locale: :en, kind: "studio", key: "valve")
  end

  def wear_archives_post(player, grade:, sets:)
    wear_post(player, service: "archives", grade:)
    complete_sets(player, sets, first: 900_000 + 100 * set_tier_count, reached_at: 1.day.ago)
  end

  test "the Org chart tab shows a graded player their post, season figure, share and race place, and marks their row in the column" do
    leader = accounts_players(:administrator)
    wear_archives_post(leader, grade: 3, sets: 5)
    wear_archives_post(@player, grade: 3, sets: 2)
    sign_in(@player)

    get grand_inventory_path(locale: :fr, tab: "chart")

    assert_select ".brotherhood-week"
    assert_select "nav.tabs .tabs__tab--current[aria-current=page]", "Organigramme"
    assert_select "nav.tabs a.tabs__tab[href=?]", grand_inventory_path(locale: :fr), "Inventaire"
    assert_select "#collection-slots", false
    assert_select ".org-place__title", "Archiviste"
    assert_select ".org-place__service", "Service des Archives"
    assert_equal [ "2", "29\u202F%", "2e" ], css_select(".org-place__value").map { it.text.strip }
    assert_select ".org-place__label", "à 3 sets complétés du 1er"
    assert_select ".org-place__label", "des Archives cette saison"
    assert_select "a.org-place[href=?][aria-label=?] .org-place__kicker svg", me_path(locale: :fr, anchor: "own-metrics-heading"), "Votre poste, Archiviste : voir mes indicateurs"
    assert_select "a.org-place a", false
    assert_select ".org-committee .org-seat--vacant", 5
    assert_select ".org-service__total, .org-service__posted, .org-chart__counts", false
    assert_select "a.org-member.org-member--me[href=?]", brother_services_path(locale: :fr, token: @player.token) do
      assert_select ".org-member__name", "Vous"
      assert_select ".org-member__figure", "2"
    end
    assert_select "a.org-member[href=?][data-bottom-sheet-opens=service-star-sheet]", brother_services_path(locale: :fr, token: leader.token)
    assert_select "#service-star-sheet"
  end

  test "a visitor reads the chart with no place: a private member is named Membre discret without a link, a seat holder sits in the Committee" do
    holder = accounts_players(:administrator)
    wear_archives_post(holder, grade: 3, sets: 4)
    seat!("archives", 1, holder)
    @player.update!(visibility: :private)
    wear_archives_post(@player, grade: 2, sets: 1)
    shown = accounts_players(:moderator)
    wear_archives_post(shown, grade: 2, sets: 3)

    get grand_inventory_path(locale: :fr, tab: "chart")

    assert_select ".org-place", false
    assert_select "a.org-seat[href=?]", brother_services_path(locale: :fr, token: holder.token), text: /Direction des Archives/
    assert_select ".org-committee .org-seat--vacant", 4
    assert_select "a.org-member", 1
    assert_select "a.org-member[href=?]", brother_services_path(locale: :fr, token: shown.token)
    assert_select "span.org-member .org-member__name", "Membre discret"
    assert_select "span.org-member .org-member__figure", "1"
    assert_select ".org-unposted__heading", "Sans poste · 0 membre"
  end

  test "a grade 3 player in a service where nobody has counted anything reads that the seat is open" do
    wear_post(@player, service: "archives", grade: 3)
    sign_in(@player)

    get grand_inventory_path(locale: :fr, tab: "chart")

    assert_select ".org-place__label", "personne en course : le siège est à prendre"
    assert_select ".org-place__value", "—"
  end

  test "a tab reloads only the tabs' frame, below the week header, and advances the address; the Org chart brings its star sheet" do
    travel_to Time.utc(2026, 6, 1, 12)
    get grand_inventory_path(locale: :en)

    assert_select "section.grand-inventory > .brotherhood-week"
    assert_select "section.grand-inventory > turbo-frame#brotherhood-tab[target=_top]" do
      assert_select "nav.tabs a.tabs__tab[href=?][data-turbo-frame=brotherhood-tab][data-turbo-action=advance]", grand_inventory_path(locale: :en, tab: "chart")
      assert_select ".tabs__panel turbo-frame#grand-inventory"
    end

    get grand_inventory_path(locale: :en, tab: "chart")

    assert_select "turbo-frame#brotherhood-tab[data-controller=frame-focus]" do
      assert_select "nav.tabs a.tabs__tab[href=?][data-turbo-frame=brotherhood-tab][data-turbo-action=advance]", grand_inventory_path(locale: :en)
      assert_select "nav.tabs span.tabs__tab--current[aria-current=page][tabindex='-1']", "Org chart"
      assert_select "dialog#service-star-sheet"
    end
    assert_html_fixture "brotherhood_tab_chart", "turbo-frame#brotherhood-tab"
  end

  test "an unknown tab is the Inventory" do
    get grand_inventory_path(locale: :fr, tab: "nope")

    assert_select "nav.tabs .tabs__tab--current", "Inventaire"
    assert_select "nav.tabs a.tabs__tab[href=?]", grand_inventory_path(locale: :fr, tab: "chart"), "Organigramme"
    assert_select "#collection-slots"
  end

  test "a card opened from the grid walks the grid and comes back to La Confrérie" do
    pioneer(:rare_card_one, @player)
    context = { seasons: "current" }
    detail = ->(name) { card_season_path(locale: :en, slug: catalog_cards(name).slug, number: 1, inventory: context) }

    get detail.(:rare_card)

    back = css_select(".top-bar__phone-back").sole
    assert_equal [ grand_inventory_path(locale: :en, seasons: "current"), "The Brotherhood" ], [ back["href"], back.text.squish ]
    assert_select "a[href=?]", detail.(:common_card)
  end

  test "the header counts the week since Monday midnight UTC against the same span of last week" do
    now = Time.utc(2031, 1, 15, 12)
    travel_to now
    pioneer(:portal_one, @player, at: now - 1.hour)
    pioneer(:common_card_one, @player, at: now.beginning_of_week(:monday))
    pioneer(:rare_card_one, @player, at: now - 1.week - 1.hour)

    get grand_inventory_path(locale: :fr)

    assert_select "title", "La Confrérie · Gameble"
    assert_select "p.top-bar__title", "La Confrérie"
    assert_select "#brotherhood-week-heading", "La Confrérie cette semaine – semaine 3"
    assert_select ".brotherhood-week__figure:nth-child(2)" do
      assert_select "dt", "cartes découvertes"
      assert_select ".brotherhood-week__count", /\A2\b/
      assert_select ".brotherhood-week__trend--up [aria-hidden=true]", "▲ +100 %"
      assert_select ".brotherhood-week__trend--up .visually-hidden", "en hausse de 100 % par rapport à la semaine passée"
      assert_select ".brotherhood-week__sub", "1 aujourd'hui"
    end
  end

  test "complete sets list the latest completed first, the others the fewest missing first, then the larger share" do
    _season, cards = published_cards(6)
    { "alpha" => cards[0, 2], "beta" => cards[2, 4], "gamma" => cards, "delta" => cards[2, 2], "epsilon" => [ cards[4] ] }
      .each { |key, members| insert_set(members, {}, key:, season: Catalog::PublishedSeason.call) }
    { 0 => 5.hours, 2 => 4.hours, 3 => 3.hours, 4 => 1.hour }.each do |index, age|
      discover!(@player, cards[index], age.ago)
    end

    get grand_inventory_sets_path(locale: :en)

    assert_equal %w[epsilon delta], set_keys("#grand-inventory-complete-sets a.grand-inventory-sets__module")
    assert_equal %w[beta alpha gamma], set_keys("#grand-inventory-closest-sets a.grand-inventory-sets__module")

    get grand_inventory_path(locale: :en)

    assert_select ".grand-inventory__set-module", 4
  end

  test "the next page of the grid answers as a Turbo Stream: its cards keep the scope, then the status line and the pages" do
    published_cards(61)

    get grand_inventory_path(locale: :en, seasons: "current", page: 2), headers: STREAM

    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
    links = css_select("turbo-stream[action=append][target=collection-slots] template li a.card-link")
    assert_equal 1, links.size
    assert_includes links.sole["href"], { inventory: { seasons: "current" } }.to_query
    assert_equal "Page 2 loaded", css_select("turbo-stream[action=update][target=collection-results-status] template").sole.text
    assert_select "turbo-stream[action=replace][target=collection-pages] template nav#collection-pages [aria-current=page]", /2/
  end

  test "a card past the first page of the grid goes back to its page" do
    season, cards = published_cards(61)
    last = Catalog::CardSeasonFacts.call.where(id: cards).order(:number, :id).last

    get card_season_path(locale: :en, slug: last.card.slug, number: season.number, inventory: { seasons: "current" })

    assert_equal grand_inventory_path(locale: :en, seasons: "current", page: 2), css_select(".top-bar__phone-back").sole["href"]
  end

  test "a supporter pioneer carries the VIP badge after their name, in the Pioneers tile and under their cards" do
    grant_supporter(@player)
    pioneer(:portal_one, @player)
    pioneer(:rare_card_one, accounts_players(:moderator).tap { it.update!(persona_name: "Sam") }, at: 1.day.ago)

    assert_queries_match(/supporter_at/, count: 1) { get grand_inventory_path(locale: :en) }

    assert_select ".grand-inventory__pioneers-tile .player-name-group .player-name + .supporter-badge--compact", "VIP"
    assert_select ".grand-inventory-slot__pioneer .supporter-badge", 1
    assert_select ".grand-inventory-slot__pioneer", text: /Sam/ do |pioneer|
      assert_select pioneer, ".supporter-badge", 0
    end

    get grand_inventory_path(locale: :en, page: 1), headers: STREAM

    assert_select "turbo-stream[target=collection-slots] .grand-inventory-slot__pioneer .supporter-badge", 1
  end

  # 32 studios of a discovered card (complete) then 3 of a card to discover (closest), keyed studio-00 to studio-34.
  def insert_studios
    season, cards = published_cards(2)
    discover!(@player, cards[0], 1.hour.ago)
    35.times do |index|
      key = format("studio-%02d", index)
      insert_set([ cards[index < 32 ? 0 : 1] ], {}, kind: "studio", key:, params: { "studio" => key }, season:)
    end
  end

  def set_keys(selector) = css_select(selector).map { URI(it["href"]).path.split("/").last }

  test "the Sets tile counts every set and shows the first four; the sets page sends its first page and a link to the next" do
    insert_studios

    get grand_inventory_path(locale: :en, seasons: "current")

    assert_select "a.grand-inventory__sets-tile .grand-inventory__tile-figure .visually-hidden", "32 sets fully discovered of 35"
    assert_equal %w[studio-00 studio-01 studio-02 studio-03], css_select(".grand-inventory__set-module .grand-inventory__module-name").map(&:text)

    get grand_inventory_sets_path(locale: :en, seasons: "current", page: 2)

    assert_response :success
    assert_select "h1", "The Brotherhood's sets"
    assert_select "p.top-bar__title", "The Brotherhood's sets"
    assert_select "turbo-frame#grand-inventory-sets[data-controller=frame-focus] #grand-inventory-sets-scopes[role=group] button[aria-pressed=true]", "Current season"
    assert_equal [ "Complete sets", "Closest" ], css_select(".grand-inventory-sets__panel .grand-inventory__tile-title").map(&:text)
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-figure .visually-hidden", "32 sets fully discovered of 35"
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-figure .visually-hidden", "3 sets in progress"
    assert_equal (0...30).map { format("studio-%02d", it) }, set_keys("#grand-inventory-complete-sets a.grand-inventory-sets__module")
    assert_select "#grand-inventory-complete-sets .grand-inventory-sets__module", 30 do |modules|
      assert modules.all? { it.at_css(".grand-inventory__module-done") && it.at_css(".chevron-icon") && it.at_css("progress.set-row__bar") }
    end
    assert_select "#grand-inventory-closest-sets > *", 0
    assert_select "[data-controller=next-page] #grand-inventory-sets-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]",
      grand_inventory_sets_path(locale: :en, seasons: "current", page: 2), "Load more"
  end

  test "the next page of the sets list answers as a Turbo Stream: its rows appended in the scope, then the link removed" do
    insert_studios

    get grand_inventory_sets_path(locale: :en, seasons: "current", page: 2), headers: STREAM

    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
    complete = "turbo-stream[action=append][target=grand-inventory-complete-sets] template a.grand-inventory-sets__module"
    closest = "turbo-stream[action=append][target=grand-inventory-closest-sets] template a.grand-inventory-sets__module"
    assert_equal %w[studio-30 studio-31], set_keys(complete)
    assert_equal %w[studio-32 studio-33 studio-34], set_keys(closest)
    assert css_select("#{complete}, #{closest}").all? { it["href"].include?("seasons=current") }
    assert_select "turbo-stream[action=replace][target=grand-inventory-sets-pages] template nav#grand-inventory-sets-pages[hidden]"
    assert_select "a[rel=next]", false
  end

  test "a sets page past the end answers the last page, one that is not a number the first" do
    insert_studios

    get grand_inventory_sets_path(locale: :en, page: 99), headers: STREAM
    assert_equal 5, set_keys("turbo-stream[action=append] template a").size

    get grand_inventory_sets_path(locale: :en, page: "x"), headers: STREAM
    assert_equal 30, set_keys("turbo-stream[action=append] template a").size
    assert_select "turbo-stream[target=grand-inventory-sets-pages] template a[rel=next][href=?]", grand_inventory_sets_path(locale: :en, page: 2)
  end

  test "a search keeps the sets whose name holds it and counts only them; the scope switch and the next page keep it" do
    insert_studios

    get grand_inventory_sets_path(locale: :en, seasons: "current", q: "studio-3")

    assert_equal %w[studio-30 studio-31], set_keys("#grand-inventory-complete-sets a")
    assert_equal %w[studio-32 studio-33 studio-34], set_keys("#grand-inventory-closest-sets a")
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-figure .visually-hidden", "2 sets fully discovered of 5"
    assert_select "input#grand-inventory-sets-search[name=q][value=studio-3][maxlength=?]", SetSearch::MAX_QUERY.to_s
    assert_select "turbo-frame#grand-inventory-sets-results input[type=hidden][name=q][value=studio-3][form=grand-inventory-sets-scopes]"
    assert_select "a.filters__clear[data-turbo-frame=grand-inventory-sets]:not([hidden])[href=?]", grand_inventory_sets_path(locale: :en, seasons: "current")
    assert_select "a[rel=next]", false

    get grand_inventory_sets_path(locale: :en, q: "studio"), headers: STREAM

    assert_select "turbo-stream[target=grand-inventory-sets-pages] template a[rel=next][href=?]", grand_inventory_sets_path(locale: :en, q: "studio", page: 2)
  end

  test "a search ignores case and accents; one that matches nothing, like a season with no set, still draws both sections at 0 and one line" do
    season, cards = published_cards(1)

    get grand_inventory_sets_path(locale: :en)

    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-title", 2
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-empty", "No set this season."
    assert_select "a.filters__clear[hidden]"

    discover!(@player, cards[0], 1.hour.ago)
    insert_set([ cards[0] ], {}, kind: "studio", key: "montreal", params: { "studio" => "Ubisoft Montréal" }, season:)

    get grand_inventory_sets_path(locale: :en, q: "MONTREAL")

    assert_equal %w[montreal], set_keys("#grand-inventory-complete-sets a")
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-empty", false

    get grand_inventory_sets_path(locale: :en, q: "x" * (SetSearch::MAX_QUERY + 20))

    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-title", 2
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-figure .visually-hidden", "0 sets fully discovered of 0"
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-figure .visually-hidden", "0 sets in progress"
    assert_select ".grand-inventory-sets__panel .grand-inventory__tile-empty", "No set matches this search."
    assert_select "input#grand-inventory-sets-search[value=?]", "x" * SetSearch::MAX_QUERY
    assert_select "a.grand-inventory-sets__module", false
  end
end
