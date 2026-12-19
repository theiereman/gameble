require "test_helper"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../support/supporters"
require_relative "../../app/domains/accounts/test/support/player_records"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/discoveries"

class PioneerRankingsControllerTest < ActionDispatch::IntegrationTest
  include GameSets
  include SteamSignIn
  include Supporters
  include PlayerRecords
  include CatalogSets
  include Discoveries

  STREAM = { "Accept" => "text/vnd.turbo-stream.html" }.freeze

  setup do
    @player = accounts_players(:player)
    @player.update!(persona_name: "Hugo")
    accounts_players(:banned).update!(persona_name: "Exiled")
  end

  def pioneer(number, name, **attributes)
    create_player(steam_id: (76561197960600000 + number).to_s, persona_name: name, **attributes)
  end

  def discover(player, card_season_ids, at: Time.current)
    insert_discoveries!(Array(card_season_ids).map do |card_season_id|
      { card_season_id:, player_id: player.id, discovered_at: at, created_at: at, updated_at: at }
    end)
  end

  test "a visitor reads every active pioneer by name under the column heads, the podium edged, with no place and one sign-in line" do
    _season, cards = published_cards(4)
    discover(pioneer(1, "Lea"), cards[0, 2])
    discover(pioneer(2, "Hidden", visibility: "private"), cards[2])
    discover(accounts_players(:banned), cards[3])

    get pioneer_ranking_path(locale: :en)

    assert_response :success
    assert_select "h1", "Pioneer ranking"
    assert_select "[role=group] button.segmented__option[aria-pressed=true]:not([name])", "All seasons"
    assert_select "input#pioneer-ranking-search[name=q]"
    assert_select ".register__head", /Pioneer\s+Discoveries/
    assert_select "#pioneer-ranking-rows li.player-row", 2
    assert_select "#pioneer-ranking-rows li.player-row.grand-inventory__pioneer-row--1:nth-child(1)" do
      assert_select ".player-row__rank[aria-hidden=true]", "1"
      assert_select ".visually-hidden", "#1"
      assert_select "a.player-name--linked", "Lea"
      assert_select ".grand-inventory__pioneer-count .visually-hidden", "2 discoveries"
    end
    assert_select "#pioneer-ranking-rows li.player-row.grand-inventory__pioneer-row--2:nth-child(2) span.player-name", "Hidden"
    assert_select ".player-row", text: /Exiled/, count: 0
    assert_select ".org-place", false
    assert_select ".pioneer-place", false
    assert_select "#pioneer-ranking-me", false
    assert_select ".pioneer-ranking__visitor", 1
    assert_select ".pioneer-ranking__visitor", /Join the Brotherhood to discover the missing cards\./
    assert_select ".pioneer-ranking__visitor a.button--primary"
  end

  test "a squad member's row carries the small crest before the name, the crests asked in one query" do
    _season, cards = published_cards(4)
    lea = pioneer(1, "Lea")
    max = pioneer(2, "Max")
    discover(lea, cards[0, 2])
    discover(max, cards[2, 2])
    squad = Game::Squads::CreateSquad.new.call(player: lea, name: "Night Watch").value!
    Game::Squads::JoinSquad.new.call(player: max, squad_token: squad.token).value!

    assert_queries_match(/AS member_id/, count: 1) { get pioneer_ranking_path(locale: :en) }

    assert_select "#pioneer-ranking-rows li.player-row", 2
    assert_select "#pioneer-ranking-rows .player-name-crested svg.crest--size-16 + a.player-name--linked", 2
  end

  test "a signed-in viewer off the podium sees their place tile, their own row raised and the pinned link to their place" do
    _season, cards = published_cards(10)
    discover(pioneer(1, "Lea"), cards[0, 4])
    discover(pioneer(2, "Max"), cards[4, 3])
    discover(pioneer(3, "Zoe"), cards[7, 2])
    discover(@player, cards[9])
    sign_in(@player)

    get pioneer_ranking_path(locale: :en)

    assert_response :success
    assert_select "a.org-place[href=?]", "/en/brotherhood/pioneers?page=1#pioneer-ranking-me" do
      assert_select ".org-place__kicker", "Your place · All seasons"
      assert_select ".org-place__title", "4th place"
      assert_equal [ "1 Discoveries", "4 Ranked pioneers", "1 To the podium" ],
        css_select(".org-place__figure").map { "#{it.at_css("dd").text} #{it.at_css("dt").text}" }
    end
    assert_select "li#pioneer-ranking-me.player-row.player-row--own[tabindex='-1']" do
      assert_select ".player-row__rank", "4"
      assert_select ".player-row__you", "You"
    end
    assert_select "li#pioneer-ranking-me[class*=grand-inventory__pioneer-row]", false
    assert_select "a.pioneer-place__link[href=?]", "/en/brotherhood/pioneers?page=1#pioneer-ranking-me",
      text: "Your place: #4, 1 discovery, go to my row"
    assert_select ".pioneer-ranking__visitor", false
    assert_html_fixture "pioneer_ranking", "section.pioneer-ranking"
  end

  test "a viewer on the podium has no gap to the podium in their tile" do
    _season, cards = published_cards(3)
    discover(pioneer(1, "Lea"), cards[0, 2])
    discover(@player, cards[2])
    sign_in(@player)

    get pioneer_ranking_path(locale: :en)

    assert_select ".org-place__title", "2nd place"
    assert_select ".org-place__figure", 2
    assert_select ".org-place__label", text: "To the podium", count: 0
    assert_select "li#pioneer-ranking-me.grand-inventory__pioneer-row--2"

    get pioneer_ranking_path(locale: :fr)

    assert_select ".org-place__title", "2e place"
  end

  test "This week presses its option, names the tile's period and keeps the scope in the search and the place links" do
    _season, cards = published_cards(2)
    discover(pioneer(1, "Lea"), cards[0], at: 3.weeks.ago)
    discover(@player, cards[1])
    sign_in(@player)

    get pioneer_ranking_path(locale: :en, seasons: "week")

    assert_response :success
    assert_select "button.segmented__option[name=seasons][value=week][aria-pressed=true]", "This week"
    assert_select "button.segmented__option[name=seasons][value=current][aria-pressed=false]", "Current season"
    assert_select "form[role=search] input[type=hidden][name=seasons][value=week]"
    assert_select ".org-place__kicker", "Your place · This week"
    assert_select "a.org-place[href=?]", "/en/brotherhood/pioneers?page=1&seasons=week#pioneer-ranking-me"
    assert_select "a.pioneer-place__link[href=?]", "/en/brotherhood/pioneers?page=1&seasons=week#pioneer-ranking-me"
    assert_select "#pioneer-ranking-rows li.player-row", 1
  end

  test "the Current season option counts only the published season's discoveries" do
    _old, old_cards = published_cards(2)
    _current, current_cards = published_cards(1)
    lea = pioneer(1, "Lea")
    discover(lea, old_cards)
    discover(lea, current_cards, at: 2.weeks.ago)

    get pioneer_ranking_path(locale: :en, seasons: "current")

    assert_response :success
    assert_select "button.segmented__option[name=seasons][value=current][aria-pressed=true]", "Current season"
    assert_select "input[type=hidden][name=seasons][value=current]"
    assert_select "#pioneer-ranking-rows li.player-row", 1
    assert_select "#pioneer-ranking-rows .grand-inventory__pioneer-count .visually-hidden", "1 discovery"
  end

  test "a search keeps the matching rows at their real rank, the whole period in the tile, and the query for the switch" do
    _season, cards = published_cards(6)
    discover(pioneer(1, "Lea"), cards[0, 3])
    discover(pioneer(2, "Kestrel"), cards[3, 2])
    discover(@player, cards[5])
    sign_in(@player)

    get pioneer_ranking_path(locale: :en, q: " KES ")

    assert_response :success
    assert_select "#pioneer-ranking-rows li.player-row", 1
    assert_select "#pioneer-ranking-rows li.player-row" do
      assert_select ".player-row__rank", "2"
      assert_select ".player-name", "Kestrel"
    end
    assert_select "input#pioneer-ranking-search[value=KES]"
    assert_select "input[type=hidden][name=q][value=KES][form=pioneer-ranking-periods]"
    assert_select "a.filters__clear:not([hidden])[href=?]", "/en/brotherhood/pioneers"
    assert_select ".org-place__figure", text: /Ranked pioneers\s+3/
    assert_select "a.org-place[href=?]", "/en/brotherhood/pioneers?page=1#pioneer-ranking-me"
  end

  test "a search reloading only the results skips the viewer's place" do
    _season, cards = published_cards(1)
    discover(@player, cards[0])
    sign_in(@player)

    get pioneer_ranking_path(locale: :en, q: "Hu"), headers: { "Turbo-Frame" => "pioneer-ranking-results" }

    assert_response :success
    assert_select "#pioneer-ranking-rows li#pioneer-ranking-me"
    assert_select ".org-place", false
    assert_select ".pioneer-place", false
  end

  test "a search that matches nobody reads its own empty line, and a long query is clipped" do
    _season, cards = published_cards(1)
    discover(pioneer(1, "Lea"), cards[0])

    get pioneer_ranking_path(locale: :en, q: "z" * 100)

    assert_response :success
    assert_select ".pioneer-ranking__empty", "No pioneer matches this search."
    assert_select "input#pioneer-ranking-search[value=?]", "z" * Accounts::PersonaName::LENGTH
    assert_select "#pioneer-ranking-rows", false
  end

  test "an empty period reads its empty line" do
    get pioneer_ranking_path(locale: :fr)

    assert_response :success
    assert_select "h1", "Classement des pionniers"
    assert_select ".pioneer-ranking__empty", "Aucune découverte pour l'instant."
    assert_select "a.filters__clear[hidden]"
    assert_select "#pioneer-ranking-rows", false
  end

  test "the next page answers as a Turbo Stream: its rows appended, the status line, the pages and the address" do
    _season, cards = published_cards(51)
    51.times { |index| discover(pioneer(index + 1, "Pioneer #{index}"), cards[index], at: Time.current - index.seconds) }

    get pioneer_ranking_path(locale: :en, page: 2), headers: STREAM

    assert_response :success
    assert_equal Mime[:turbo_stream], response.media_type
    assert_select "turbo-stream[action=append][target=pioneer-ranking-rows] template li.player-row", 1
    assert_equal "Page 2 loaded", css_select("turbo-stream[action=update][target=pioneer-ranking-status] template").sole.text
    assert_select "turbo-stream[action=replace][target=collection-pages] template nav#collection-pages [aria-current=page]", /2/
    assert_select "turbo-stream[action=replace][target=pioneer-ranking-address] template span#pioneer-ranking-address[data-url=?]",
      "/en/brotherhood/pioneers?page=2"
  end

  test "a supporter's row carries the VIP badge after their name, in the ranking and on the Brotherhood's Pioneers tile" do
    _season, cards = published_cards(2)
    lea = pioneer(1, "Lea")
    discover(lea, cards[0])
    discover(pioneer(2, "Max"), cards[1])
    grant_supporter(lea)

    assert_queries_match(/supporter_at/, count: 1) { get pioneer_ranking_path(locale: :en) }

    assert_select "#pioneer-ranking-rows .player-row__who .supporter-badge--compact", 1
    assert_select "#pioneer-ranking-rows .player-row__who a.player-name + .supporter-badge", 1
    assert_select ".player-row__who", text: /Lea\s+VIP/, count: 1
    assert_select ".player-row__who", text: /Max/ do |who|
      assert_select who, ".supporter-badge", 0
    end

    get grand_inventory_path(locale: :en)

    assert_select ".grand-inventory__pioneers-tile .grand-inventory__pioneer-name .supporter-badge--compact", 1
  end
end
