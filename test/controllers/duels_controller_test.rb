require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"
require_relative "../support/live_duels"
require_relative "../support/duels"
require_relative "../support/market"
require_relative "../support/supporters"
require_relative "../../app/domains/game/test/support/shooting_rules_in_force"

# GET /:locale/duels: the DUELS tab's root, the challenge block above the player's decks in creation order, each a link
# to its editor with its eight thumbnails, and the way to a new deck while fewer than five. GET /:locale/duels/:token: a
# duel's board, for the players holding its seats only.
class DuelsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Decks
  include LiveDuels
  include Duels
  include MarketSettings
  include Supporters
  include ShootingRulesInForce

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

  test "the decks in creation order, a game deck and an incomplete edited one, each named with its credits, figures, cards and note" do
    ids = ranked_cards(@player, 8)
    I18n.with_locale(:fr) { Game::CreateGameDecks.new.call(player: @player).value! }
    game = Game::Deck.find_by!(player_id: @player.id, recipe: "stars")
    sign_in(@player)
    get duels_path(locale: :fr)
    assert_equal 3, rows.size
    assert_equal [ "Les stars", "Les cultes", "L'équilibré" ], rows.map { it.at_css(".deck-row__name").text }
    assert_equal "/fr/duels/decks/#{game.token}", rows.first["href"]
    assert_equal ", 72 crédits sur 85", rows.first.at_css(".deck-row__head > .visually-hidden").text
    assert_equal "72 / 85 crédits", rows.first.at_css(".deck-row__cost[aria-hidden=true]").text
    assert_equal "72 / 85", rows.first.at_css(".deck-row__credits").text
    assert_equal "Créé par le jeu", rows.first.at_css(".deck-row__note[aria-hidden=true]").text.strip
    assert_equal [ "Chance de toucher", "Dégâts moyens", "Chance d'esquiver", "Défense" ],
      rows.first.css(".deck-row__stats[aria-hidden=true] .deck-row__stat > span").map(&:text)
    assert_match(/\A, chance de toucher \d+\u00A0%, dégâts moyens \d+,\d, chance d'esquiver \d+\u00A0%, défense \d+,\d\z/,
      rows.first.at_css(".deck-row__info > .visually-hidden").text)
    assert_not rows.first.classes.include?("deck-row--incomplete")
    assert_equal 8, rows.first.css(".deck-row__cover[data-rarity]").size
    assert_equal 8, rows.first.css("img.deck-row__art[alt=''][loading=lazy]").size
    assert_equal 8, rows.first.css(".deck-row__duel").size
    assert_match(/\AATQ \d+\z/, rows.first.at_css(".deck-row__duel > span").text)
    assert_select "#duel-decks-heading [aria-hidden=true]", "Mes decks · 3 / 3"

    Game::Deck.where(player_id: @player.id).delete_all
    draft = create_deck("Brouillon")
    fill(draft, ids.first(5))
    draft.update!(edited_at: Time.current)

    get duels_path(locale: :fr)

    assert_equal ", 45 crédits sur 85, à compléter, 5 sur 8", rows.sole.at_css(".deck-row__head > .visually-hidden").text
    assert_equal "À compléter · 5 / 8", rows.sole.at_css(".deck-row__note").text.strip
    assert_includes rows.sole.classes, "deck-row--incomplete"
    assert_equal [ 5, 3 ], [ rows.sole.css("img.deck-row__art").size, rows.sole.css(".deck-row__cover--empty").size ]
    assert_select "a.deck-new[href='/fr/duels/decks/new']", 1
  end

  test "the way to My decks carries the count and the decks left to complete, and opens them on their own screen" do
    create_deck("Brouillon")
    sign_in(@player)

    get duels_path(locale: :fr)

    assert_select ".duels__actions a.duel-decks-link[href='/fr/duels/decks']" do
      assert_select ".duel-decks-link__title", "Mes decks · 1 / 3"
      assert_select ".duel-decks-link__note", "1 à compléter"
    end

    get decks_path(locale: :fr)

    assert_response :success
    assert_select ".top-bar__title", "Mes decks"
    assert_select ".top-bar__phone-back[href='/fr/duels']"
    assert_select "#duel-decks-heading [aria-hidden=true]", "1 / 3"
    assert_equal [ "Brouillon" ], rows.map { it.at_css(".deck-row__name").text }
    assert_select "a.deck-new[href='/fr/duels/decks/new']", 1
  end

  test "a visitor has no decks screen" do
    get decks_path(locale: :en)

    assert_redirected_to home_path(locale: :en)
  end

  test "a deferred duel waiting in French reads the time left" do
    hugo = accounts_players(:moderator)
    befriend_online(@player, hugo)
    complete_deck(@player, "Mine")
    complete_deck(hugo, "Theirs")
    under_shooting_rules { Game::ChallengeFriend.new.call(player: @player, friend_token: hugo.token, days: 2).value! }
    sign_in(@player)

    get duels_path(locale: :fr)

    assert_select ".duel-choice__detail", "Il reste 2 jours"
  end

  test "fewer than eight ranked games: the list says no deck can be built" do
    ranked_cards(@player, 3)
    sign_in(@player)

    get duels_path(locale: :en)

    assert_select ".duel-decks__none", /8 different games/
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
    befriend_online(@player, hugo)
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

    assert_select "h2#duel-record-heading", "Duel summary"
    assert_select ".duel-record .duel-record__line", "Duels: 0 wins, 0 losses, 0 draws"
    assert_select ".duel-record .duel-record__figure", 3
    assert_equal %w[0 0%], css_select(".duel-record__body[aria-hidden=true] .duel-record__big").map(&:text)
    assert_select ".duel-record__segment[data-kind=none]", DuelsHelper::RECORD_SEGMENTS
    assert_select ".duel-record a", 0
    assert_select "h2#duel-history-heading", "Recent duels"
    names = css_select(".duel-history__row .visually-hidden").map(&:text)
    assert_equal [ "Loss against Hugo", "Win against Hugo" ], names
    assert_equal [ "/en/duels/#{lost.token}", "/en/duels/#{won.token}" ], css_select(".duel-history__row").map { it["href"] }
    assert_select "[style]", 0

    get duels_path(locale: :fr)

    assert_select ".duel-record__line", "Duels : 0 victoire, 0 défaite, 0 égalité"
    assert_select ".duel-history__row .visually-hidden", "Défaite contre Hugo"
  end

  test "the last results hold finished duels of both rules versions, newest first" do
    old = finished_duel("challenger", ended_at: 2.hours.ago)
    friend = accounts_players(:moderator)
    befriend_online(@player, friend)
    complete_deck(@player, "Mine")
    complete_deck(friend, "Theirs")
    current = under_shooting_rules { Game::ChallengeFriend.new.call(player: @player, friend_token: friend.token).value! }
    under_shooting_rules { Game::AcceptChallenge.new.call(player: friend, token: current.token, move_number: current.move_number) }
    current.reload.update!(state: "finished", result: "challenger", ending: "life", ended_at: 1.hour.ago, challenger_score: 3, opponent_score: 1)
    sign_in(@player)

    get duels_path(locale: :en)

    assert_equal [ "/en/duels/#{current.token}", "/en/duels/#{old.token}" ], css_select(".duel-history__row").map { it["href"] }
  end

  test "a challenge received is answered from À VOUS DE JOUER, a challenge sent waits and cancels from EN ATTENTE, a duel in progress resumes" do
    friend = accounts_players(:moderator)
    befriend_online(@player, friend)
    complete_deck(@player, "Mine")
    complete_deck(friend, "Theirs")
    duel = under_shooting_rules { Game::ChallengeFriend.new.call(player: @player, friend_token: friend.token).value! }

    sign_in(@player)
    get duels_path(locale: :en)
    assert_select "h2#duel-waiting-heading", "WAITING · 1"
    assert_select "#duel-to-play-heading", 0
    assert_select "form[action='/en/duels/#{duel.token}/cancel'] button, form[action='/en/duels/#{duel.token}/cancel'] input[type=submit]"

    delete session_path(locale: :en) rescue nil
    sign_in(friend)
    get duels_path(locale: :en)
    assert_select "h2#duel-to-play-heading", "YOUR MOVE · 1"
    assert_select "a[href='/en/duels/#{duel.token}']", text: "ANSWER"

    under_shooting_rules { Game::AcceptChallenge.new.call(player: friend, token: duel.token, move_number: duel.move_number) }
    get duels_path(locale: :en)
    assert_select "h2#duel-to-play-heading", "YOUR MOVE · 1"
    assert_select "a[href='/en/duels/#{duel.token}']", text: "RESUME"
    assert_select "h2#duel-waiting-heading", 0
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
    assert_select ".duel-history__row .visually-hidden", text: "Win against An anonymous player", count: 10
    assert_select ".duel-history__row [aria-hidden=true] .player-name--anonymous", 10
  end

  test "a finished duel's result opens for its two seats and not for a third player" do
    hugo = accounts_players(:moderator)
    befriend_online(@player, hugo)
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

  test "a finished version-1 duel won by forfeit opens with its score and who gave up" do
    hugo = accounts_players(:moderator).tap { it.update!(persona_name: "Hugo") }
    befriend_online(@player, hugo)
    complete_deck(@player, "Lea")
    complete_deck(hugo, "Hugo")
    duel = start_duel(@player, hugo)
    3.times { play_round(duel) }
    scores = rules_of(duel.reload).scores
    duel.update!(state: "finished", result: "challenger", ended_at: Time.current, forfeited_by: "opponent")
    sign_in(@player)

    get duel_path(locale: :en, token: duel.token)

    assert_response :success
    assert_equal Game::DuelRules::VERSION, duel.rules_version
    assert_select "#duel-result-heading"
    assert_select ".duel-result__figure", "#{scores[:challenger]} – #{scores[:opponent]}"
    assert_select ".duel-result__pip", 3
    assert_select ".duel-result__margin", "Hugo gave up the duel."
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
