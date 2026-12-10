require_relative "friendships"

# Friends, invitations, trades, visits and discoveries, arranged and read for the tests of the web layer.
module SocialRows
  include Friendships

  def friendship_count = Game::Friendship.count
  def delete_every_friendship! = Game::Friendship.delete_all
  def unfriend!(one, two) = Game::Friendship.where(low_player_id: [ one.id, two.id ].min, high_player_id: [ one.id, two.id ].max).delete_all

  def invite!(sender, recipient, **attributes) = Game::Invitation.create!(sender_id: sender.id, recipient_id: recipient.id, **attributes)
  def invitation_count = Game::Invitation.count
  def latest_invitation = Game::Invitation.last
  def sole_invitation = Game::Invitation.sole

  def create_trade_row!(proposer, recipient, **attributes)
    low, high = [ proposer.id, recipient.id ].minmax
    Game::Trade.create!(low_player_id: low, high_player_id: high, proposer_id: proposer.id, recipient_id: recipient.id, **attributes)
  end

  def trade_count = Game::Trade.count
  def sole_trade = Game::Trade.sole
  def latest_trade = Game::Trade.order(:id).last
  def trade_statuses = Game::Trade.order(:created_at).pluck(:status)
  def trade_revision(trade) = Game::Trade.find(trade.id).revision
  def trade_item_rows(trade) = Game::TradeItem.where(trade_id: trade.id).to_a
  def trade_view_count = Game::TradeView.count

  def profile_visit_count = Game::ProfileVisit.count

  def discover!(player, card_season_id, at) = Game::FirstDiscovery.create!(card_season_id:, player_id: player.id, discovered_at: at)
  def forget_discoveries!(card_season_ids = nil) = Game::FirstDiscovery.where({ card_season_id: card_season_ids }.compact).delete_all
  def update_discovery!(card_season_id, **attributes) = Game::FirstDiscovery.where(card_season_id:).update_all(attributes)
  def insert_discoveries!(rows) = Game::FirstDiscovery.insert_all!(rows)
end
