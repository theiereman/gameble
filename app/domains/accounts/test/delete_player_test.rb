require "test_helper"
require "support/player_deletions"

# Accounts::DeletePlayer on the account itself: the record stays, anonymised, the Steam id is released and the
# other players are untouched.
class Accounts::DeletePlayerTest < ActiveSupport::TestCase
  include PlayerDeletions

  def deleted_events
    Rails.configuration.event_store.read.of_type(Accounts::PlayerDeleted).to_a
  end

  test "the record stays, anonymised: no Steam id, no name, a new token, deleted_at; PlayerDeleted carries its id only" do
    @player.update!(persona_name: "Gabe", menu_theme: "rpg", folded_notes: [ "window:1" ])
    token = @player.token

    result = travel_to(Time.utc(2026, 10, 7, 12)) { delete_account }

    assert_equal @player, result.value!
    @player.reload
    assert_nil @player.steam_id
    assert_nil @player.persona_name
    assert_nil @player.menu_theme
    assert_empty @player.folded_notes
    assert_not_equal token, @player.token
    assert_match(/\A[1-9A-HJ-NP-Za-km-z]{24}\z/, @player.token)
    assert_equal Time.utc(2026, 10, 7, 12), @player.deleted_at
    assert_predicate @player, :deleted?
    assert_nil Accounts::PlayerByToken.call(token)

    events = Rails.configuration.event_store.read.stream("Accounts::Player$#{@player.id}").of_type(Accounts::PlayerDeleted).to_a
    assert_equal 1, events.size
    assert_equal({ player_id: @player.id }, events.first.data)
  end

  test "the feedback a player wrote goes with the account; another player's stays" do
    Accounts::SendFeedback.new.call(player: @player, feature: "duels", message: "Mine").value!
    Accounts::SendFeedback.new.call(player: @other, feature: "duels", message: "Theirs").value!

    assert delete_account.success?

    assert_equal [ "Theirs" ], Accounts::Feedback.pluck(:message)
  end

  test "the identity rows go with the account; another player keeps theirs" do
    Accounts::Identity.create!(player: @player, provider: "google", uid: "g-1")
    other_rows = Accounts::Identity.where(player_id: @other.id).count

    assert delete_account.success?

    assert_not Accounts::Identity.exists?(player_id: @player.id)
    assert_equal other_rows, Accounts::Identity.where(player_id: @other.id).count
  end

  test "the last-seen time and the last export are erased, and a last-seen write queued before the deletion writes nothing" do
    @player.update_columns(last_seen_at: 10.minutes.ago)
    Accounts::RecordExport.new.call(player: @player, at: 1.day.ago) { "{}" }.value!
    delete_account
    assert_not Accounts::DataExport.exists?(player_id: @player.id)

    assert_nil @player.reload.last_seen_at
    assert_nil @player.last_exported_at
    assert_equal Dry::Monads::Success(false), Accounts::NoteLastSeen.new.call(player_id: @player.id, at: Time.current)
    assert_nil @player.reload.last_seen_at
  end

  test "no player, an unsaved, a banned or a deleted one is refused, and nothing is published" do
    assert_equal Dry::Monads::Failure(:player_required), delete_account(nil)
    assert_equal Dry::Monads::Failure(:player_required), delete_account(Accounts::Player.new)
    assert_equal Dry::Monads::Failure(:player_required), delete_account(accounts_players(:banned))
    assert_empty deleted_events

    delete_account
    assert_equal Dry::Monads::Failure(:player_required), delete_account
    assert_equal 1, deleted_events.size
  end

  test "a stale copy of a player deleted meanwhile is refused under the row lock" do
    stale = Accounts::Player.find(@player.id)
    delete_account

    assert_equal Dry::Monads::Failure(:player_required), delete_account(stale)
    assert_equal 1, deleted_events.size
  end

  test "a failure has a message in both locales" do
    %i[fr en].each do |locale|
      I18n.with_locale(locale) { assert_predicate Accounts::DeletePlayer.failure_message(:player_required), :present? }
    end
  end

  test "the database refuses a deleted player who still has a Steam id" do
    assert_raises(ActiveRecord::StatementInvalid) { @player.update_column(:deleted_at, Time.current) }
  end
end
