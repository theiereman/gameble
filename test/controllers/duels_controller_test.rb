require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"
require_relative "../support/live_duels"
require_relative "../support/duels"
require_relative "../support/market"
require_relative "../support/supporters"

# GET /:locale/duels: the DUELS tab's root, the challenge block above the player's decks in creation order, each a link
# to its editor with its twelve covers, and the way to a new deck while fewer than five. GET /:locale/duels/:token: a
# duel's board, for the players holding its seats only.
class DuelsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Decks
  include LiveDuels
  include Duels
  include MarketSettings
  include Supporters

  setup do
    @player = accounts_players(:player)
  end

  def create_deck(name) = Game::CreateDeck.new.call(player: @player, name:).value!

  def fill(deck, card_season_ids)
    card_season_ids.each.with_index(1) do |card_season_id, slot|
      Game::DeckCard.create!(deck:, slot:, card_season_id:, card_id: Catalog::CardSeason.where(id: card_season_id).pick(:card_id))
    end
  end

  def rows = css_select("ul.duel-decks__list > li > a.deck-row")

  test "a visitor is sent to the landing" do
    get duels_path(locale: :fr)

    assert_redirected_to home_path(locale: :fr)
  end

  test "no deck: the heading and the way to a new deck alone" do
    sign_in(@player)

    get duels_path(locale: :fr)

    assert_response :success
    assert_select "title", /Duels/
    assert_select "main h1", "Duels"
    assert_select "h2#duel-decks-heading[tabindex='-1']" do
      assert_select "[aria-hidden=true]", "Mes decks · 0 / 3"
      assert_select ".visually-hidden", "Mes decks, 0 sur 3"
    end
    assert_select ".duel-decks__list .deck-row", 0
    assert_select "a.deck-new[href='/fr/duels/decks/new'] .deck-new__label", "Nouveau deck"
    assert_select ".duel-decks__full", 0
    assert_select ".duel-decks[data-row-focus-landing-value]", 0
  end

  test "the decks in creation order, a full one and a draft, each named, its covers hidden and lazy, the empty slots dashed" do
    ids = published_cards(12).last
    full = create_deck("Vieux briscards")
    draft = create_deck("Brouillon")
    fill(full, ids)
    fill(draft, ids.first(9))
    sign_in(@player)

    get duels_path(locale: :fr)

    assert_select "#duel-decks-heading [aria-hidden=true]", "Mes decks · 2 / 3"
    assert_equal [ "/fr/duels/decks/#{full.token}", "/fr/duels/decks/#{draft.token}" ], rows.pluck("href")
    assert_equal [ "Vieux briscards, 12 cartes", "Brouillon, brouillon, 9 sur 12" ],
      rows.map { |row| row.css(".deck-row__name, .deck-row__head > .visually-hidden").map(&:text).join }
    assert_equal [ nil, "9 / 12" ], rows.map { it.at_css(".deck-row__count[aria-hidden=true]")&.text }
    rows.each do |row|
      assert row.at_css(".deck-row__covers[aria-hidden=true]")
      assert_equal 12, row.css(".deck-row__cover").size
    end
    assert_equal 12, rows.first.css("img.deck-row__art[alt=''][loading=lazy]").size
    assert_equal [ 9, 3 ], [ rows.last.css("img.deck-row__art").size, rows.last.css(".deck-row__cover--empty").size ]
    assert_select "a.deck-new[href='/fr/duels/decks/new']", 1
  end

  test "a filled slot whose card cannot be shown is drawn as an empty cell, still counted" do
    ids = published_cards(12).last
    fill(create_deck("Vieux briscards"), ids)
    Catalog::CardSeason.where(id: ids.first).update_all(rarity: nil)
    sign_in(@player)

    get duels_path(locale: :en)

    row = rows.sole
    assert_equal [ 11, 1 ], [ row.css("img.deck-row__art").size, row.css(".deck-row__cover--empty").size ]
    assert_empty row.css("img:not([src])")
    assert_nil row.at_css(".deck-row__count")
  end

  test "three decks and no slot bought: no way to a fourth, the line that says so instead" do
    3.times { |index| create_deck("Deck #{index + 1}") }
    sign_in(@player)

    get duels_path(locale: :en)

    assert_equal 3, rows.size
    assert_select "#duel-decks-heading [aria-hidden=true]", "My decks · 3 / 3"
    assert_select "#duel-decks-heading .visually-hidden", "My decks, 3 of 3"
    assert_select "a[href='/en/duels/decks/new']", 0
    assert_select ".duel-decks__full", "Five decks at most: delete one to make another."
  end

  test "three decks with a slot price: + NEW DECK opens the slot purchase, described by its price; five decks: the line again" do
    open_market!
    3.times { |index| create_deck("Deck #{index + 1}") }
    sign_in(@player)

    get duels_path(locale: :en)

    assert_select ".duel-decks[data-controller='row-focus purchase-dialog'] dialog#slot-purchase-dialog"
    assert_select "a.deck-new[href='/en/slots/decks/4'][aria-haspopup=dialog][aria-describedby=deck-slot-price][data-action='purchase-dialog#open']"
    assert_select "#duel-decks-heading + p#deck-slot-price", text: /\AFree slots taken: the next one costs\s+1,000\s*\.\z/
    assert_select ".duel-decks__full", 0

    Game::CapacitySlot.create!(player_id: @player.id, kind: "deck", bought: 2)
    2.times { |index| create_deck("Deck #{index + 4}") }
    get duels_path(locale: :en)

    assert_select "a.deck-new, #deck-slot-price, #slot-purchase-dialog", 0
    assert_select ".duel-decks__full", "Five decks at most: delete one to make another."
  end

  test "the DUELS tab's root: top-level with the player menu, the tab current as the page, no style and no ids" do
    deck = create_deck("Vieux briscards")
    sign_in(@player)

    get duels_path(locale: :en)

    assert_select ".top-bar--top-level", 1
    assert_select ".top-bar__phone-back", 0
    assert_select ".top-bar__title", "Duels"
    assert_select ".tab-bar a.tab-bar__tab[href='/en/duels'][aria-current=page]", 1
    assert_select ".tab-bar a.tab-bar__tab[aria-current]", 1
    assert_select "[style]", 0
    assert_no_match(/\b#{deck.id}\b/, css_select("main").to_html.scan(/(?:href|id|data-[\w-]+)="[^"]*"/).join(" "))
  end

  test "a player sees only their own decks" do
    Game::CreateDeck.new.call(player: accounts_players(:moderator), name: "Pas le mien").value!
    sign_in(@player)

    get duels_path(locale: :en)

    assert_empty rows
  end

  test "a duel is shown to the players holding its seats only" do
    hugo = accounts_players(:moderator)
    befriend(@player, hugo)
    complete_deck(@player, "Lea")
    complete_deck(hugo, "Hugo")
    duel = start_duel(@player, hugo)

    get duel_path(locale: :en, token: duel.token)
    assert_redirected_to home_path(locale: :en)

    sign_in(accounts_players(:administrator))
    get duel_path(locale: :en, token: duel.token)
    assert_response :forbidden

    get duel_path(locale: :en, token: "Zz" * 12)
    assert_response :forbidden
  end

  def finished_duel(result, challenger: @player, opponent: accounts_players(:moderator), scores: [ 6, 4 ], ended_at: Time.current)
    duel = active_duel
    duel.assign_attributes(state: "finished", result:, ended_at:, challenger_score: scores.first, opponent_score: scores.last)
    duel.save!
    { "challenger" => challenger, "opponent" => opponent }.each do |role, player|
      Game::DuelSeat.create!(duel:, role:, player_id: player.id, status: "left")
    end
    duel
  end

  test "the record and the last results, each named by its outcome and score, opening its result" do
    accounts_players(:moderator).update!(persona_name: "Hugo")
    won = finished_duel("challenger", ended_at: 2.hours.ago)
    lost = finished_duel("challenger", challenger: accounts_players(:moderator), opponent: @player, ended_at: 1.hour.ago)
    sign_in(@player)

    get duels_path(locale: :en)

    assert_select ".duel-record .duel-record__line", "Duels: 1 win, 1 loss, 0 draws"
    assert_select ".duel-record .duel-record__figure", 3
    assert_select ".duel-record a", 0
    assert_select "h2#duel-history-heading", "Recent duels"
    names = css_select(".duel-history__row .visually-hidden").map(&:text)
    assert_equal [ "Loss against Hugo, 4 to 6", "Win against Hugo, 6 to 4" ], names
    assert_equal [ "/en/duels/#{lost.token}", "/en/duels/#{won.token}" ], css_select(".duel-history__row").map { it["href"] }
    assert_select "[style]", 0

    get duels_path(locale: :fr)

    assert_select ".duel-record__line", "Duels : 1 victoire, 1 défaite, 0 égalité"
    assert_select ".duel-history__row .visually-hidden", "Défaite contre Hugo, 4 à 6"
  end

  test "no duel: a zero record and no recent duels group" do
    sign_in(@player)

    get duels_path(locale: :en)

    assert_select ".duel-record__line", "Duels: 0 wins, 0 losses, 0 draws"
    assert_select ".duel-history", 0
  end

  test "the history keeps ten rows, and an opponent who left the game reads anonymous" do
    banned = accounts_players(:moderator)
    12.times { finished_duel("challenger", opponent: banned) }
    banned.update!(banned_at: Time.current)
    sign_in(@player)

    get duels_path(locale: :en)

    assert_select ".duel-history__row", 10
    assert_select ".duel-history__row .visually-hidden", text: "Win against An anonymous player, 6 to 4", count: 10
    assert_select ".duel-history__row [aria-hidden=true] .player-name--anonymous", 10
  end

  test "a finished duel's result opens for its two seats and not for a third player" do
    hugo = accounts_players(:moderator)
    befriend(@player, hugo)
    complete_deck(@player, "Lea")
    complete_deck(hugo, "Hugo")
    duel = start_duel(@player, hugo)
    10.times { play_round(duel) }
    sign_in(accounts_players(:administrator))

    get duel_path(locale: :en, token: duel.token)

    assert_response :forbidden

    delete session_path(locale: :en)
    sign_in(hugo)
    get duel_path(locale: :en, token: duel.token)

    assert_response :success
    assert_select "#duel-result-heading"
    get duels_path(locale: :en)

    assert_select ".duel-history__row[href='/en/duels/#{duel.token}']", 1
  end

  test "a supporter opponent carries the VIP badge after their name in the last results; anyone else none" do
    hugo = accounts_players(:moderator).tap { it.update!(persona_name: "Hugo") }
    accounts_players(:administrator).update!(persona_name: "Lea")
    grant_supporter(hugo)
    finished_duel("challenger", opponent: hugo, ended_at: 2.hours.ago)
    finished_duel("challenger", opponent: accounts_players(:administrator), ended_at: 1.hour.ago)
    sign_in(@player)

    get duels_path(locale: :en)

    names = css_select(".duel-history__name").map { [ it.at_css(".player-name").text, it.at_css(".supporter-badge.supporter-badge--compact").present? ] }
    assert_equal [ [ "Lea", false ], [ "Hugo", true ] ], names
  end

end
