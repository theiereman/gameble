module LibrarySyncSettings
  extend ActiveSupport::Concern

  included do
    setup { @player = accounts_players(:player) }
  end

  def set(enabled, player: @player) = Accounts::SetSteamLibrarySync.new.call(player:, enabled:)
  def sync_events(player = @player)
    Rails.configuration.event_store.read.stream("Accounts::Player$#{player.id}").of_type(Accounts::SteamLibrarySyncChanged).to_a
  end
end
