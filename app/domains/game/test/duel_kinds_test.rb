require "test_helper"
require_relative "support/lanes_duels"
require "support/duels"
require "support/holdings"

class Game::DuelKindsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LanesDuels
  include Duels
  include Holdings

  KINDS = %i[rounds shooting lanes].freeze

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
  end

  def seats(duel) = duel.seats.reload.sort_by(&:role)

  test "a seat's view follows the duel's kind and never holds a draw order" do
    views = { rounds: Game::VersionOneDuelView, shooting: Game::DuelView, lanes: Game::LanesDuelView }
    KINDS.each do |kind|
      duel = duel_of(kind)
      assert_equal kind, duel.kind
      seats(duel).each do |seat|
        view = Game::DuelView.for(Game::Duel.find(duel.id), seat, locale: :en)
        assert_instance_of views.fetch(kind), view, kind
        assert_no_draw_order(view.to_h.to_json, duel) unless kind == :rounds
      end
      end_duel(duel)
    end
  end

  test "a lanes challenge shows the other deck to each seat, and a board once the duel starts" do
    duel = challenge_of(:lanes)
    assert_equal [ 0, 8 ], seats(duel).map { Game::DuelView.for(duel, it, locale: :en).theirs.size }

    started = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

    seats(started).each { assert_instance_of Game::LanesDuelView, Game::DuelView.for(started, it, locale: :en) }
  end

  test "a live lanes challenge waits on both players as a shooting one does" do
    %i[shooting lanes].each do |kind|
      duel = challenge_of(kind)

      assert_equal [ duel.id, duel.id ], [ Game::PendingChallenge.received(@hugo)&.id, Game::PendingChallenge.sent(@lea)&.id ], kind
      end_duel(duel)
    end
  end

  test "a deferred lanes duel is listed and counted beside a shooting one" do
    shooting = duel_of(:shooting, deferred: true)
    lanes = duel_of(:lanes, deferred: true)

    [ @lea, @hugo ].each { assert_equal [ shooting.id, lanes.id ].sort, Game::DeferredDuels.for(it).map(&:id).sort }
    assert_equal 3, [ @lea, @hugo ].sum { Game::DuelInProgress.badge(it) }
  end

  test "a live lanes duel in progress still counts on the tab" do
    duel_of(:lanes)

    assert_equal 1, Game::DuelInProgress.badge(@lea)
  end

  test "a deferred lanes duel writes no bell notice at any state" do
    duel = challenge_of(:lanes, deferred: true)
    assert_empty Game::DuelNotice.where(duel_id: duel.id)

    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
    Game::LoseByRemoval.new.call(player: @hugo)

    assert_empty Game::DuelNotice.where(duel_id: duel.id)
  end

  test "the bell line of a finished live duel gives the scores its kind keeps, own first" do
    { rounds: [ 6, 4 ], shooting: [ nil, nil ], lanes: [ 6, 4 ] }.each do |kind, scores|
      duel = end_duel(duel_of(kind))
      Game::Duel.where(id: duel.id).update_all(challenger_score: 6, opponent_score: 4) unless kind == :shooting
      line = ->(player) { Game::BellItems.call(player).duels.find { it.token == duel.token }.then { [ it.score, it.other_score ] } }

      assert_equal [ scores, scores.reverse ], [ line.call(@lea), line.call(@hugo) ], kind
    end
  end

  test "the export leaves a lanes duel out and keeps the others" do
    KINDS.each { end_duel(duel_of(it)) }
    duel_of(:lanes)

    export = Game::ExportOf.call(@lea)

    assert_equal [ 1, 2 ], export.duels.map(&:rules_version).sort
    assert_empty export.ongoing_duels
  end

  { shooting: false, lanes: true }.each do |kind, lanes|
    test "a trade's #{kind} duel reads its days by kind and says whether it is a lanes duel" do
      mine = catalog_card_seasons(:portal_one).id
      theirs = catalog_card_seasons(:rare_card_one).id
      hold(@lea, mine, 5)
      hold(@hugo, theirs, 5)
      go_offline(@lea)
      trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs => 1 }, request: { mine => 1 }).value!
      challenging = -> { Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 3).value! }
      kind == :shooting ? under_shooting_rules(&challenging) : challenging.call

      row = Game::TradeDuels.for(@hugo, [ trade ]).fetch(trade.id)

      assert_equal [ lanes, 3, "challenged" ], [ row.lanes?, row.days_per_move, row.state ]
    end
  end

  test "the presence, reminder and bot paths run on each kind without error and leave a lanes duel alone" do
    KINDS.each do |kind|
      duel = duel_of(kind)
      seat = seats(duel).first
      Game::NoteDuelPresence.new.call(stream_key: seat.stream_key)
      before = duel.reload.attributes

      Game::RemindDuelShot.new.call(token: duel.token, move_number: duel.move_number)
      Game::DuelBotJob.perform_now(duel.token, duel.move_number)
      unless kind == :lanes
        travel 5.minutes
        Game::DuelDeadlineJob.perform_now(duel.token, duel.move_number)
        Game::SweepDuelDeadlinesJob.perform_now
      end

      assert_equal before, duel.reload.attributes, kind if kind == :lanes
      end_duel(duel)
    end
  end
end
