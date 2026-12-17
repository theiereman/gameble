require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/counting_rate_limit"
require_relative "../support/decks"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/lanes_in_force"

# The deck editor's addresses: the editor of a deck by its token or of a new deck, the collection page by page, the save
# of the name and the eight places at once with its refusals, the deletion, the owner alone let in, and sixty saves a minute.
class DecksControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include CountingRateLimit
  include Decks
  include Friendships
  include LanesInForce

  FRAME = { "Turbo-Frame" => "collection-results" }.freeze

  setup do
    @player = accounts_players(:player)
  end

  def json = { as: :json }

  def collection_refs = css_select(".deck-entry__button").map { it["data-ref"] }

  def create_deck(name: nil, player: @player) = new_deck(player, name:)

  def places(*card_season_ids) = card_season_ids.map { ref_of(it) } + [ "" ] * (Game::DeckLimits.places - card_season_ids.size)

  def stored(deck) = Game::DeckCard.where(deck_id: deck.id).order(:slot).pluck(:card_season_id)

  def save_deck(name: "Deck", cards: [])
    deck = create_deck(name:)
    Game::SaveDeck.new.call(player: @player, token: deck.token, name:, places: cards + [ nil ] * (Game::DeckLimits.places - cards.size)).value!
  end

  def editor_cards = ranked_cards(@player, 10, titles: Array.new(10) { format("Game %02d", it + 1) })

  test "the editor of a deck of eight ready cards is the markup the script is mounted on" do
    cards = editor_cards
    give_duel_values(cards.last, attack: 10, defence: 5)
    twin = second_editions([ cards.second ]).sole
    hold(@player, twin)
    rank([ twin ])
    deck = save_deck(name: "Vieux", cards: cards.first(8))
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)

    assert_select ".deck-formation__credits", "Cost 72 / 85"
    assert_html_fixture "deck_editor", "#deck-editor"
  end

  test "a deck over the budget opens with its excess left to the script, and saves once back within it" do
    cards = editor_cards
    deck = save_deck(name: "Vieux", cards: cards.first(8))
    give_duel_values(cards.first(7), attack: 8, defence: 3)
    give_duel_values(cards[7], attack: 10, defence: 3)
    give_duel_values(cards.last(2), attack: 2, defence: 1)
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)

    assert_select "[data-deck-editor-target=over][hidden]"
    get decks_path(locale: :en)
    assert_select ".deck-row__note--over", "Over budget · 98 / 85"
    assert_select ".deck-row__excess", "13 points to remove"
    assert_select ".deck-row__cost", 0

    patch deck_path(locale: :en, token: deck.token), params: { name: "Vieux", places: places(cards[9], *cards[1..6], cards[8]) }
    follow_redirect!
    get decks_path(locale: :en)

    assert_select ".deck-row__cost", "78 / 85 credits"
    assert_select ".deck-row__note--over", 0
  end

  test "a trade that takes a deck's last copy of a game leaves it a card short, unless another edition is held" do
    cards = editor_cards
    short = save_deck(name: "Short", cards: cards.first(8))
    other = second_editions([ cards.second ]).sole
    rank([ other ])
    hold(@player, other)
    friend = accounts_players(:moderator)
    make_friends(@player, friend)
    offer = ranked_cards(friend, 1).sole
    trade = Game::ProposeTrade.new.call(player: friend, recipient: @player, offer: { offer => 1 }, request: { cards.first => 1, cards.second => 1 }).value!
    Game::AcceptTrade.new.call(player: @player, trade_id: trade.id, revision: trade.revision).value!
    sign_in(@player)

    get deck_path(locale: :en, token: short.token)

    assert_select ".deck-places__place[data-filled]", 7
    assert_select ".deck-place[data-ref=?]", ref_of(cards.first), 0
  end

  test "a save of a game deck takes its tag away from the list" do
    ranked_cards(@player, 9)
    Game::CreateGameDecks.new.call(player: @player).value!
    deck = Game::Deck.where(player_id: @player.id).order(:id).first
    sign_in(@player)
    get deck_path(locale: :fr, token: deck.token)
    fielded = css_select("form.deck-save input[name='places[]']").map { it["value"].to_s }.compact_blank

    patch deck_path(locale: :fr, token: deck.token),
      params: { name: deck.name, places: fielded.drop(1) + [ "" ] * (Game::DeckLimits.places - fielded.size + 1) }
    follow_redirect!
    get decks_path(locale: :fr)

    assert_select ".deck-row", 3
    assert_select ".deck-row__note", { text: "Créé par le jeu", count: 2 }
    assert_not_nil deck.reload.edited_at
  end

  test "a visitor is sent to sign in, and refused a save" do
    get new_deck_path(locale: :en)
    assert_redirected_to home_path(locale: :en)

    post decks_path(locale: :en), params: { name: "Vieux" }, **json
    assert_response :unauthorized
    assert_equal 0, Game::Deck.count
  end

  test "a deck's editor shows its twelve places, the budget and the name, and writes nothing" do
    cards = ranked_cards(@player, 2, titles: [ "Quake", "Doom" ])
    deck = save_deck(name: "Vieux briscards", cards: [ cards.first ])
    sign_in(@player)

    assert_no_difference -> { Game::Deck.count + Game::DeckCard.count } do
      get deck_path(locale: :en, token: deck.token)
    end

    assert_response :success
    assert_select ".deck-places__place", 12
    assert_select ".deck-places__place[data-empty=optional]", 4
    assert_select ".deck-places__place:first-child .deck-place[data-ref=?][aria-label=?]", ref_of(cards.first), "Quake, cost 9"
    assert_select ".deck-places__place:nth-child(2) .deck-place[data-ref=''][aria-label=?]", "Empty place, to complete"
    assert_select ".deck-places__place:nth-child(9) .deck-place[data-ref=''][aria-label=?]", "Empty place, optional"
    assert_select ".deck-formation__credits", "Cost 9 / 85"
    assert_select ".deck-credits, .deck-run, .deck-formation__undo, .deck-place__number, .deck-queue__zone", 0
    assert_select "form.deck-save[action=?] #deck-name[value=?]", deck_path(locale: :en, token: deck.token), "Vieux briscards"
    assert_select "form.deck-save input[type=hidden][name='places[]']", 12
    assert_select "form.deck-save input[name='places[]'][value=?]", ref_of(cards.first)
    assert_select "form.deck-save a.button", 0
    assert_select ".deck-sheet__name", "Vieux briscards"
    assert_select ".deck-radar, .deck-figures, [data-deck-move], .deck-queue__zone-name", 0
    assert_select ".deck-editor__tag[hidden]", 1
    assert_select "#delete-deck", 1
    assert_select "turbo-frame#collection-results:not([src]) .deck-entry__button", 2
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
    assert_select ".deck-place[data-ref='']", 4
    assert_select ".deck-places__place[data-filled]", 8
    assert_select ".deck-formation__credits", /\ACoût \d+ \/ 85\z/
  end

  test "the collection comes page by page, sorted, each edition with its cost and no database id, for a player only" do
    cards = ranked_cards(@player, DeckEditor::PAGE_SIZE + 1)
    Catalog::CardSeason.where(id: cards.last).update_all(duel_attack: 9, duel_defence: 5)
    get deck_collection_path(locale: :en), headers: FRAME
    assert_redirected_to home_path(locale: :en)
    sign_in(@player)

    get deck_collection_path(locale: :en)
    assert_redirected_to duels_path(locale: :en)

    get deck_collection_path(locale: :en), headers: FRAME
    assert_response :success
    assert_equal DeckEditor::PAGE_SIZE, collection_refs.size
    assert_equal ref_of(cards.last), collection_refs.first
    assert_select ".deck-entry__button[data-ref=?][data-cost='15']", ref_of(cards.last)
    assert_select ".card__cost", { text: "Cost 15", count: 1 }
    assert_select "turbo-frame#collection-results[data-controller=next-page] #deck-collection-pages[data-next-page-target=pages] a[rel=next][href=?]",
      deck_collection_path(locale: :en, sort: "attack", dir: "desc", page: 2)
    assert_select ".deck-entry__button[tabindex='0']", 1
    assert_select ".sort__option[aria-current=true]", "Attack, high first"
    assert_no_match(/data-[a-z-]*id="\d+"/, response.body)

    get deck_collection_path(locale: :en, page: 2, sort: "cost", dir: "asc"), as: :turbo_stream
    assert_equal 1, collection_refs.size
    assert_select "turbo-stream[action=append][target=deck-collection-entries]", 1
    assert_select "turbo-stream[action=replace][target=deck-collection-pages] template nav#deck-collection-pages[hidden]", 1
  end

  test "the collection is narrowed by rarity, value ranges and the credits left, over every page" do
    cards = ranked_cards(@player, DeckEditor::PAGE_SIZE + 3)
    give_duel_values(cards.last(2), attack: 9, defence: 5)
    Catalog::CardSeason.where(id: cards).update_all(rarity: "common")
    Catalog::CardSeason.where(id: [ cards.first, cards.last ]).update_all(rarity: "epic")
    sign_in(@player)

    get deck_collection_path(locale: :en, rarity: [ "epic" ], sort: "cost"), headers: FRAME
    assert_equal [ ref_of(cards.last), ref_of(cards.first) ], collection_refs
    assert_select "#collection-results-status", "2 cards shown."

    get deck_collection_path(locale: :en, min_attack: "9", max_defence: "10", min_cost: "", max_cost: "nope"), headers: FRAME
    assert_equal cards.last(2).map { ref_of(it) }.sort, collection_refs.sort

    get deck_collection_path(locale: :en, min_attack: "1", max_attack: "10", min_cost: "2", max_cost: "16"), headers: FRAME
    assert_select "#deck-collection-pages a[rel=next][href=?]", deck_collection_path(locale: :en, sort: "attack", dir: "desc", page: 2)

    get deck_collection_path(locale: :en, fits: "1", credits: "9"), headers: FRAME
    assert_equal DeckEditor::PAGE_SIZE, collection_refs.size
    assert_select "#deck-collection-pages a[rel=next][href=?]",
      deck_collection_path(locale: :en, sort: "attack", dir: "desc", page: 2, fits: "1", credits: 9)
    assert_select ".sort__option[href=?]", deck_collection_path(locale: :en, sort: "cost", dir: "asc", fits: "1", credits: 9)
    assert_select "input[type=hidden][form=deck-filters][name=sort][value=attack]"

    get deck_collection_path(locale: :en, fits: "1", credits: "9", page: 2), as: :turbo_stream
    assert_equal 1, collection_refs.size

    get deck_collection_path(locale: :fr, min_cost: "99"), headers: FRAME
    assert_empty collection_refs
    assert_select ".empty-state, .deck-collection__none", text: /Aucune carte ne correspond à ces filtres/
    assert_select "#collection-results-status", "Aucune carte affichée."
  end

  test "the editor draws its filters with the credits left, outside the save form" do
    cards = ranked_cards(@player, 2)
    deck = save_deck(cards: [ cards.first ])
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)

    assert_select "form#deck-filters[role=search][action=?]", deck_collection_path(locale: :en)
    assert_select "form#deck-filters input[name=credits][value='76']"
    assert_select "form#deck-filters input[name='rarity[]']", 5
    assert_select "form#deck-filters input[type=range]", 6
    assert_select "input[type=range][name=min_cost][min='2'][max='16'][value='2'][aria-label=?]", "Cost, minimum"
    assert_select "input[type=range][name=max_defence][min='2'][max='10'][step='2'][value='10'][aria-label=?]", "Defence, maximum"
    assert_html_fixture "deck_filters", "form#deck-filters"
    assert_select "form.deck-save form", 0
    assert_select "[style]", 0
  end

  test "an edition with no duel values never enters the collection" do
    _season, (unranked,) = published_cards(1)
    hold(@player, unranked)
    card = ranked_cards(@player, 1).sole
    sign_in(@player)

    get deck_collection_path(locale: :en), headers: FRAME

    assert_equal [ ref_of(card) ], collection_refs
  end

  test "with three decks and no slot bought a new deck is refused back on Duels" do
    3.times { create_deck }
    sign_in(@player)

    get new_deck_path(locale: :fr)

    assert_redirected_to duels_path(locale: :fr)
    assert_equal I18n.t("errors.game.too_many_decks", locale: :fr), flash[:alert]
  end

  test "a new deck opens the editor empty and writes nothing; its save creates the deck and lands on Duels" do
    cards = ranked_cards(@player, 2)
    sign_in(@player)

    assert_no_difference -> { Game::Deck.count + Game::DeckCard.count } do
      get new_deck_path(locale: :en)
    end
    assert_response :success
    assert_select "form.deck-save[action=?][method=post] #deck-name[value='']", decks_path(locale: :en)
    assert_select ".deck-places__place[data-filled]", 0
    assert_select ".deck-formation__credits", "Cost 0 / 85"
    assert_select "#delete-deck, [data-dialog-opener-dialog-value=delete-deck]", 0
    assert_select "[style]", 0

    assert_difference -> { Game::Deck.count }, 1 do
      post decks_path(locale: :en), params: { name: "Vieux", places: places(cards.second, cards.first) }
    end
    assert_redirected_to duels_path(locale: :en)
    assert_response :see_other
    assert_equal "Deck saved.", flash[:notice]
    assert_equal [ cards.second, cards.first ], stored(Game::Deck.find_by!(name: "Vieux"))
  end

  test "a save writes the name and the places in order and lands on Duels; an unchanged save writes nothing" do
    cards = ranked_cards(@player, 2)
    deck = save_deck(name: "Vieux", cards: [ cards.first ])
    sign_in(@player)

    patch deck_path(locale: :fr, token: deck.token), params: { name: "Nouveaux", places: places(cards.second, cards.first) }

    assert_redirected_to duels_path(locale: :fr)
    assert_equal "Deck enregistré.", flash[:notice]
    assert_equal [ "Nouveaux", [ cards.second, cards.first ] ], [ deck.reload.name, stored(deck) ]

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      patch deck_path(locale: :fr, token: deck.token), params: { name: "Nouveaux", places: places(cards.second, cards.first) }
    end
    assert_redirected_to duels_path(locale: :fr)
  end

  test "a refused save shows the editor again with its reason and the draft as sent, and writes nothing" do
    first = ranked_cards(@player, 1).sole
    second = second_editions([ first ]).sole
    hold(@player, second)
    rank([ second ])
    deck = save_deck(name: "Vieux")
    sign_in(@player)

    assert_no_difference -> { Game::DeckCard.count + Rails.configuration.event_store.read.count } do
      patch deck_path(locale: :fr, token: deck.token), params: { name: "Brouillon", places: places(first, second) }
    end

    assert_response :unprocessable_content
    assert_select "#deck-save-refusal", "Ce jeu est déjà dans le deck."
    assert_select "#deck-name[value=?]", "Brouillon"
    assert_select ".deck-sheet__name", "Brouillon"
    assert_select "form.deck-save input[name='places[]'][value=?]", ref_of(first)
    assert_select "#deck-editor[data-deck-editor-unsaved-value=true]"
    assert_equal "Vieux", deck.reload.name

    patch deck_path(locale: :en, token: deck.token), params: { name: "", places: places }
    assert_select "#deck-save-refusal", "Name the deck."

    patch deck_path(locale: :en, token: deck.token), params: { name: "Vieux", places: [ "nowhere:9" ] + [ "" ] * 7 }
    assert_select "#deck-save-refusal", "You do not own this card."

    patch deck_path(locale: :en, token: deck.token), params: { name: "Vieux", places: places.first(7) }
    assert_select "#deck-save-refusal", "This place does not exist."
  end

  test "over the budget the save is refused with the budget's reason" do
    cards = ranked_cards(@player, 7)
    Catalog::CardSeason.where(id: cards).update_all(duel_attack: 10, duel_defence: 5)
    deck = save_deck
    sign_in(@player)

    patch deck_path(locale: :en, token: deck.token), params: { name: "Deck", places: places(*cards) }

    assert_response :unprocessable_content
    assert_select "#deck-save-refusal", "Too expensive for the budget of 85."
    assert_select "#deck-save-over[hidden]", "Too expensive for the budget of 85."
    assert_empty stored(deck)
  end

  test "a token no deck holds is not found" do
    sign_in(@player)

    patch deck_path(locale: :en, token: "1" * 24), params: { name: "Vieux", places: places }
    assert_response :not_found

    get deck_path(locale: :en, token: "1" * 24)
    assert_response :not_found
  end

  test "another player's deck is forbidden to every address" do
    deck = create_deck(player: accounts_players(:moderator))
    sign_in(@player)

    get deck_path(locale: :en, token: deck.token)
    assert_response :forbidden

    patch deck_path(locale: :en, token: deck.token), params: { name: "Mien", places: places }
    assert_response :forbidden
    assert_equal deck.name, deck.reload.name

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

  test "saves share sixty a minute, the sixty-first sent back to Duels" do
    deck = create_deck
    sign_in(@player)

    with_counting_rate_limit(DecksController) do
      60.times { |index| patch deck_path(locale: :fr, token: deck.token), params: { name: "Nom #{index}", places: places } }
      assert_redirected_to duels_path(locale: :fr)

      patch deck_path(locale: :fr, token: deck.token), params: { name: "Trop", places: places }
      assert_redirected_to duels_path(locale: :fr)
      assert_equal "Trop de changements en une minute. Réessayez dans un instant.", flash[:alert]
      assert_equal "Nom 59", deck.reload.name
    end
  end
end
