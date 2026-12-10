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

  test "a deferred lanes duel pushes nothing, from its challenge to a removal" do
    duel = challenge_of(:lanes, deferred: true)
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
    Game::LoseByRemoval.new.call(player: @hugo).value!
    DuelPushNotice.removed(Struct.new(:endings).new(Game::DuelsEndedByRemoval.call(player_id: @hugo.id, since: 1.minute.ago)))

    assert_empty pushed
    DuelPushNotice::EVENTS.each { assert_empty DuelPushNotice.notices(event(it, duel)), it.name }
  end

  test "a turn notice goes out for a shooting duel only, a challenge and a finish for a lanes duel too" do
    shooting = duel_of(:shooting, deferred: true)
    lanes = duel_of(:lanes, deferred: true)

    PlayerStream::DUEL_TURN_EVENTS.each do |type|
      assert_not_empty PlayerStream.notices(event(type, shooting)), type.name
      assert_empty PlayerStream.notices(event(type, lanes)), type.name
    end
    [ Game::DuelChallengeSent, Game::DuelFinished ].each do |type|
      assert_equal [ @lea.id, @hugo.id ], PlayerStream.notices(event(type, lanes)).map { it[:player_id] }, type.name
    end
  end

  test "the seats' stream job broadcasts a shooting and a lanes duel, never a rounds one" do
    { rounds: 0, shooting: 1, lanes: 1 }.each do |kind, count|
      duel = duel_of(kind)
      names = duel.seats.reload.map { DuelStream.name(it.stream_key, :en) }
      before = names.map { broadcasts(it).size }

      DuelStreamJob.perform_now(duel.id)

      assert_equal [ count, count ], names.map { broadcasts(it).size }.zip(before).map { |after, earlier| after - earlier }, kind
      end_duel(duel)
    end
  end

  test "the export's JSON of a player in lanes duels holds neither them nor a draw order" do
    finished = end_duel(duel_of(:lanes))
    active = duel_of(:lanes)

    exported = PlayerExport.new(@lea, locale: :en).to_h
    json = exported.to_json

    [ finished, active ].each { assert_no_draw_order(json, it) }
    assert_equal [ [], [] ], exported.values_at(:duels, :ongoingDuels)
  end
end
