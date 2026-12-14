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

  test "a visitor reads the whole screen: the count, the rarities, the pace, the sets, every card under its pioneer, and the way to sign in" do
    get grand_inventory_path(locale: :en)

    assert_response :success
    assert_select "h1.visually-hidden", "The Brotherhood"
    assert_select ".brotherhood-week .brotherhood-week__figure", 5
    assert_select "nav.tabs .tabs__tab--current[aria-current=page]", "Inventory"
    assert_select "[role=group][aria-label='Great Inventory seasons'] button[aria-pressed=true]", "All seasons"
    assert_select "[role=group] button[aria-pressed=false]", "Current season"
    assert_select ".grand-inventory__found", "5"
    assert_select ".grand-inventory__gauge[role=img][aria-label=?]", "5 cards discovered of 5"
    assert_select "a.grand-inventory__rarity--epic[aria-label=?][href=?]", "Epic: 1 discovered of 1, see these cards",
      grand_inventory_path(locale: :en, rarity: [ "epic" ], anchor: "grand-inventory-cards")
    assert_select ".grand-inventory__pace", /The Brotherhood has discovered everything\./
    assert_select ".grand-inventory__label", /Fully discovered · 1|1 set fully discovered/
    assert_select "a.grand-inventory__set-row[href=?]", brotherhood_set_path(locale: :en, kind: "studio", key: "valve"), minimum: 1
    assert_select ".grand-inventory__set-done", "Discovered"
    assert_equal 5, slot_labels.size
    assert_includes slot_labels, "Portal, Valve, 2007, Epic, discovered by anonymous"
    assert_select ".grand-inventory-slot__pioneer", text: "anonymous", count: 5
    assert_select ".grand-inventory-slot__badge", false
    assert_select "input[name='state[]'][value=mine]", false
    assert_select "input[name='state[]'][value=missing]"
    assert_select ".pioneer-boards__visitor", count: 1, text: /Join the Brotherhood to discover the missing cards\./
    assert_select "nav.grand-inventory__switch a.segmented__option[aria-current=true]", "Cards"
  end

  test "a player's own discoveries read Vous and carry the VOUS badge, first in the grid; MES DÉCOUVERTES keeps them" do
    pioneer(:rare_card_one, @player)
    sign_in(@player)

    get grand_inventory_path(locale: :en)

    assert_equal "Blue Depths, 2014, Rare, discovered by you", slot_labels.first
    assert_select "#collection-slots li:first-child .grand-inventory-slot__badge", "YOU"
    assert_select "#collection-slots li:first-child .grand-inventory-slot__pioneer", "You"
    assert_select ".pioneer-boards__visitor", false
    assert_select ".grand-inventory__pace a", "Blue Depths"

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

    get grand_inventory_path(locale: :en, seasons: "current", state: %w[missing])
    assert_equal [ "Golden Crown, 1998, Legendary, to discover" ], slot_labels
  end

  test "with nothing discovered, the count reads 0 and the pace line gives the empty line" do
    forget_discoveries!

    get grand_inventory_path(locale: :fr)

    assert_select ".grand-inventory__found", "0"
    assert_select ".grand-inventory__pace", "Aucune carte découverte pour l'instant."
    assert_select ".grand-inventory__label", "Aucun set entièrement découvert"
    assert_select "#collection-slots .card--not-owned", 5
  end

  test "a friends-only pioneer is named without a link for a visitor" do
    @player.update!(visibility: :friends_only)
    pioneer(:portal_one, @player)

    get grand_inventory_path(locale: :en)

    assert_select ".grand-inventory__pace .player-name", "Hugo"
    assert_select ".grand-inventory__pace a.player-name", false
  end

  test "a friends-only pioneer is linked for a signed-in friend" do
    @player.update!(visibility: :friends_only)
    pioneer(:portal_one, @player)
    friend = accounts_players(:moderator)
    make_friends(@player, friend)
    sign_in(friend)

    get grand_inventory_path(locale: :en)

    assert_select ".grand-inventory__pace a.player-name", "Hugo"
  end

  test "the phone view chosen is kept in the address and marked current in the switch" do
    get grand_inventory_path(locale: :en, view: "sets")

    assert_select "nav.grand-inventory__switch a.segmented__option[aria-current=true]", "Sets"
    assert_select "nav.grand-inventory__switch a.segmented__option[href=?][data-turbo-frame=grand-inventory][data-action='grand-inventory#tab']",
      grand_inventory_path(locale: :en), "Cards"
    assert_select ".grand-inventory__views--sets"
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
    assert_select ".org-place a[href=?]", me_path(locale: :fr, anchor: "own-metrics-heading"), text: /Mes indicateurs/
    assert_select ".org-committee .org-seat--vacant", 5
    assert_select ".org-service__total", text: /7\s+sets complétés cette saison/, count: 1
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
    assert_select ".org-chart__counts", "3 membres actifs · 3 en poste"
    assert_select ".org-unposted__heading", "Sans poste · 0 membre"
  end

  test "a grade 3 player in a service where nobody has counted anything reads that the seat is open" do
    wear_post(@player, service: "archives", grade: 3)
    sign_in(@player)

    get grand_inventory_path(locale: :fr, tab: "chart")

    assert_select ".org-place__label", "personne en course : le siège est à prendre"
    assert_select ".org-place__value", "—"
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

  test "the header counts the week since Monday midnight UTC against the same span of last week; the pace line keeps only the latest" do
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
    assert_select ".grand-inventory__pace", /Dernière.+Portal/
    assert_select ".grand-inventory__pace b", false
  end

  test "complete sets list the latest completed first, the others the fewest missing first, then the larger share" do
    _season, cards = published_cards(6)
    { "alpha" => cards[0, 2], "beta" => cards[2, 4], "gamma" => cards, "delta" => cards[2, 2], "epsilon" => [ cards[4] ] }
      .each { |key, members| insert_set(members, {}, key:, season: Catalog::PublishedSeason.call) }
    { 0 => 5.hours, 2 => 4.hours, 3 => 3.hours, 4 => 1.hour }.each do |index, age|
      discover!(@player, cards[index], age.ago)
    end

    get grand_inventory_path(locale: :en)

    keys = css_select(".grand-inventory__sets-preview a.grand-inventory__set-row").map { it["href"].split("/").last }
    assert_equal %w[epsilon delta beta alpha gamma], keys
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

  test "a supporter pioneer carries the VIP badge after their name, in the pace line and under their cards" do
    grant_supporter(@player)
    pioneer(:portal_one, @player)
    pioneer(:rare_card_one, accounts_players(:moderator).tap { it.update!(persona_name: "Sam") }, at: 1.day.ago)

    assert_queries_match(/supporter_at/, count: 1) { get grand_inventory_path(locale: :en, view: "pioneers") }

    assert_select ".grand-inventory__pace .player-name-group a.player-name + .supporter-badge--compact", "VIP"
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

  test "the full sets list sends its first page and a link to the next, while the preview and the complete count read every set" do
    insert_studios

    get grand_inventory_path(locale: :en, seasons: "current", page: 2)

    assert_select ".grand-inventory__label", "Fully discovered · 32"
    assert_equal %w[studio-00 studio-01 studio-32 studio-33 studio-34], set_keys(".grand-inventory__sets-preview a.grand-inventory__set-row")
    assert_equal (0...30).map { format("studio-%02d", it) }, set_keys("#grand-inventory-set-rows a.grand-inventory__set-row")
    assert_select "#grand-inventory-sets-all[hidden][data-controller=next-page]"
    assert_select "#grand-inventory-sets-pages[data-next-page-target=pages] a[rel=next][data-turbo-stream][href=?]",
      grand_inventory_sets_path(locale: :en, seasons: "current", page: 2), "Load more"
  end

  test "the next page of the sets list answers as a Turbo Stream: its rows appended in the scope, then the link removed" do
    insert_studios

    get grand_inventory_sets_path(locale: :en, seasons: "current", page: 2), headers: STREAM

    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
    rows = "turbo-stream[action=append][target=grand-inventory-set-rows] template a.grand-inventory__set-row"
    assert_equal %w[studio-30 studio-31 studio-32 studio-33 studio-34], set_keys(rows)
    assert css_select(rows).all? { it["href"].include?("seasons=current") }
    assert_select "turbo-stream[action=replace][target=grand-inventory-sets-pages] template nav#grand-inventory-sets-pages[hidden]"
    assert_select "a[rel=next]", false
  end

  test "a sets page past the end answers the last page, one that is not a number the first; the screen's address leads back to the sets tab" do
    insert_studios

    get grand_inventory_sets_path(locale: :en, page: 99), headers: STREAM
    assert_equal 5, set_keys("turbo-stream[target=grand-inventory-set-rows] template a").size

    get grand_inventory_sets_path(locale: :en, page: "x"), headers: STREAM
    assert_equal 30, set_keys("turbo-stream[target=grand-inventory-set-rows] template a").size
    assert_select "turbo-stream[target=grand-inventory-sets-pages] template a[rel=next][href=?]", grand_inventory_sets_path(locale: :en, page: 2)

    get grand_inventory_sets_path(locale: :en, seasons: "current", page: 2)
    assert_redirected_to grand_inventory_path(locale: :en, seasons: "current", view: "sets")
  end
end
