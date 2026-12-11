require "test_helper"
require_relative "support/shooting_duels"
require "support/live_duels"

class Game::LoseByRemovalTest < ActiveSupport::TestCase
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    deck_of(@lea, values: Array.new(8) { [ 5, 3 ] })
    deck_of(@hugo, values: Array.new(8) { [ 5, 3 ] })
  end

  def seated_duel(state:, mode:)
    return challenge if state == "challenged"

    duel = start_practice(@lea)
    duel.update!(mode:, turn_days: (2 if mode == "deferred"), move_deadline_at: 1.hour.from_now)
    duel.seats.find_by!(role: "challenger").update!(mode:)
    duel.seats.find_by!(role: "opponent").update!(player_id: @hugo.id, mode:)
    duel
  end

  def challenge
    duel = Game::Duel.create!(state: "challenged", rules_version: Game::DuelRules.current, mode: "live", move_number: 0, move_deadline_at: 60.seconds.from_now)
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: @lea.id, status: "seated", mode: "live")
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: @hugo.id, status: "invited", mode: "live")
    duel
  end

  def delete!(player) = player.update!(deleted_at: Time.current, steam_id: nil)

  test "removing the player of an active live duel ends it as removed and the opponent wins" do
    duel = seated_duel(state: "active", mode: "live")

    assert Game::ReleasePlayer.new.call(player: @lea).success?

    duel.reload
    assert_equal [ "finished", "removed", "opponent" ], [ duel.state, duel.ending, duel.result ]
    assert_equal [ "left", "left" ], duel.seats.pluck(:status)
  end

  test "a deferred duel ends the same way" do
    duel = seated_duel(state: "active", mode: "deferred")

    assert Game::ReleasePlayer.new.call(player: @hugo).success?

    duel.reload
    assert_equal [ "finished", "removed", "challenger" ], [ duel.state, duel.ending, duel.result ]
  end

  test "a challenge the player sent or received lapses" do
    sent = seated_duel(state: "challenged", mode: "live")
    assert Game::ReleasePlayer.new.call(player: @lea).success?
    assert_equal "lapsed", sent.reload.state

    received = seated_duel(state: "challenged", mode: "live")
    assert Game::ReleasePlayer.new.call(player: @hugo).success?
    assert_equal "lapsed", received.reload.state
  end

  test "a deleted player's seat is anonymous and the opponent's keeps its player" do
    duel = seated_duel(state: "active", mode: "live")
    delete!(@lea)

    assert Game::ReleasePlayer.new.call(player: @lea).success?

    assert_equal [ nil, @hugo.id ], duel.seats.order(:role).pluck(:player_id)
    assert_equal "removed", duel.reload.ending
  end

  test "an open version-2 duel is cancelled with no result" do
    duel = as_shooting(seated_duel(state: "active", mode: "live"))

    assert Game::ReleasePlayer.new.call(player: @lea).success?

    assert_equal [ "cancelled", nil ], duel.reload.then { [ it.state, it.result ] }
  end

  test "banning a player through the handler ends their duel" do
    duel = seated_duel(state: "active", mode: "live")

    Game::Handlers::PlayerBanned.call(Struct.new(:data).new({ player_id: @hugo.id }))

    assert_equal [ "removed", "challenger" ], [ duel.reload.ending, duel.result ]
  end
end
