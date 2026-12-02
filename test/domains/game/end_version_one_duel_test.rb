require "test_helper"
require_relative "../../support/live_duels"

# The deploy ends every open version-1 duel with no result and no capsule.
class Game::EndVersionOneDuelTest < ActiveSupport::TestCase
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
  end

  def challenge(rules_version: Game::DuelRules::VERSION)
    duel = Game::Duel.create!(state: "challenged", rules_version:, move_number: 0, move_deadline_at: 60.seconds.from_now)
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: @lea.id, status: "seated")
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: @hugo.id, status: "invited")
    duel
  end

  def events(type) = Rails.configuration.event_store.read.of_type([ type ]).count

  test "a challenged duel lapses with no result and no capsule, its seats leave, and the event is written once" do
    duel = challenge

    assert Game::EndVersionOneDuel.new.call(token: duel.token).success?

    duel.reload
    assert_equal [ "lapsed", 1, nil, nil ], [ duel.state, duel.move_number, duel.result, duel.capsule ]
    assert_not_nil duel.ended_at
    assert_equal [ "left", "left" ], Game::DuelSeat.where(duel_id: duel.id).pluck(:status)
    assert_equal 1, events(Game::DuelChallengeLapsed)
    assert_equal :not_open_version_one, Game::EndVersionOneDuel.new.call(token: duel.token).failure
    assert_equal 1, events(Game::DuelChallengeLapsed)
  end

  test "an active duel is cancelled" do
    complete_deck(@lea, "Lea")
    complete_deck(@hugo, "Hugo")
    duel = start_duel(@lea, @hugo)

    assert Game::EndVersionOneDuel.new.call(token: duel.token).success?

    assert_equal [ "cancelled", nil, nil ], duel.reload.then { [ it.state, it.result, it.capsule ] }
    assert_equal [ "left", "left" ], Game::DuelSeat.where(duel_id: duel.id).pluck(:status)
    assert_equal 1, events(Game::DuelChallengeCancelled)
  end

  test "a version-2 duel and an unknown token are refused" do
    duel = challenge(rules_version: 2)

    assert_equal :not_open_version_one, Game::EndVersionOneDuel.new.call(token: duel.token).failure
    assert_equal :not_open_version_one, Game::EndVersionOneDuel.new.call(token: "nope").failure
    assert_equal "challenged", duel.reload.state
  end

  test "a seat whose player is deleted is released" do
    duel = challenge
    @hugo.update_columns(deleted_at: Time.current, steam_id: nil)

    assert Game::EndVersionOneDuel.new.call(token: duel.token).success?

    assert_nil Game::DuelSeat.find_by(duel_id: duel.id, role: "opponent").player_id
  end
end
