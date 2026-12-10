# Invitations, friendships and trades, written and read straight.
module SocialRecords
  def invite!(sender, recipient, **attributes) = Game::Invitation.create!(sender_id: sender.id, recipient_id: recipient.id, **attributes)
  def pending_invitation_from(sender) = Game::Invitation.pending.find_by!(sender_id: sender.id)

  def invitation_count_naming(player)
    Game::Invitation.where(sender_id: player.id).or(Game::Invitation.where(recipient_id: player.id)).count
  end

  def friendship_count_of(player) = Game::Friendship.of(player.id).count

  def trade_count = Game::Trade.count
  def trade_statuses = Game::Trade.order(:id).pluck(:status)
  def sole_trade = Game::Trade.sole
  def trade_revision(trade_id) = Game::Trade.find(trade_id).revision

  # Removes what was committed for real between these players.
  def purge_social_rows(player_ids)
    trades = Game::Trade.where(proposer_id: player_ids).or(Game::Trade.where(recipient_id: player_ids)).ids
    Game::FeedEntry.where(trade_id: trades).delete_all
    Game::TradeItem.where(trade_id: trades).delete_all
    Game::Trade.where(id: trades).delete_all
    Game::Friendship.where(low_player_id: player_ids).or(Game::Friendship.where(high_player_id: player_ids)).delete_all
    Game::Invitation.where(sender_id: player_ids).or(Game::Invitation.where(recipient_id: player_ids)).delete_all
    [ Game::Holding, Game::SetTier, Game::PlayerState, Game::FeedEntry, Game::WeeklyContribution, Game::Fortune ].each do |model|
      model.where(player_id: player_ids).delete_all
    end
  end
end
