module Bans
  extend ActiveSupport::Concern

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
  def history = Accounts::ModerationAction.order(:id).map { [ it.kind, it.player, it.staff, it.reason ] }
  def stranger(number) = Accounts::Player.create!(steam_id: "7656119796031#{number.to_s.rjust(4, "0")}")
  def report(reported, reporter: stranger(@reporters = (@reporters || 100) + 1), reason: "cheating")
    Accounts::Report.create!(reporter:, reported:, reason:)
  end

  def events(type) = Rails.configuration.event_store.read.of_type(type).to_a
end
