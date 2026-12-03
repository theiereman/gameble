require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/counting_rate_limit"
require_relative "../support/decks"

# The deck editor's addresses: the editor of a deck by its token, its collection page by page, the JSON saves of each
# change (rename, swap, move) with their refusals, the deletion, the owner alone let in, and sixty changes a minute.
class DecksControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include CountingRateLimit
  include Decks

  FRAME = { "Turbo-Frame" => "collection-results" }.freeze

  setup do
    @player = accounts_players(:player)
  end

  def json = { as: :json }

  def collection_refs = css_select(".deck-entry__button").map { it["data-ref"] }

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

  test "a deck's editor shows its eight places, the budget and the name, and writes nothing" do
    cards = ranked_cards(@player, 2, titles: [ "Quake", "Doom" ])
    deck = create_deck(name: "Vieux briscards")
    Game::SwapDeckCard.new.call(player: @player, token: deck.token, slot: 1, card_season_id: cards.first).value!
    sign_in(@player)

    assert_no_difference -> { Game::Deck.count + Game::DeckCard.count } do
      get deck_path(locale: :en, token: deck.token)
    end

    assert_response :success
    assert_select ".deck-queue__place", 8
    assert_select ".deck-queue__place:first-child .deck-place[data-ref=?][aria-label=?]", ref_of(cards.first), "Quake, place 1"
    assert_select ".deck-queue__place:nth-child(2) .deck-place[data-ref=''][aria-label=?]", "Place 2, empty"
    assert_select ".deck-credits__figure", "82"
    assert_select ".deck-credits__spent", "left · cost 8 / 90"
    assert_select ".deck-formation__status", "To complete · 1 / 8"
    assert_select "#deck-name[value=?]", "Vieux briscards"
    assert_select ".deck-editor__tag[hidden]", 1
    assert_select "turbo-frame#collection-results:not([src]) .deck-entry__button", 2
    assert_select "form#deck-filters[action=?] input[name=q]", deck_collection_path(locale: :en, token: deck.token)
    assert_select "meta[name=turbo-cache-control][content=no-cache]"
    assert_select "[style]", 0
    assert_no_match(/data-[a-z-]*id="\d+"/, response.body)
  end

  test "a game deck still carries its tag, and its places show the cards it fields" do
    ranked_cards(@player, 8)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.where(player_id: @player.id).order(:id).first
    sign_in(@player)

    get deck_path(locale: :fr, token: deck.token)

    assert_select ".deck-editor__tag:not([hidden])", "Créé par le jeu"
    assert_select ".deck-place[data-ref='']", 0
    assert_select ".deck-credits__spent", /\Arestants · coût \d+ \/ 90\z/
  end

  test "the collection comes page by page, sorted, each edition with its cost and no database id, for its owner only" do
    cards = ranked_cards(@player, DeckEditor::PAGE_SIZE + 1)
    Catalog::CardSeason.where(id: cards.last).update_all(duel_attack: 9, duel_defence: 5)
    deck = create_deck
    sign_in(@player)

    get deck_collection_path(locale: :en, token: deck.token)
    assert_redirected_to deck_path(locale: :en, token: deck.token)

    get deck_collection_path(locale: :en, token: deck.token), headers: FRAME
    assert_response :success
    assert_equal DeckEditor::PAGE_SIZE, collection_refs.size
    assert_equal ref_of(cards.last), collection_refs.first
    assert_select ".deck-entry__button[data-ref=?][data-cost='14']", ref_of(cards.last)
    assert_select ".deck-face__cost", { text: "COST 14", count: 1 }
    assert_select ".deck-collection__more a[href=?]", deck_collection_path(locale: :en, token: deck.token, sort: "attack", dir: "desc", page: 2)
    assert_select ".deck-entry__button[tabindex='0']", 1
    assert_select ".sort__option[aria-current=true]", "ATQ, high first"
    assert_no_match(/data-[a-z-]*id="\d+"/, response.body)

    get deck_collection_path(locale: :en, token: deck.token, page: 2, sort: "cost", dir: "asc"), headers: { "Turbo-Frame" => "deck-collection-page-2" }
    assert_equal 1, collection_refs.size
    assert_select ".deck-collection__more", 0

    get deck_collection_path(locale: :en, token: create_deck(player: accounts_players(:moderator)).token), headers: FRAME
    assert_response :forbidden
  end

  test "a search narrows the collection and its count, and the sorts keep it" do
    quake, = ranked_cards(@player, 2, titles: [ "Quake", "Doom" ])
    deck = create_deck
    sign_in(@player)

    get deck_collection_path(locale: :en, token: deck.token, q: "quA", sort: "cost", dir: "asc"), headers: FRAME

    assert_equal [ ref_of(quake) ], collection_refs
    assert_select ".deck-collection__heading", "All your cards · 1"
    assert_select "input[type=hidden][form=deck-filters][name=sort][value=cost]"
    assert_select ".sort__option[href=?]", deck_collection_path(locale: :en, token: deck.token, sort: "defence", dir: "desc", q: "quA")

    get deck_collection_path(locale: :en, token: deck.token, q: "nothing like it"), headers: FRAME
    assert_empty collection_refs
    assert_select ".deck-collection__empty", "Nothing matches these filters."
  end

  test "an edition with no duel values never enters the collection" do
    _season, (unranked,) = published_cards(1)
    hold(@player, unranked)
    card = ranked_cards(@player, 1).sole
    deck = create_deck
    sign_in(@player)

    get deck_collection_path(locale: :en, token: deck.token), headers: FRAME

    assert_equal [ ref_of(card) ], collection_refs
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

  test "each change saves in JSON: renamed, a card put in a place, moved, then taken out" do
    cards = ranked_cards(@player, 2)
    sign_in(@player)

    deck = create_deck
    patch deck_path(locale: :en, token: deck.token), params: { name: "Vieux" }, **json
    assert_equal({ "name" => "Vieux" }, response.parsed_body)

    patch deck_swap_path(locale: :en, token: deck.token), params: { slot: 1, ref: ref_of(cards.first) }, **json
    assert_equal [ ref_of(cards.first) ] + [ nil ] * 7, response.parsed_body["places"]

    patch deck_swap_path(locale: :en, token: deck.token), params: { slot: 2, ref: ref_of(cards.second) }, **json
    patch deck_move_path(locale: :en, token: deck.token), params: { from: 2, to: 1 }, **json
    assert_equal [ ref_of(cards.second), ref_of(cards.first) ] + [ nil ] * 6, response.parsed_body["places"]

    patch deck_swap_path(locale: :en, token: deck.token), params: { slot: 1, ref: "" }, **json
    assert_equal [ nil, ref_of(cards.first) ] + [ nil ] * 6, response.parsed_body["places"]
    assert_equal 0, reserved_of(@player, cards.first)
  end

  test "a refused change answers 422 with its code and message in the page's language" do
    first = ranked_cards(@player, 1).sole
    second = second_editions([ first ]).sole
    hold(@player, second)
    rank([ second ])
    deck = create_deck(name: "Vieux")
    create_deck(name: "Confidentiels")
    Game::SwapDeckCard.new.call(player: @player, token: deck.token, slot: 1, card_season_id: first).value!
    sign_in(@player)

    patch deck_swap_path(locale: :fr, token: deck.token), params: { slot: 2, ref: ref_of(second) }, **json
    assert_refusal(:unprocessable_content, "game_already_in_deck", "Ce jeu est déjà dans le deck.")

    patch deck_swap_path(locale: :en, token: deck.token), params: { slot: 2, ref: ref_of(second) }, **json
    assert_refusal(:unprocessable_content, "game_already_in_deck", "This game is already in the deck.")

    patch deck_swap_path(locale: :en, token: deck.token), params: { slot: 9, ref: ref_of(second) }, **json
    assert_refusal(:unprocessable_content, "place_not_found", "This place does not exist.")

    patch deck_move_path(locale: :en, token: deck.token), params: { from: 1, to: 0 }, **json
    assert_refusal(:unprocessable_content, "place_not_found", "This place does not exist.")

    patch deck_path(locale: :fr, token: deck.token), params: { name: "confidentiels" }, **json
    assert_equal({ "name" => "confidentiels 2" }, response.parsed_body)

    patch deck_swap_path(locale: :en, token: deck.token), params: { slot: 2, ref: "nowhere:9" }, **json
    assert_refusal(:unprocessable_content, "card_not_owned", "You do not own this card.")
  end

  test "a token no deck holds is not found" do
    sign_in(@player)

    patch deck_path(locale: :en, token: "1" * 24), params: { name: "Vieux" }, **json
    assert_response :not_found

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

    patch deck_swap_path(locale: :en, token: deck.token), params: { slot: 1, ref: "portal:1" }, **json
    assert_response :forbidden

    patch deck_move_path(locale: :en, token: deck.token), params: { from: 1, to: 2 }, **json
    assert_response :forbidden

    get deck_collection_path(locale: :en, token: deck.token), headers: FRAME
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
      with_counting_rate_limit(DeckPlacesController) do
        30.times { |index| patch deck_path(locale: :fr, token: deck.token), params: { name: "Nom #{index}" }, **json }
        15.times do
          patch deck_swap_path(locale: :fr, token: deck.token), params: { slot: 1, ref: ref_of(card) }, **json
          patch deck_swap_path(locale: :fr, token: deck.token), params: { slot: 1, ref: "" }, **json
        end
        assert_response :success

        patch deck_move_path(locale: :fr, token: deck.token), params: { from: 1, to: 2 }, **json
        assert_refusal(:too_many_requests, "throttled", throttled)
        patch deck_path(locale: :fr, token: deck.token), params: { name: "Trop" }, **json
        assert_refusal(:too_many_requests, "throttled", throttled)
        assert_equal "Nom 29", deck.reload.name
        assert_equal 0, Game::DeckCard.count
      end
    end
  end
end
