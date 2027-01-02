require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/decks"

class ArenaDuelPagesTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Decks

  setup do
    @lea = accounts_players(:player)
    @lea.update!(persona_name: "Lea")
    arena_deck_of(@lea)
  end

  def started
    duel = Game::StartPracticeDuel.new.call(player: @lea).value!
    cards = duel.snapshot(:challenger)
    cheapest = cards.each_index.sort_by { [ cards[it][:cost], it ] }
    duel.update_columns(challenger_draw_order: cheapest)
    duel
  end

  def rig(duel, role, values)
    cards = duel.snapshot(role)
    duel.update_columns("#{role}_cards": [ cards.first.merge(cost: 0, **values), *cards.drop(1) ], "#{role}_draw_order": cards.each_index.to_a)
  end

  def play_turn(duel, turn, mine, theirs)
    bot = Accounts::PlayersById.call(duel.seats.map(&:player_id)).find(&:bot?)
    { @lea => mine, bot => theirs }.each { |player, cards| Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards:).value! }
  end

  def open_middle(turn) = [ 2, 1, 3 ].select { Game::SeasonDuels.slot_openings.fetch(it) <= turn }

  def assert_no_draw_order(text, duel)
    assert_no_match(/draw_?order/i, text)
    %i[challenger opponent].each { assert_not_includes text.delete(" \n"), duel.reload.draw_order(it).to_json }
  end

  def open_board(duel)
    sign_in(@lea)
    get duel_path(token: duel.token, locale: :en)
    assert_response :success
    assert_select "[style]", 0
    assert_no_draw_order(response.body, duel)
  end

  test "the app that can give a duel the whole screen is asked to, and an app that cannot puts its tabs away" do
    duel = started
    sign_in(@lea)

    [ [ "bridge-components: [top-bar arena]", 1 ], [ "bridge-components: [top-bar]", 0 ] ].each do |components, asked|
      get duel_path(token: duel.token, locale: :en), headers: { "User-Agent" => "Gameble Android; Hotwire Native Android; #{components}" }
      assert_select ".arena-page--immersive [data-controller='bridge--arena']", asked
      assert_select "[data-controller~='bridge--sheet'][data-bridge--sheet-tabs-away-value=true]"
    end
  end

  test "a season duel shows both rows of five slots, the hand, the other hand face down and the turn's energy" do
    duel = started

    open_board(duel)

    assert_select "#duel-board.arena[data-duel-arena-open-value=true][data-duel-arena-energy-value='2']"
    assert_select ".arena-row--mine .arena-slot", 5
    assert_select ".arena-row--theirs .arena-slot", 5
    assert_select ".arena-row--mine .arena-slot[data-open=true]", 1
    assert_select ".arena-hand__card", 4
    assert_select ".arena-foe-hand .arena-back", 4
    assert_select ".arena-hand__fan ~ template[data-duel-arena-target=detail]", 4
    assert_select ".arena-side--mine .arena-chip", 6
    assert_select ".arena-console__end", text: "End turn"
    assert_html_fixture("arena_board", "#duel-board")
    assert_html_fixture("arena_sheets", "#arena-sheets")
  end

  test "placing a card answers with the board waiting for the other side, the card shown as played" do
    duel = started
    card = duel.reload.draw_order(:challenger).first
    sign_in(@lea)

    post duel_placements_path(token: duel.token, locale: :en), params: { turn: 1, cards: [ { card:, slot: 2 } ] }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=replace][target=duel-board]"
    assert_select ".arena-slot--committed .arena-card", 1
    assert_select ".arena-hand__card", 3
    assert_select ".arena-console__end", 0
  end

  test "a revealed turn marks the slots its cards arrived on, so the board can play the turn back" do
    duel = started
    Game::PlaceCards.new.call(player: @lea, token: duel.token, turn: 1, cards: [ { card: duel.reload.draw_order(:challenger).first, slot: 2 } ])
    Game::PlaceBotCards.new.call(token: duel.token, turn: 1)

    open_board(duel)

    assert_select "#duel-board[data-duel-arena-turn-value='1']"
    assert_select ".arena-row--mine .arena-slot[data-slot='2'][data-arrived]", 1
    assert_select ".arena-row--mine .arena-slot[data-arrived]", 1
  end

  test "a card on an edge is hit back by the one it strikes, and a card that strikes twice says so" do
    duel = started
    rig(duel, :challenger, { attack: 1, defence: 9, power: "dash" })
    rig(duel, :opponent, { attack: 2, defence: 9, power: nil })
    opens = Game::SeasonDuels.slot_openings.values_at(0, 1).max
    (1...opens).each { play_turn(duel, it, [], []) }
    play_turn(duel, opens, [ { card: 0, slot: 0 } ], [ { card: 0, slot: 1 } ])

    open_board(duel)

    assert_select ".arena-row--mine .arena-slot[data-slot='0'][data-twice=true]", 1
    assert_select ".arena-slot[data-twice]", 1
    assert_select ".arena-mark--riposte", 1
    assert_select ".arena-row--theirs .arena-slot[data-slot='1'] .arena-mark--riposte", text: "Strikes back"
  end

  test "a card refused by the rules sends the player back to the board with the reason" do
    duel = started
    sign_in(@lea)

    post duel_placements_path(token: duel.token, locale: :en), params: { turn: 1, cards: [ { card: duel.draw_order(:challenger).first, slot: 0 } ] }

    assert_redirected_to duel_path(token: duel.token, locale: :en)
    assert_equal I18n.t("errors.game.slot_closed", locale: :en), flash[:alert]
  end

  test "a finished season duel shows its verdict and offers another practice" do
    duel = started
    until duel.reload.state == "finished"
      Game::PlaceCards.new.call(player: @lea, token: duel.token, turn: duel.awaited_turn, cards: [])
      Game::PlaceBotCards.new.call(token: duel.token, turn: duel.awaited_turn)
    end

    open_board(duel)

    assert_select ".arena-result__verdict", text: I18n.t("duels.arena.result.#{{ "challenger" => "won", "opponent" => "lost", "draw" => "draw" }.fetch(duel.result)}", locale: :en)
    assert_select ".arena-result form[action=?]", duel_practice_path(locale: :en)
    assert_select ".arena-console__end", 0
  end

  test "a duel that ends because nobody has a card left says its last turns are counted" do
    duel = started
    frail = duel.snapshot(:challenger).map { it.merge(cost: 0, attack: 1, defence: 1, family: "fps", power: nil) }
    duel.update_columns(challenger_cards: [ *frail.first(14), frail.last.merge(attack: 2, defence: 9) ], opponent_cards: frail,
      challenger_draw_order: (0...15).to_a, opponent_draw_order: (0...15).to_a)
    until duel.reload.state == "finished"
      board = duel.revealed_board
      cards = board.hand(:challenger).zip(open_middle(board.turn)).select(&:last).map { |card, slot| { card:, slot: } }
      play_turn(duel, board.turn, cards, cards)
    end

    open_board(duel)

    assert_select ".arena-result[data-outcome=win] .arena-result__label", text: I18n.t("duels.arena.result.played_out", locale: :en)
  end

  test "a rated season duel won shows the duel capsule and the rating it moved" do
    duel = started
    duel.update_columns(state: "finished", ending: "points", result: "challenger", mode: "live", ended_at: Time.current, capsule: "granted")
    duel.seats.find_by(player_id: @lea.id).update!(rating_before: 1200, rating_after: 1220)

    open_board(duel)

    assert_select ".arena-result[data-outcome=win] .arena-result__rating", /1,220\s*\+20/
    assert_select "a.arena-result__capsule[href=?]", booster_path(locale: :en)
  end
end
