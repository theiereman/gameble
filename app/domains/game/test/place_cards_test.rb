require "test_helper"
require "support/holdings"
require_relative "support/lanes_duels"

class Game::PlaceCardsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include Holdings

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
  end

  def duel_with(challenger: [ 3, 2 ], opponent: [ 3, 2 ]) = rigged_lanes_duel(challenger:, opponent:)

  def place(player, duel, *cards, turn: duel.reload.revealed_turns + 1)
    Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards: cards.map { |card, lane| { card:, lane: } })
  end

  def rows(duel, turn, role) = Game::DuelPlacement.where(duel_id: duel.id, turn:, role: role.to_s).order(:position).pluck(:position, :card_index, :lane)

  def events(type) = Rails.configuration.event_store.read.of_type(type).to_a

  def jobs_of(job) = enqueued_jobs.select { it["job_class"] == job.name }

  def assert_refused(code, player, duel, *cards, **options)
    before = [ Game::DuelPlacement.count, duel.reload.move_number, events(Game::DuelCardsPlaced).size ]

    assert_equal code, place(player, duel, *cards, **options).failure
    assert_equal before, [ Game::DuelPlacement.count, duel.reload.move_number, events(Game::DuelCardsPlaced).size ]
  end

  test "the first placement stores its rows in order, raises the move number and names no card in its event" do
    duel = duel_with
    move_number = duel.move_number

    assert_predicate place(@lea, duel, [ 2, 3 ], [ 0, 1 ], [ 1, 1 ]), :success?

    assert_equal [ [ 1, 2, 3 ], [ 2, 0, 1 ], [ 3, 1, 1 ] ], rows(duel, 1, :challenger)
    assert_equal [ move_number + 1, 0 ], [ duel.reload.move_number, duel.revealed_turns ]
    assert_equal({ duel_id: duel.id, role: "challenger", turn: 1 }, events(Game::DuelCardsPlaced).sole.data)
    assert_empty events(Game::DuelTurnRevealed)
  end

  test "the second placement reveals the turn once and sets the live deadline after commit" do
    duel = duel_with(challenger: [ 10, 1 ], opponent: [ 1, 3 ])
    place(@lea, duel, [ 0, 1 ]).value!
    clear_enqueued_jobs
    move_number = duel.reload.move_number

    place(@hugo, duel, [ 0, 2 ]).value!

    board = duel.reload.revealed_board
    assert_equal [ 1, move_number + 1, (Game::DuelClock::TURN + Game::DuelClock::TURN_STAGING).from_now ], [ duel.revealed_turns, duel.move_number, duel.move_deadline_at ]
    assert_equal [ board.scores[:challenger], board.scores[:opponent] ], [ duel.challenger_score, duel.opponent_score ]
    assert_operator duel.challenger_score, :>, 0
    assert_equal [ 1, 1 ], [ events(Game::DuelTurnRevealed).size, events(Game::DuelCardsPlaced).size ]
    assert_equal [ [ duel.token, 2 ] ], jobs_of(Game::DuelDeadlineJob).map { it["arguments"] }
    assert_empty jobs_of(Game::DuelBotJob)
  end

  test "a deferred reveal gives the next turn its days" do
    go_offline(@hugo)
    duel = duel_of(:lanes, deferred: true)
    place(@lea, duel, [ duel.draw_order(:challenger).first, 1 ]).value!
    travel 1.hour

    place(@hugo, duel, [ duel.draw_order(:opponent).first, 1 ]).value!

    assert_equal [ 1, 2.days.from_now ], [ duel.reload.revealed_turns, duel.move_deadline_at ]
  end

  test "a practice reveal gives the bot its second and enqueues its job alone" do
    duel = Game::StartPracticeDuel.new.call(player: @lea).value!
    Game::DuelPlacement.create!(duel:, turn: 1, role: "opponent", position: 1)
    clear_enqueued_jobs

    place(@lea, duel, [ duel.draw_order(:challenger).first, 1 ]).value!

    assert_equal [ 1, Game::DuelClock::BOT_TURN.from_now ], [ duel.reload.revealed_turns, duel.move_deadline_at ]
    assert_equal [ [ duel.token, 2 ] ], jobs_of(Game::DuelBotJob).map { it["arguments"] }
    assert_empty jobs_of(Game::DuelDeadlineJob)
  end

  test "a seat with no card within the budget confirms no card as one row" do
    duel = duel_with(challenger: [ 30, 1 ])

    assert_refused :over_turn_budget, @lea, duel, [ 0, 1 ]
    assert_predicate place(@lea, duel), :success?

    assert_equal [ [ 1, nil, nil ] ], rows(duel, 1, :challenger)
    place(@hugo, duel, [ 0, 1 ]).value!
    assert_equal 1, duel.reload.revealed_turns
  end

  test "a seat with its lanes full confirms no card" do
    duel = duel_with
    duel.update!(challenger_cards: (duel.snapshot(:challenger) * 2).first(12), challenger_draw_order: (0...12).to_a)
    3.times { |turn| play_lanes_turn(duel, challenger: (0..2).map { [ turn * 3 + it, turn + 1 ] }) }

    assert_refused :lane_full, @lea, duel, [ 9, 1 ]
    assert_predicate place(@lea, duel), :success?
    assert_equal [ [ 1, nil, nil ] ], rows(duel, 4, :challenger)
  end

  test "an empty placement with room is refused" do
    assert_refused :no_card, @lea, duel_with
  end

  test "each card the engine refuses writes nothing" do
    duel = duel_with

    assert_refused :too_many_cards, @lea, duel, [ 0, 1 ], [ 1, 1 ], [ 2, 2 ], [ 3, 3 ]
    assert_refused :card_not_in_hand, @lea, duel, [ 5, 1 ]
    assert_refused :card_not_in_hand, @lea, duel, [ 0, 1 ], [ 0, 2 ]
    assert_refused :card_not_in_hand, @lea, duel, [ nil, 1 ]
    assert_refused :lane_full, @lea, duel, [ 0, 4 ]
    assert_refused :lane_full, @lea, duel, [ 0, nil ]
    end_duel(duel)
    assert_refused :over_turn_budget, @lea, duel_with(challenger: [ 10, 1 ]), [ 0, 1 ], [ 1, 2 ]
  end

  test "a lane holding three cards takes no more" do
    duel = duel_with
    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 1 ], [ 2, 1 ] ], opponent: [ [ 0, 3 ] ])

    assert_refused :lane_full, @lea, duel, [ 3, 1 ]
  end

  test "a repeat answers with the stored rows and writes and publishes nothing, before and after the reveal and the end" do
    duel = duel_with
    stored = place(@lea, duel, [ 0, 1 ]).value!
    repeat = lambda do
      before = [ Game::DuelPlacement.count, duel.reload.move_number, events(Game::DuelCardsPlaced).size, events(Game::DuelTurnRevealed).size ]
      assert_equal stored.map(&:id), place(@lea, duel, [ 1, 2 ], [ 2, 2 ], turn: 1).value!.map(&:id)
      assert_equal stored.map(&:id), place(@lea, duel, turn: 1).value!.map(&:id)
      assert_equal before, [ Game::DuelPlacement.count, duel.reload.move_number, events(Game::DuelCardsPlaced).size, events(Game::DuelTurnRevealed).size ]
    end

    repeat.call
    place(@hugo, duel, [ 0, 1 ]).value!
    repeat.call
    Game::LoseByRemoval.new.call(player: @hugo).value!
    repeat.call
  end

  test "a turn that is not awaited and a duel that is not running are refused" do
    duel = duel_with

    assert_refused :turn_over, @lea, duel, [ 0, 1 ], turn: 2
    assert_refused :turn_over, @lea, duel, [ 0, 1 ], turn: nil
    assert_refused :turn_over, @lea, end_duel(duel), [ 0, 1 ], turn: 1
    assert_refused :turn_over, @lea, challenge_of(:lanes), [ 0, 1 ], turn: 1
  end

  test "a duel of older rules is refused" do
    %i[shooting rounds].each do |kind|
      duel = duel_of(kind)
      assert_refused :superseded, @lea, duel, [ 0, 1 ], turn: 1
      end_duel(duel)
    end
  end

  test "a player with no seat, an unknown token and a banned player place nothing" do
    duel = duel_with

    assert_refused :duel_not_found, accounts_players(:administrator), duel, [ 0, 1 ]
    assert_equal :duel_not_found, Game::PlaceCards.new.call(player: @lea, token: "x" * 24, turn: 1, cards: []).failure
    @lea.update!(banned_at: Time.current)
    assert_refused :player_required, @lea, duel, [ 0, 1 ]
  end

  def play_four_turns(duel)
    [ [ 0, 1 ], [ 1, 2 ], [ 2, 3 ], [ 3, 1 ] ].each do |card, lane|
      place(@lea, duel, [ card, lane ]).value!
      place(@hugo, duel, [ card, lane ]).value!
    end
    duel.reload
  end

  test "the fourth turn finishes the duel on points with its capsule, and its placements replay to what is stored" do
    duel = duel_with(challenger: [ 10, 1 ], opponent: [ 1, 3 ])

    play_four_turns(duel)

    assert_equal [ "finished", "points", "challenger", "granted", 4, nil ],
      [ duel.state, duel.ending, duel.result, duel.capsule, duel.revealed_turns, duel.move_deadline_at ]
    board = Game::Duel.find(duel.id).revealed_board
    assert_equal [ board.scores[:challenger], board.scores[:opponent], board.cards_out(:challenger), board.cards_out(:opponent) ],
      [ duel.challenger_score, duel.opponent_score, duel.challenger_cards_out, duel.opponent_cards_out ]
    assert_equal [ 3, 1 ], [ events(Game::DuelTurnRevealed).size, events(Game::DuelFinished).size ]
    assert_equal %w[left left], duel.seats.map(&:status)
  end

  test "an even fourth turn is a draw with no capsule" do
    duel = play_four_turns(duel_with)

    assert_equal [ "finished", "draw", nil ], [ duel.state, duel.result, duel.capsule ]
  end

  test "a staked trade duel settles its pot at the fourth turn" do
    mine = catalog_card_seasons(:portal_one).id
    theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, mine, 3)
    hold(@hugo, theirs, 2)
    go_offline(@lea)
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs => 1 }, request: { mine => 2 }).value!
    challenge = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1).value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!
    { challenger: [ 10, 1 ], opponent: [ 1, 3 ] }.each do |role, (attack, defence)|
      duel[:"#{role}_cards"] = duel.snapshot(role).map { it.merge(attack:, defence:) }
      duel[:"#{role}_draw_order"] = (0...duel.snapshot(role).size).to_a
    end
    duel.save!

    play_four_turns(duel)

    copies = ->(player, card) { Game::Holding.where(player_id: player.id, card_season_id: card).pick(:quantity, :reserved) || [ 0, 0 ] }
    assert_equal "challenger", duel.result
    assert_empty Game::DuelStake.reserved
    assert_equal [ [ 3, 0 ], [ 1, 0 ], [ 1, 0 ] ], [ copies.call(@lea, mine), copies.call(@lea, theirs), copies.call(@hugo, theirs) ]
    assert_equal "duelled", trade.reload.status
  end
end
