require_relative "../../app/domains/accounts/test/support/moderation_records"

module Bans
  extend ActiveSupport::Concern

  include ModerationRecords

  included do
    setup do
      @moderator = accounts_players(:moderator)
      @administrator = accounts_players(:administrator)
      @target = accounts_players(:player)
      @portal = catalog_card_seasons(:portal_one).id
      @depths = catalog_card_seasons(:rare_card_one).id
    end
  end

  def ban(player = @target, staff: @moderator, reason: "Insults in the name") = Accounts::BanPlayer.new.call(staff:, player:, reason:)
  def events(type) = Rails.configuration.event_store.read.of_type(type).to_a
end
