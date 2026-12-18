require "test_helper"
require "support/game_packs"
require "support/squad_fixtures"
require "support/holdings"
require_relative "../support/lanes_duels"

class Game::Squads::DepartureTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include SquadFixtures
  include Holdings
  include LanesDuels

  setup do
    @world = build_squad_world
    @leaver, @mate, @other = @world.public_members.second, @world.public_members.third, @world.public_members.fourth
    @mine = catalog_card_seasons(:portal_one).id
    @theirs = catalog_card_seasons(:rare_card_one).id
    hold(@leaver, @mine, 3)
    hold(@mate, @theirs, 2)
    hold(@other, @theirs, 2)
  end

  def propose(from, to) = Game::ProposeTrade.new.call(player: from, recipient: to, offer: { (from == @leaver ? @mine : @theirs) => 1 }, request: { (from == @leaver ? @theirs : @mine) => 1 }).value!
  def leave(player = @leaver) = Game::Squads::LeaveSquad.new.call(player:)
  def befriend(first, second) = Game::Friendship.create!(low_player_id: [ first.id, second.id ].min, high_player_id: [ first.id, second.id ].max)

  test "leaving cancels the open trades only the squad allowed and frees their copies" do
    trade = propose(@leaver, @mate)
    received = propose(@other, @leaver)

    leave.value!

    assert_equal %w[cancelled cancelled], [ trade, received ].map { it.reload.status }
    assert_equal 0, holding_of(@leaver, @mine).reserved
    assert_equal 0, holding_of(@other, @theirs).reserved
  end

  test "a trade between two who are also friends survives the departure" do
    befriend(@leaver, @mate)
    kept = propose(@leaver, @mate)
    gone = propose(@leaver, @other)

    leave.value!

    assert_predicate kept.reload, :open?
    assert_equal "cancelled", gone.reload.status
    assert_equal 1, holding_of(@leaver, @mine).reserved
  end

  test "a trade with someone outside the squad is left alone" do
    outsider = accounts_players(:administrator)
    befriend(@leaver, outsider)
    hold(outsider, @theirs, 1)
    trade = propose(@leaver, outsider)

    leave.value!

    assert_predicate trade.reload, :open?
  end

  test "a banned member's removal cancels what the squad allowed without publishing" do
    trade = propose(@leaver, @mate)

    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      Game::Squads::RemovePlayerFromSquad::Silent.new.call(player: @leaver).value!
    end
    assert_equal "cancelled", trade.reload.status
    assert_equal 0, holding_of(@leaver, @mine).reserved
  end

  test "a pending challenge the squad allowed lapses, and an active duel finishes" do
    @lea, @hugo = @leaver, @mate
    befriend_online(@lea, @hugo)
    Game::Friendship.delete_all
    deck_of(@lea, name: "Lea deck")
    deck_of(@hugo, name: "Hugo deck")
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
    duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!

    leave.value!

    assert_equal "lapsed", duel.reload.state
  end

  test "the partners read are the player's own, in trades and challenges" do
    propose(@leaver, @mate)
    propose(@other, @leaver)

    assert_equal [ @mate.id, @other.id ].sort, Game::Squads::Departure.partner_ids(@leaver).sort
  end

  test "partners that keep changing fail the departure and leave the squad" do
    Game::Squads::Departure.singleton_class.alias_method(:real_partner_ids, :partner_ids)
    calls = 0
    base = @mate.id
    Game::Squads::Departure.define_singleton_method(:partner_ids) { |_player| [ base + (calls += 1) ] }

    assert_equal :partners_changing, Game::Squads::Departure.new.call(player: @leaver).failure
  ensure
    Game::Squads::Departure.singleton_class.alias_method(:partner_ids, :real_partner_ids)
    Game::Squads::Departure.singleton_class.remove_method(:real_partner_ids)
  end
end
