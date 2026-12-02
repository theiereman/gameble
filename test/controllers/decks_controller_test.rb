require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/counting_rate_limit"
require_relative "../support/decks"

# The deck editor's addresses: the editor of a new deck and of a deck by its token, its first page of cards with an index
# of the whole collection, the faces of the cards drawn later, the JSON saves of each change with their refusals, the
# deletion, the owner alone let in, and sixty changes a minute.
class DecksControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include CountingRateLimit
  include Decks

  LIST = "[data-deck-collection-target=list]".freeze

  setup do
    @player = accounts_players(:player)
  end

  def json = { as: :json }

  def listed_refs = css_select("#{LIST} .deck-entry__toggle").map { it["data-ref"] }

  def index_json = css_select("script[type='application/json'][data-deck-editor-target=index]").sole.text

  def index = JSON.parse(index_json)

  def indexed(card_season_id) = index["cards"].find { it.first == ref_of(card_season_id) }

  def kind_of(row) = index["kinds"][row[2]]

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
    traded = ranked_cards(@player, 1, titles: [ "Myst" ]).sole
    Game::Holding.where(player_id: @player.id, card_season_id: traded).update_all(reserved: 1)
    _season, (unranked,) = published_cards(1)
    hold(@player, unranked)
    deck = create_deck
    sign_in(@player)

    assert_no_difference -> { Game::Deck.count } do
      get deck_path(locale: :fr, token: deck.token)
    end

    assert_response :success
    titles = css_select("#{LIST} .deck-entry__toggle .card__title").map(&:text)
    assert_equal [ "Alone in the Dark", "Myst", "Quake", "Seed 0" ], titles
    assert_select "#deck-collection-heading", /· 4\z/
    assert_select "#{LIST} .deck-entry__toggle[aria-disabled=true]", 1
    assert_select "#{LIST} .deck-entry__toggle[data-ref='#{ref_of(ranked.first)}'][aria-pressed=false]"
    assert_select "#{LIST} .deck-card__detail", "Sans valeurs de duel"
    assert_select ".deck-slots__slot .deck-slot--empty", 8
    assert_select ".deck-editor__delete:not([hidden])"
    assert_equal 4, index["cards"].size
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_no_match(/data-[a-z-]*id="\d+"/, response.body)
  end

  test "the editor draws its first page of cards with their faces and indexes the whole collection, compact and with no database id" do
    cards = ranked_cards(@player, DeckEditor::FIRST_PAGE + 1, titles: Array.new(DeckEditor::FIRST_PAGE + 1) { format("Game %02d", it) })
    deck = create_deck
    Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: cards.first).value!
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)

    assert_equal cards.first(DeckEditor::FIRST_PAGE).map { ref_of(it) }, listed_refs
    assert_equal DeckEditor::FIRST_PAGE, css_select("#{LIST} .deck-entry__toggle .deck-card").size
    assert_select "#{LIST} .deck-entry__toggle[data-ref='#{ref_of(cards.first)}'][aria-pressed=true]"
    assert_equal 1, css_select("#{LIST} .deck-entry__toggle[tabindex='0']").size
    assert_select "#deck-collection-heading", /· #{DeckEditor::FIRST_PAGE + 1}\z/
    assert_select ".list-more[data-deck-collection-target=more]", "Load more"

    assert_equal cards.map { ref_of(it) }, index["cards"].map(&:first)
    assert_equal [], index["stats"]
    last = indexed(cards.last)
    assert_equal [ ref_of(cards.last), "Game #{DeckEditor::FIRST_PAGE}" ], last.first(2)
    assert_equal [ "S#{Catalog::Season.maximum(:number)}", "available", "" ], kind_of(last)
    assert_equal 3, indexed(cards.second).size
    assert_equal 1, index["kinds"].size
    index["cards"].each do |row|
      assert(row.drop(3).all? { it.nil? || it.is_a?(Float) || it.is_a?(String) }, "a row carries only its ref, title and kind")
      assert_kind_of Integer, row[2]
    end
    assert_operator index_json.bytesize / cards.size, :<, 100
    assert_no_match(/data-[a-z-]*id="\d+"/, response.body)

    assert_select "template[data-deck-collection-target=entryTemplate]" do |template|
      blank = template.first.at_css(".deck-entry__toggle")
      assert_equal [ nil, "-1", "entry" ], [ blank["data-ref"], blank["tabindex"], blank["data-deck-collection-target"] ]
      assert blank.at_css(".deck-entry__blank")
      assert_nil blank.at_css(".deck-card")
    end
  end

  test "the faces of the cards drawn after the first page come by their refs, the player's own only, a capped number at a time" do
    cards = ranked_cards(@player, DeckEditor::FIRST_PAGE * 2 + 1)
    _season, (stranger,) = published_cards(1)
    get deck_card_faces_path(locale: :en)
    assert_redirected_to home_path(locale: :en)
    sign_in(@player)

    get deck_card_faces_path(locale: :en), params: { refs: [ ref_of(cards.last), ref_of(stranger), "nothing:1", "%%%" ] }
    assert_response :success
    assert_select "template[data-ref]", 1
    assert_select "template[data-ref='#{ref_of(cards.last)}'] .deck-card .card__title"

    get deck_card_faces_path(locale: :en), params: { refs: cards.map { ref_of(it) } }
    assert_select "template[data-ref]", DeckEditor::FIRST_PAGE * 2

    [ { refs: "quake:1" }, { refs: { "a" => "b" } }, { refs: [ { "a" => "b" } ] }, {} ].each do |params|
      get(deck_card_faces_path(locale: :en), params:)
      assert_response :success, params.inspect
      assert_select "template", 0
    end
  end

  test "a deck card on no loaded page still fills its slot with its card, title and game" do
    cards = ranked_cards(@player, DeckEditor::FIRST_PAGE + 1, titles: Array.new(DeckEditor::FIRST_PAGE + 1) { format("Game %02d", it) })
    deck = create_deck
    Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: cards.last).value!
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)

    assert_not_includes listed_refs, ref_of(cards.last)
    slot = css_select(".deck-slots__slot").first
    assert_equal [ ref_of(cards.last), "Game 24", "available" ], [ slot["data-ref"], slot["data-title"], slot["data-availability"] ]
    assert slot["data-game"].present?
    assert_select ".deck-slots__slot:first-child .deck-slot__card .deck-card .card__title", "Game 24"
  end

  test "an edition another deck holds can still be chosen" do
    card = ranked_cards(@player, 1).sole
    Game::AddCardToDeck.new.call(player: @player, token: create_deck.token, card_season_id: card).value!
    assert_equal 0, reserved_of(@player, card)
    sign_in(@player)

    get deck_path(locale: :en, token: create_deck.token)

    assert_select "#{LIST} .deck-entry__toggle[data-ref='#{ref_of(card)}']:not([aria-disabled])[aria-pressed=false]" do
      assert_select ".deck-entry__action", "Add"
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
    assert_select "#{LIST} .deck-entry__toggle[aria-pressed=true][aria-label=?]", "Quake, S#{Catalog::Season.maximum(:number)}, in the deck"
    assert_select "#deck-name[value=?]", "Vieux briscards"
    assert_select ".deck-editor__delete:not([hidden])"
    assert_select "form.delete-deck__form[action=?]", deck_path(locale: :en, token: deck.token)
  end

  test "the editor draws no coverage, sort or trump choice, and names an edition with no duel values" do
    _season, (unranked,) = published_cards(1)
    hold(@player, unranked)
    card = ranked_cards(@player, 1, titles: [ "Quake" ]).sole
    deck = create_deck
    Game::AddCardToDeck.new.call(player: @player, token: deck.token, card_season_id: card).value!
    sign_in(@player)

    get deck_path(locale: :fr, token: deck.token)

    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_select ".deck-coverage, .deck-editor__legend, .deck-collection__trumps, .deck-collection .sort__button, .stat-bars", 0
    assert_select "input.deck-collection__search[type=search][aria-label=?]", "Rechercher dans vos cartes"
    assert_select ".deck-slots__slot:first-child .deck-slot__remove button[aria-label=?]", "Retirer Quake du deck"
    assert_equal [ "S#{ref_of(unranked).split(":").last}, Sans valeurs de duel", "unranked", "" ], kind_of(indexed(unranked))
    assert_select "[style]", 0
  end

  test "with three decks and no slot bought the picker says so and offers nothing" do
    3.times { create_deck }
    sign_in(@player)

    get new_deck_path(locale: :fr)

    assert_select ".deck-start__reason", text: I18n.t("errors.game.too_many_decks", locale: :fr)
    assert_select ".deck-start__list", 0
  end

  test "the picker offers the three recipes and a copy of each deck, and a recipe creates a stocked deck and opens its editor" do
    ranked_cards(@player, 8)
    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 2)
    I18n.with_locale(:fr) { Game::CreateGameDecks.new.call(player: @player).value! }
    sign_in(@player)

    get new_deck_path(locale: :fr)

    assert_select "form[action=?] button", decks_path(locale: :fr), minimum: 6
    assert_select "button[aria-disabled=true]", 0

    assert_difference -> { Game::Deck.count }, 1 do
      post decks_path(locale: :fr), params: { recipe: "stars" }
    end
    deck = Game::Deck.find_by!(name: "Les stars 2")
    assert_redirected_to deck_path(locale: :fr, token: deck.token)
    assert_equal 8, Game::DeckCard.where(deck_id: deck.id).count
    assert_nil deck.recipe
    assert_not_nil deck.edited_at
  end

  test "a copy keeps the source's cards and name suffixed; a foreign token and an empty source are refused" do
    ranked_cards(@player, 8)
    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 2)
    source = Game::CreateGameDecks.new.call(player: @player).value!.then { Game::Deck.where(player_id: @player.id).find_by!(recipe: "stars") }
    foreign = create_deck(player: accounts_players(:moderator))
    sign_in(@player)

    post decks_path(locale: :en), params: { copy: source.token }
    copy = Game::Deck.find_by!(name: "Stars 2")
    assert_redirected_to deck_path(locale: :en, token: copy.token)
    assert_equal Game::EffectiveDeck.for(source, Game::OwnedCandidates.call(@player)).compact.sort, Game::DeckCard.where(deck_id: copy.id).pluck(:card_season_id).sort

    post decks_path(locale: :en), params: { copy: foreign.token }
    assert_redirected_to new_deck_path(locale: :en)
    assert_equal "This deck cannot be found.", flash[:alert]

    Game::Holding.where(player_id: @player.id).update_all(quantity: 0)
    post decks_path(locale: :en), params: { copy: source.token }
    assert_equal "No deck of 8 cards can be built from this.", flash[:alert]
  end

  test "with fewer than eight ranked games the picker disables the recipes and says why, and a recipe is refused" do
    ranked_cards(@player, 3)
    sign_in(@player)

    get new_deck_path(locale: :en)

    assert_select "button[aria-disabled=true][aria-describedby=deck-start-reason]", 3
    assert_select "#deck-start-reason", /8 different games/
    assert_no_difference -> { Game::Deck.count } do
      post decks_path(locale: :en), params: { recipe: "stars" }
    end
    assert_redirected_to new_deck_path(locale: :en)
  end

  test "each change saves in JSON: renamed, a card added then taken out" do
    card = ranked_cards(@player, 1).sole
    sign_in(@player)

    deck = create_deck
    patch deck_path(locale: :en, token: deck.token), params: { name: "Vieux" }, **json
    assert_equal({ "name" => "Vieux" }, response.parsed_body)

    post deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(card) }, **json
    assert_equal({ "slot" => 1, "count" => 1 }, response.parsed_body)

    delete deck_cards_path(locale: :en, token: deck.token), params: { ref: ref_of(card) }, **json
    assert_equal({ "slot" => 1, "count" => 0 }, response.parsed_body)
    assert_equal 0, reserved_of(@player, card)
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
    assert_equal({ "name" => "confidentiels 2" }, response.parsed_body)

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
end
