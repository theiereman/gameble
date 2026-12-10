module PushDeviceRegistrations
  extend ActiveSupport::Concern

  included do
    setup do
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
    end
  end

  def register(player: @player, platform: "apple", token: "apns-token-1", locale: "fr")
    Accounts::RegisterPushDevice.new.call(player:, platform:, token:, locale:)
  end
end
