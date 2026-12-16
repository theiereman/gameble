require "test_helper"

class DuelPolicyTest < ActiveSupport::TestCase
  def policy_for(role, record = :duel)
    DuelPolicy.new(role == :visitor ? nil : accounts_players(role), record)
  end

  def duel_with_seat_of(role)
    duel = Game::Duel.create!
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: accounts_players(role).id, status: "seated")
    Game::DuelByToken.call(duel.token)
  end

  test "a visitor may not open the Duels screen" do
    assert_not policy_for(:visitor).show?
  end

  test "a player, a moderator and an administrator may open the Duels screen" do
    %i[player moderator administrator].each { assert policy_for(it).show?, it }
  end

  test "only a player holding a seat may open a duel" do
    duel = duel_with_seat_of(:player)

    %i[play? place? see?].each do |query|
      assert policy_for(:player, duel).public_send(query), query
      assert_not policy_for(:moderator, duel).public_send(query), query
      assert_not policy_for(:administrator, duel).public_send(query), query
      assert_not policy_for(:visitor, duel).public_send(query), query
      assert_not policy_for(:player).public_send(query), query
    end
  end

  test "practice is open to any player and to no visitor" do
    assert policy_for(:player).practice?
    assert_not policy_for(:visitor).practice?
  end

  test "any player may send a challenge, and only the invited seat answers it and only the challenger cancels it" do
    duel = Game::Duel.create!
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: accounts_players(:player).id, status: "seated")
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: accounts_players(:moderator).id, status: "invited")
    duel = Game::DuelByToken.call(duel.token)

    assert policy_for(:player).challenge?
    assert_not policy_for(:visitor).challenge?
    assert [ policy_for(:moderator, duel).accept?, policy_for(:moderator, duel).refuse?, policy_for(:player, duel).cancel? ].all?
    assert_not [ policy_for(:player, duel).accept?, policy_for(:player, duel).refuse?, policy_for(:moderator, duel).cancel? ].any?
    assert_not [ policy_for(:administrator, duel).accept?, policy_for(:visitor, duel).refuse?, policy_for(:administrator, duel).cancel?, policy_for(:player).cancel? ].any?
  end
end
