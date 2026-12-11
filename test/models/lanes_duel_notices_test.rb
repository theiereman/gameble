require "test_helper"
require_relative "../../app/domains/game/test/support/lanes_duels"

class LanesDuelNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ActionCable::TestHelper
  include LanesDuels

  setup do
    travel_to Time.zone.now.change(usec: 0)
    befriended_with_decks
  end

  def pushed = enqueued_jobs.select { it[:job] == PushNoticeJob }.flat_map { it[:args].first }

  def event(type, duel) = type.new(data: { duel_id: duel.id, challenger_id: @lea.id, opponent_id: @hugo.id })

  test "a turn refreshes the screens of a deferred lanes duel only, the placer's alone for a placement" do
    deferred = duel_of(:lanes, deferred: true)
    refreshed = ->(type, duel, **data) { PlayerStream.notices(type.new(data: { duel_id: duel.id, **data })).map { it[:player_id] }.sort }

    assert_equal [ @hugo.id ], refreshed.call(Game::DuelCardsPlaced, deferred, role: "opponent")
    assert_equal [ @lea.id, @hugo.id ].sort, refreshed.call(Game::DuelTurnRevealed, deferred)
    assert_equal [ @lea.id, @hugo.id ].sort, refreshed.call(Game::DuelTurnReminded, deferred)

    end_duel(deferred)
    live = duel_of(:lanes)
    PlayerStream::DUEL_TURN_EVENTS.each { assert_empty refreshed.call(it, live, role: "challenger"), it.name }
    assert_empty DuelPushNotice.notices(event(Game::DuelTurnRevealed, live))
  end

  test "the seats' stream job broadcasts a lanes duel, never a rounds or a shooting one" do
    { rounds: 0, shooting: 0, lanes: 1 }.each do |kind, count|
      duel = duel_of(kind)
      names = duel.seats.reload.map { DuelStream.name(it.stream_key, :en) }
      before = names.map { broadcasts(it).size }

      DuelStreamJob.perform_now(duel.id)

      assert_equal [ count, count ], names.map { broadcasts(it).size }.zip(before).map { |after, earlier| after - earlier }, kind
      end_duel(duel)
    end
  end

  test "the export's JSON of a player in lanes duels lists them and holds no draw order" do
    finished = end_duel(duel_of(:lanes))
    active = duel_of(:lanes)

    exported = PlayerExport.new(@lea, locale: :en).to_h
    json = exported.to_json

    [ finished, active ].each { assert_no_draw_order(json, it) }
    assert_equal [ 1, 1 ], exported.values_at(:duels, :ongoingDuels).map(&:size)
  end
end
