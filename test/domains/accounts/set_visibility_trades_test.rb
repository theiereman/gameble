require "test_helper"
require_relative "../../../app/domains/game/test/support/friendships"
require_relative "../../../app/domains/game/test/support/holdings"
require_relative "../../../app/domains/game/test/support/social_records"

class Accounts::SetVisibilityTradesTest < ActiveSupport::TestCase
  include Friendships
  include Holdings
  include SocialRecords

  setup { @player = accounts_players(:player) }

  def set(visibility, player: @player) = Accounts::SetVisibility.new.call(player:, visibility:)

  test "going private cancels the player's open trades on both sides and releases every reserved copy" do
    with_open_trades do |bob, carol, offered, asked|
      assert set("private").success?

      assert_equal %w[cancelled cancelled], trade_statuses
      assert_equal [ 0, 0 ], [ holding(@player, offered).reserved, holding(carol, asked).reserved ]
      assert Game::FriendshipBetween.call(@player, bob), "the friendships stay"
    end
  end

  test "going friends only or public touches no trade, and going public again restores nothing" do
    with_open_trades do
      set("friends_only").value!
      set("public").value!
      assert_equal %w[open open], trade_statuses

      set("private").value!
      set("public").value!
      assert_equal %w[cancelled cancelled], trade_statuses
    end
  end

  private

  def with_open_trades
    bob = accounts_players(:moderator)
    carol = accounts_players(:administrator)
    offered = catalog_card_seasons(:portal_one).id
    asked = catalog_card_seasons(:rare_card_one).id
    [ bob, carol ].each do |friend|
      make_friends(@player, friend)
    end
    hold(@player, offered, 2)
    hold(bob, asked)
    hold(carol, asked)
    Game::ProposeTrade.new.call(player: @player, recipient: bob, offer: { offered => 1 }, request: { asked => 1 }).value!
    Game::ProposeTrade.new.call(player: carol, recipient: @player, offer: { asked => 1 }, request: { offered => 1 }).value!
    assert_equal [ 1, 1 ], [ holding(@player, offered).reserved, holding(carol, asked).reserved ]
    yield bob, carol, offered, asked
  end

  def holding(player, card_season_id) = Game::HoldingFacts.call.find_by!(player_id: player.id, card_season_id:)
end
