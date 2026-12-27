require_relative "game_packs"

# Everything Game holds about a player, counted.
module PlayerFootprint
  include GamePacks

  def game_rows(player)
    mine = { player_id: player.id }
    { packs: pack_count(player),
      holdings: Game::Holding.where(mine).count,
      showcase: Game::ShowcaseEntry.where(mine).count,
      feed: Game::FeedEntry.where(mine).count,
      claims: Game::DailyBonusClaim.where(mine).count,
      codes: Game::FriendCode.where(mine).count,
      missions: Game::MissionCompletion.where(mine).count,
      rewards: Game::GoalReward.where(mine).count,
      achievements: Game::AchievementUnlock.where(mine).count,
      card_backs: Game::CardBackUnlock.where(mine).count,
      avatar_choices: Game::AvatarChoice.where(mine).count,
      personal_messages: Game::PersonalMessageView.where(mine).count,
      states: Game::PlayerState.where(mine).count }
  end

  def deck_count = Game::Deck.count
end
