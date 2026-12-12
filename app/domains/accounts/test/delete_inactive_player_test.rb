require "test_helper"
require "support/inactive_accounts"

class Accounts::DeleteInactivePlayerTest < ActiveSupport::TestCase
  include InactiveAccounts

  NO_LONGER_IDLE = Dry::Monads::Failure(:no_longer_idle)

  test "a player last seen less than three years ago, or exactly three years ago, is refused and untouched" do
    [ 3.years - 1.second, 3.years ].each do |ago|
      last_seen!(@player, ago)

      assert_equal NO_LONGER_IDLE, delete_inactive_player, ago.inspect
      assert_not_predicate @player.reload, :deleted?
      assert_not_nil @player.steam_id
    end
    assert_empty deleted_events(@player)
  end

  test "a player never seen counts from the last change to their account" do
    old = Accounts::Player.create!(steam_id: "76561197960390001", created_at: @now - 4.years, updated_at: @now - 3.years - 1.second)
    recent = Accounts::Player.create!(steam_id: "76561197960390002", created_at: @now - 4.years, updated_at: @now - 3.years + 1.second)

    assert delete_inactive_player(old).success?
    assert_predicate old.reload, :deleted?
    assert_equal NO_LONGER_IDLE, delete_inactive_player(recent)
    assert_not_predicate recent.reload, :deleted?
  end

  test "staff and banned players idle for four years are refused and keep their Steam id" do
    %i[moderator administrator banned].each do |name|
      player = accounts_players(name)
      last_seen!(player, 4.years)

      assert_equal NO_LONGER_IDLE, delete_inactive_player(player), name
      assert_not_predicate player.reload, :deleted?, name
      assert_not_nil player.steam_id, name
    end
  end

  test "a player unbanned yesterday after a four-year ban, last seen four years ago, is not idle" do
    @player.update_columns(banned_at: @now - 4.years)
    last_seen!(@player, 4.years)
    travel_to(@now - 1.day) { Accounts::UnbanPlayer.new.call(staff: accounts_players(:moderator), player: @player).value! }

    assert_equal NO_LONGER_IDLE, delete_inactive_player
    assert_not_predicate @player.reload, :deleted?
  end

  test "a moderator demoted yesterday, last seen four years ago, is not idle" do
    moderator = accounts_players(:moderator)
    last_seen!(moderator, 4.years)
    travel_to(@now - 1.day) { Accounts::SetRole.new.call(steam_id: moderator.steam_id, role: "player").value! }

    assert_equal NO_LONGER_IDLE, delete_inactive_player(moderator.reload)
    assert_not_predicate moderator.reload, :deleted?
  end

  test "a player idle for four years who signs in is no longer idle" do
    last_seen!(@player, 4.years)
    picked = Accounts::IdlePlayers.call(now: @now).find(@player.id)
    travel_to(@now) { Accounts::SignIn.new.call(steam_id: @player.steam_id).value! }

    assert_equal NO_LONGER_IDLE, delete_inactive_player(picked)
    assert_not_predicate @player.reload, :deleted?
  end

  test "a player seen after they were picked is refused under the row lock" do
    last_seen!(@player, 4.years)
    picked = Accounts::IdlePlayers.call(now: @now).find(@player.id)
    @player.update_columns(last_seen_at: @now - 1.minute)

    assert_equal NO_LONGER_IDLE, delete_inactive_player(picked)
    assert_not_predicate @player.reload, :deleted?
    assert_empty deleted_events(@player)
  end

  test "an account deleted meanwhile is refused and published once" do
    last_seen!(@player, 4.years)
    stale = Accounts::Player.find(@player.id)
    assert delete_inactive_player.success?

    assert_equal NO_LONGER_IDLE, delete_inactive_player(stale)
    assert_equal 1, deleted_events(@player).size
  end

  test "no player or an unsaved one is refused" do
    assert_equal Dry::Monads::Failure(:player_required), delete_inactive_player(nil)
    assert_equal Dry::Monads::Failure(:player_required), delete_inactive_player(Accounts::Player.new)
  end

  test "a failure has a message in both locales" do
    %i[fr en].each do |locale|
      I18n.with_locale(locale) do
        %i[player_required no_longer_idle].each do |code|
          assert_predicate Accounts::DeleteInactivePlayer.failure_message(code), :present?
        end
      end
    end
  end
end
