# Game rows the tests that commit for real leave behind.
module CommittedGameRows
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
