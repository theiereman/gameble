require "test_helper"
require_relative "../../support/game_packs"

class Game::SetAvatarAnimationTest < ActiveSupport::TestCase
  include GamePacks

  setup do
    @administrator = accounts_players(:administrator)
    @player = accounts_players(:player)
  end

  def animate(animated = true) = Game::SetAvatarAnimation.new.call(player: @player, animated:)
  def grant = Game::GrantSupporter.new.call(staff: @administrator, player: @player).value!
  def revoke = Game::RevokeSupporter.new.call(staff: @administrator, player: @player).value!
  def events = game_events(@player, Game::AvatarAnimationSet)

  test "a VIP player turns the animation on, then off, each published once" do
    grant

    assert animate.success?
    assert animate.success?
    assert Game::AnimatedAvatar.call(@player)
    assert_equal({ @player.id => true, @administrator.id => false }, Game::ActiveAvatar.portraits([ @player, @administrator ]).transform_values(&:animated))

    assert animate(false).success?
    assert_not Game::AnimatedAvatar.call(@player)
    assert_equal [ true, false ], events.map { it.data[:animated] }
  end

  test "a player without the VIP badge is refused and writes nothing" do
    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      assert_equal :supporter_required, animate.failure
      assert animate(false).success?
    end
    assert_not Game::AnimatedAvatar.call(@player)
  end

  test "an administrator animates the avatar without holding the VIP badge" do
    assert Game::SetAvatarAnimation.new.call(player: @administrator, animated: true).success?

    assert Game::AnimatedAvatar.call(@administrator)
    assert_not Game::SupporterStatus.call(@administrator)
    assert_empty Game::SupporterStatus.for_players([ @administrator ])
  end

  test "a moderator has no VIP perk" do
    assert_equal :supporter_required, Game::SetAvatarAnimation.new.call(player: accounts_players(:moderator), animated: true).failure
  end

  test "losing the VIP badge stills the avatar, and getting it back does not move it again" do
    grant
    animate

    revoke
    assert_not Game::AnimatedAvatar.call(@player)

    grant
    assert_not Game::AnimatedAvatar.call(@player)
  end
end
