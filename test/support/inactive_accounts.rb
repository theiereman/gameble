module InactiveAccounts
  extend ActiveSupport::Concern

  included do
    setup do
      @now = Time.current.change(usec: 0)
      @player = accounts_players(:player)
    end
  end

  def delete_inactive_player(player = @player) = Accounts::DeleteInactivePlayer.new.call(player:, now: @now)

  # Last seen, and last changed, `ago`.
  def last_seen!(player, ago) = player.update_columns(last_seen_at: @now - ago, updated_at: @now - ago)

  def deleted_events(player)
    Rails.configuration.event_store.read.stream("Accounts::Player$#{player.id}").of_type(Accounts::PlayerDeleted).to_a
  end
end
