require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/counting_rate_limit"
require_relative "../support/decks"

# The deck editor's addresses: the editor of a new deck and of a deck by its token, its collection page by page, sorted,
# filtered and searched, the JSON saves of each change with their refusals and recommendations, the deletion, the owner
# alone let in, and sixty changes a minute.
class DecksControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include CountingRateLimit
  include Decks

  LIST = "#deck-collection-entries".freeze

  setup do
    @player = accounts_players(:player)
  end

  def json = { as: :json }

  def stream = { headers: { "Accept" => "text/vnd.turbo-stream.html" } }

  def listed_refs = css_select("#{LIST} .deck-entry__toggle").map { it["data-ref"] }

  def next_link = css_select("#deck-collection-pages a[rel=next]").first&.[]("href")

  def next_page = next_link.then { [ URI(it).path, Rack::Utils.parse_query(URI(it).query) ] }

  def recommendations_of(html) = Nokogiri::HTML5.fragment(html).at_css("#deck-recommendations")

  def create_deck(name: nil, player: @player) = Game::CreateDeck.new.call(player:, name:).value!

  def assert_refusal(status, code, message)
    assert_response status
    assert_equal({ "error" => { "code" => code, "message" => message } }, response.parsed_body)
  end

  test "a visitor is sent to sign in, and refused a save" do
    get new_deck_path(locale: :en)
    assert_redirected_to home_path(locale: :en)

    post decks_path(locale: :en), params: { name: "Vieux" }, **json
    assert_response :unauthorized
    assert_equal 0, Game::Deck.count
  end

  test "a player's editor lists each owned edition with its trump, or why it cannot enter, and writes nothing" do
    ranked = ranked_cards(@player, 2, titles: [ "Quake", "Alone in the Dark" ])
    reserved = ranked_cards(@player, 1, titles: [ "Myst" ]).sole
    Game::Holding.where(player_id: @player.id, card_season_id: reserved).update_all(reserved: 1)
    _season, (unranked,) = published_cards(1)
    hold(@player, unranked)
    sign_in(@player)

    assert_no_difference -> { Game::Deck.count } do
      get new_deck_path(locale: :fr)
    end

    assert_response :success
    titles = css_select("#{LIST} .deck-entry__toggle .card__title").map(&:text)
    assert_equal [ "Alone in the Dark", "Myst", "Quake", "Seed 0" ], titles
    assert_select "#deck-collection-total", "4"
    assert_select "#{LIST} .deck-entry__toggle[aria-disabled=true]", 2
    assert_select "#{LIST} .deck-entry__toggle[data-ref='#{ref_of(ranked.first)}'][aria-pressed=false]"
    assert_select "#{LIST} .deck-entry__reserved", "Réservée"
    assert_select "#{LIST} .deck-card__detail", "Stats lundi"
    assert_select ".deck-slots__slot .deck-slot--empty", 12
    assert_select ".deck-editor__delete[hidden]"
    assert_select "#{LIST} [data-deck-editor-target=entry][data-ref]", 4
    assert_select "#deck-recommendations:not([hidden]):not([data-narrowed]) .deck-entry__toggle[data-deck-collection-target=pick]"
    assert_select "#deck-recommendations .deck-entry__toggle[aria-disabled]", 0
    assert_select "#deck-collection-pages a", 0
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_no_match(/data-[a-z-]*id="\d+"/, response.body)
  end

  test "the editor draws one page of the collection with a link to the next, which streams the rest with each card's state" do
    cards = ranked_cards(@player, DeckEditor::PAGE_SIZE + 1)
    cards.each_with_index { |card, index| set_percentiles(card, popularity: 90 - index) }
    deck = create_deck
    Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: cards.first).value!
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)
    first_page = listed_refs
    assert_equal cards.first(DeckEditor::PAGE_SIZE).map { ref_of(it) }, first_page
    assert_select "#{LIST} .deck-entry__toggle[data-ref='#{ref_of(cards.first)}'][aria-pressed=true]"
    assert_equal 1, css_select("#{LIST} .deck-entry__toggle[tabindex='0']").size
    assert_equal DeckEditor::PAGE_SIZE, css_select("#{LIST} .deck-entry__toggle .deck-card").size
    assert_select "#deck-collection-total", (DeckEditor::PAGE_SIZE + 1).to_s
    assert_select "turbo-frame#deck-collection-results[data-controller=next-page] nav#deck-collection-pages[data-next-page-target=pages]"
    assert_equal [ deck_path(locale: :en, token: deck.token), { "page" => "2" } ], next_page

    get next_link, **stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action=append][target=deck-collection-entries] template .deck-entry__toggle", 1
    last = css_select("turbo-stream[action=append] .deck-entry__toggle").sole
    assert_equal [ ref_of(cards.last), "-1", "false" ], [ last["data-ref"], last["tabindex"], last["aria-pressed"] ]
    assert last.at_css(".deck-card")
    assert_select "turbo-stream[action=update][target=deck-collection-total] template", (DeckEditor::PAGE_SIZE + 1).to_s
    assert_select "turbo-stream[action=replace][target=deck-collection-pages] template nav#deck-collection-pages[hidden]"
    assert_select "turbo-stream[action=replace] a[rel=next]", 0
  end

  test "a deck card on no loaded page still fills its slot with its card, title, game and moves" do
    cards = ranked_cards(@player, DeckEditor::PAGE_SIZE + 1, titles: Array.new(DeckEditor::PAGE_SIZE + 1) { format("Game %02d", it) })
    cards.each { set_percentiles(it) }
    set_percentiles(cards.last, popularity: 1, weekly: { popularity: 20 })
    deck = create_deck
    Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: cards.last).value!
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)

    assert_not_includes listed_refs, ref_of(cards.last)
    slot = css_select(".deck-slots__slot").first
    assert_equal [ ref_of(cards.last), "Game 24", "▼ Pop.", "available" ], [ slot["data-ref"], slot["data-title"], slot["data-moves-text"], slot["data-availability"] ]
    assert slot["data-game"].present?
    assert_select ".deck-slots__slot:first-child .deck-slot__card .deck-card .card__title", "Game 24"
  end

  test "the collection narrows by sort, trump and search, keeps them in the next link, and recommends nothing narrowed" do
    titles = Array.new(DeckEditor::PAGE_SIZE + 2) { format("Game %02d", it) }
    cards = ranked_cards(@player, titles.size, titles:)
    cards.each_with_index { |card, index| set_percentiles(card, release: index + 1, popularity: 80) }
    sign_in(@player)

    get new_deck_path(locale: :en), params: { sort: "release-low" }, headers: { "Turbo-Frame" => "deck-collection-results" }
    assert_response :success
    assert_equal ref_of(cards.first), listed_refs.first
    assert_select ".deck-collection .sort__option[aria-current=true]", "Oldest"
    assert_select "input[type=hidden][name=sort][value='release-low']"
    assert_select "turbo-frame#deck-collection-results turbo-stream[action=update][target=deck-collection-total] template", titles.size.to_s
    assert_select "turbo-frame#deck-collection-results turbo-stream[action=replace][target=deck-recommendations] template #deck-recommendations[hidden][data-narrowed]"
    assert_equal [ new_deck_path(locale: :en), { "sort" => "release-low", "page" => "2" } ], next_page

    get new_deck_path(locale: :en), params: { q: "game 0", trump: "release", sort: "release-high" }
    assert_equal cards.first(11).reverse.map { ref_of(it) }, listed_refs
    assert_select "#deck-collection-total", "11"
    assert_select "input.filter-chip__box[name=trump][value=release][checked]"
    assert_select "#deck-search[value='game 0'][maxlength='#{Catalog::CollectionGrid::MAX_QUERY}']"
    assert_select "#deck-recommendations[hidden][data-narrowed]"
    assert_select "#deck-collection-pages[hidden] a", 0

    get new_deck_path(locale: :en), params: { q: "nothing like it" }
    assert_select "#deck-collection-total", "0"
    assert_select ".deck-collection__empty", "No card matches."
  end

  test "bad paging and narrowing answer a page, never an error" do
    ranked_cards(@player, DeckEditor::PAGE_SIZE + 1)
    sign_in(@player)

    get new_deck_path(locale: :en), params: { page: 999 }
    assert_response :success
    assert_equal 1, listed_refs.size
    assert_select "#deck-collection-pages a", 0

    [ { page: "-3" }, { page: "x" }, { sort: "nowhere", trump: "nothing" }, { "trump" => [ "release" ], "sort" => { "a" => "b" } } ].each do |params|
      get(new_deck_path(locale: :en), params:)
      assert_response :success, params.inspect
      assert_equal DeckEditor::PAGE_SIZE, listed_refs.size, params.inspect
      assert_select ".deck-collection .sort__option[aria-current=true]", "Most popular"
      assert_select "input.filter-chip__box[name=trump][value=all][checked]"
    end

    get new_deck_path(locale: :en), params: { q: "x" * 500 }
    assert_response :success
    assert_equal Catalog::CollectionGrid::MAX_QUERY, css_select("#deck-search").sole["value"].size
  end

  test "an edition whose only copy another deck blocks can still be chosen" do
    card = ranked_cards(@player, 1).sole
    Game::AddCardToDeck.new.call(player: @player, token: create_deck.token, card_season_id: card).value!
    assert_equal 1, reserved_of(@player, card)
    sign_in(@player)

    get new_deck_path(locale: :en)

    assert_select "#{LIST} .deck-entry__toggle[data-ref='#{ref_of(card)}']:not([aria-disabled])[aria-pressed=false]" do
      assert_select ".deck-entry__action", "Add"
      assert_select ".deck-entry__reserved", 0
    end
  end

  test "a deck's editor shows its cards in their slots, each a button taking it out" do
    card = ranked_cards(@player, 1, titles: [ "Quake" ]).sole
    deck = create_deck(name: "Vieux briscards")
    Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: card).value!
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)

    assert_response :success
    assert_select ".deck-slots__slot:first-child .deck-slot__remove button[aria-label=?]", "Remove Quake from the deck"
    assert_select "#{LIST} .deck-entry__toggle[aria-pressed=true][aria-label=?]", "Quake, S#{Catalog::Season.maximum(:number)}, Trump · #{trump_of(card)}, in the deck"
    assert_select "#deck-name[value=?]", "Vieux briscards"
    assert_select ".deck-editor__delete:not([hidden])"
    assert_select "form.delete-deck__form[action=?]", deck_path(locale: :en, token: deck.token)
  end

  test "the editor draws the deck's coverage, the sort and trump choices, and under each deck card the stats that moved since Monday" do
    _season, (unranked,) = published_cards(1)
    hold(@player, unranked)
    moved, steady = ranked_cards(@player, 2, titles: [ "Quake", "Myst" ])
    set_percentiles(moved, popularity: 62, release: 30, weekly: { popularity: 55, release: 40 })
    set_percentiles(steady, popularity: 95, weekly: { popularity: 99.1 })
    deck = create_deck
    [ moved, steady ].each { Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: it).value! }
    sign_in(@player)

    get deck_path(locale: :fr, token: deck.token)

    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_select ".deck-coverage__group--advantages .deck-coverage__line", 10
    assert_select ".deck-coverage__group--advantages .deck-coverage__line:not([hidden])", 0
    assert_select ".deck-coverage__group--advantages .deck-coverage__none:not([hidden])", "Aucun pour l'instant"
    assert_select ".deck-coverage__group--drawbacks .deck-coverage__line[data-call=popularity-high][hidden]"
    assert_select ".deck-coverage__group--drawbacks .deck-coverage__line[data-call=release-low]:not([hidden])" do
      assert_select "button.deck-coverage__gap[aria-label=?]", "Manque de cartes anciennes, trier la collection", text: "Sortie ancienne"
    end
    assert_select "input.deck-collection__search[type=search][aria-label=?]", "Rechercher dans vos cartes"
    assert_select ".deck-entry .stat-bars .stat-bars__row", minimum: 5
    assert_select "select", 0
    assert_select ".deck-collection .sort__button", /\ATri : La plus populaire\z/
    assert_select ".deck-collection .sort__current", "La plus populaire"
    assert_select ".deck-collection .sort__option", 11
    assert_select ".deck-collection .sort__option[aria-current=true]", "La plus populaire"
    assert_select ".deck-collection .sort__option[href=?]", "#{deck_path(locale: :fr, token: deck.token)}?sort=release-low", text: "La plus ancienne"
    assert_select "form.deck-collection__tools[method=get][action=?][data-turbo-frame=deck-collection-results]", deck_path(locale: :fr, token: deck.token)
    assert_select "turbo-frame#deck-collection-results[data-turbo-action]", 0
    assert_select "fieldset.deck-collection__trumps legend.visually-hidden", "Atout"
    assert_equal %w[Toutes Popularité Note Sortie Découverte Circulation], css_select(".deck-collection__trumps .filter-chip__text").map(&:text)
    assert_select "input.filter-chip__box[type=radio][name=trump][value=all][checked]"
    assert_select ".deck-slots__slot:first-child" do
      assert_select ".deck-slot__moves[aria-hidden=true]", "▲ Pop. ▼ Sortie"
      assert_select ".deck-slot__remove button[aria-label=?]",
        "Retirer Quake du deck. Popularité en hausse\u202F: 62, contre 55 lundi dernier. Sortie en baisse\u202F: 30, contre 40 lundi dernier"
    end
    assert_select ".deck-slots__slot:nth-child(2) .deck-slot__moves", ""
    assert_select ".deck-slots__slot:nth-child(2) .deck-slot__remove button[aria-label=?]", "Retirer Myst du deck"
    entry = css_select("#{LIST} .deck-entry__toggle[data-ref='#{ref_of(moved)}']").sole
    assert_equal [ "Quake", "▲ Pop. ▼ Sortie" ], [ entry["data-title"], entry["data-moves-text"] ]
    assert_equal [ ref_of(moved), "Quake", "▲ Pop. ▼ Sortie" ], css_select(".deck-slots__slot").first.then { [ it["data-ref"], it["data-title"], it["data-moves-text"] ] }
    assert Game::DuelStat.where(card_season_id: unranked).where.not(trump_stat: nil).exists?
    assert_equal "unranked", css_select("#{LIST} .deck-entry__toggle[data-ref='#{ref_of(unranked)}']").sole["data-availability"]
    assert_select "[style]", 0
  end

  test "with three decks and no slot bought the new editor says so and shows no editor, yet a loaded collection still streams its pages" do
    3.times { create_deck }
    sign_in(@player)

    get new_deck_path(locale: :fr)

    assert_select ".deck-editor__notice", "Cinq decks au plus : supprimez-en un pour en créer un autre."
    assert_select "#deck-editor", 0

    ranked_cards(@player, DeckEditor::PAGE_SIZE + 1)
    get new_deck_path(locale: :fr, page: 2), **stream
    assert_response :success
    assert_select "turbo-stream[action=append][target=deck-collection-entries] template .deck-entry__toggle", 1
  end

  test "each change saves in JSON: a deck created with its address, renamed, a card added then taken out, with the deck's coverage" do
    card = ranked_cards(@player, 1).sole
    set_percentiles(card, popularity: 95)
    sign_in(@player)

    post decks_path(locale: :en), params: { name: nil }, **json
    deck = Game::Deck.sole
    assert_equal({ "token" => deck.token, "url" => deck_path(locale: :en, token: deck.token), "name" => "Deck 1" }, response.parsed_body)

    patch deck_path(locale: :en, token: deck.token), params: { name: "Vieux" }, **json
    assert_equal({ "name" => "Vieux" }, response.parsed_body)

    post deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(card) }, **json
    assert_equal({ "slot" => 1, "count" => 1 }, response.parsed_body.except("coverage", "recommendations"))
    coverage = response.parsed_body["coverage"]
    assert_equal 10, coverage.size
    assert_equal [ { "call" => "popularity-high", "best" => 95, "gap" => false, "many" => false }, { "call" => "popularity-low", "best" => 5, "gap" => true, "many" => false },
      { "call" => "rating-high", "best" => 50, "gap" => true, "many" => false } ], coverage.first(3)

    delete deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(card) }, **json
    assert_equal({ "slot" => 1, "count" => 0 }, response.parsed_body.except("coverage", "recommendations"))
    assert response.parsed_body["coverage"].all? { it["best"].nil? && it["gap"] }
    assert_equal 0, reserved_of(@player, card)
  end

  test "each saved card change answers the recommendations for the deck as it now is, none once it is full" do
    cards = ranked_cards(@player, 13)
    cards.each { set_percentiles(it, popularity: 80) }
    deck = create_deck
    cards.first(11).each { Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: it).value! }
    sign_in(@player)

    picked = -> { recommendations_of(response.parsed_body["recommendations"]).css(".deck-entry__toggle[data-deck-collection-target=pick]").map { it["data-ref"] }.sort }

    delete deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(cards.first) }, **json
    assert_nil recommendations_of(response.parsed_body["recommendations"])["hidden"]
    assert_equal [ cards.first, *cards.last(2) ].map { ref_of(it) }.sort, picked.call

    post deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(cards.first) }, **json
    assert_equal cards.last(2).map { ref_of(it) }.sort, picked.call

    post deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(cards.second_to_last) }, **json
    recommended = recommendations_of(response.parsed_body["recommendations"])
    assert recommended.key?("hidden")
    assert_empty recommended.css(".deck-entry")
  end

  test "a refused change answers 422 with its code and message in the page's language" do
    first = ranked_cards(@player, 1).sole
    second = second_editions([ first ]).sole
    hold(@player, second)
    rank([ second ])
    deck = create_deck(name: "Vieux")
    create_deck(name: "Confidentiels")
    Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: first).value!
    sign_in(@player)

    post deck_cards_path(locale: :fr, token: deck.token), params: { ref: ref_of(second) }, **json
    assert_refusal(:unprocessable_content, "game_already_in_deck", "Ce jeu est déjà dans le deck.")

    post deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(second) }, **json
    assert_refusal(:unprocessable_content, "game_already_in_deck", "This game is already in the deck.")

    patch deck_path(locale: :fr, token: deck.token), params: { name: "confidentiels" }, **json
    assert_refusal(:unprocessable_content, "deck_name_taken", "Vous avez déjà un deck de ce nom.")

    post deck_cards_path(locale: :en, token: deck.token), params: { ref: "nowhere:9" }, **json
    assert_refusal(:unprocessable_content, "card_not_owned", "You do not own this card.")
  end

  test "a token no deck holds is refused as not found, in JSON, and not found in HTML" do
    sign_in(@player)

    patch deck_path(locale: :en, token: "1" * 24), params: { name: "Vieux" }, **json
    assert_refusal(:unprocessable_content, "deck_not_found", "This deck cannot be found.")

    get deck_path(locale: :en, token: "1" * 24)
    assert_response :not_found
  end

  test "another player's deck is forbidden to every address" do
    deck = create_deck(player: accounts_players(:moderator))
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)
    assert_response :forbidden

    patch deck_path(locale: :en, token: deck.token), params: { name: "Mien" }, **json
    assert_response :forbidden
    assert_equal "forbidden", response.parsed_body.dig("error", "code")

    post deck_cards_path(locale: :en, token: deck.token), params: { ref: "portal:1" }, **json
    assert_response :forbidden

    delete deck_cards_path(locale: :en, token: deck.token), params: { ref: "portal:1" }, **json
    assert_response :forbidden

    delete deck_path(locale: :en, token: deck.token)
    assert_response :forbidden
    assert Game::Deck.exists?(deck.id)
  end

  test "a deletion lands on Duels with a toast and the focus on the deck list's heading" do
    deck = create_deck
    sign_in(@player)

    delete deck_path(locale: :fr, token: deck.token)

    assert_redirected_to duels_path(locale: :fr)
    assert_response :see_other
    assert_equal "Deck supprimé.", flash[:notice]
    assert_not Game::Deck.exists?(deck.id)

    follow_redirect!
    assert_select ".toast", /Deck supprimé\./
    assert_select ".duel-decks[data-controller=row-focus][data-row-focus-landing-value='']"
    assert_select "#duel-decks-heading[tabindex='-1'][data-row-focus-target=heading]"

    get duels_path(locale: :fr)
    assert_select ".duel-decks[data-row-focus-landing-value]", 0
  end

  test "the deck editor belongs to the DUELS tab and leads back to Duels" do
    deck = create_deck
    sign_in(@player)

    [ new_deck_path(locale: :fr), deck_path(locale: :fr, token: deck.token) ].each do |path|
      get path
      assert_select ".tab-bar a.tab-bar__tab[href='/fr/duels'][aria-current=true]", 1, path
      assert_select ".tab-bar a.tab-bar__tab[aria-current]", 1, path
      back = css_select(".top-bar__start > a.top-bar__phone-back").sole
      assert_equal [ "/fr/duels", "Duels" ], [ back["href"], back.at_css(".button__label").text ]
    end
  end

  test "changes to a deck and to its cards share sixty a minute, the sixty-first answered 429 in JSON" do
    card = ranked_cards(@player, 1).sole
    deck = create_deck
    sign_in(@player)
    throttled = "Trop de changements en une minute. Réessayez dans un instant."

    with_counting_rate_limit(DecksController) do
      with_counting_rate_limit(DeckCardsController) do
        30.times { |index| patch deck_path(locale: :fr, token: deck.token), params: { name: "Nom #{index}" }, **json }
        15.times do
          post deck_cards_path(locale: :fr, token: deck.token), params: { ref: ref_of(card) }, **json
          delete deck_cards_path(locale: :fr, token: deck.token), params: { ref: ref_of(card) }, **json
        end
        assert_response :success

        post deck_cards_path(locale: :fr, token: deck.token), params: { ref: ref_of(card) }, **json
        assert_refusal(:too_many_requests, "throttled", throttled)
        patch deck_path(locale: :fr, token: deck.token), params: { name: "Trop" }, **json
        assert_refusal(:too_many_requests, "throttled", throttled)
        assert_equal "Nom 29", deck.reload.name
        assert_equal 0, Game::DeckCard.count
      end
    end
  end

  private
    def trump_of(card_season_id)
      I18n.t("duel_stats.names.#{Game::DuelProfiles.call([ card_season_id ]).fetch(card_season_id).trump_stat}", locale: :en)
    end
end
