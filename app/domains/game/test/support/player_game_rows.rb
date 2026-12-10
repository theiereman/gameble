require_relative "pack_reads"

# What Game holds about a player, counted, and the rows only their account's release removes.
module PlayerGameRows
  include PackReads

  def game_rows(player)
    mine = { player_id: player.id }
    { packs: pack_count(player),
      holdings: Game::Holding.where(mine).count,
      showcase: Game::ShowcaseEntry.where(mine).count,
      feed: Game::FeedEntry.where(mine).count,
      claims: Game::DailyBonusClaim.where(mine).count,
      codes: Game::FriendCode.where(mine).count,
      rewards: Game::GoalReward.where(mine).count,
      achievements: Game::AchievementUnlock.where(mine).count,
      card_backs: Game::CardBackUnlock.where(mine).count,
      avatar_choices: Game::AvatarChoice.where(mine).count,
      states: Game::PlayerState.where(mine).count }
  end

  def unlock_card_back!(player, back, at = Time.current) = Game::CardBackUnlock.record(player.id, back, at)
  def active_card_back_of(player) = Game::PlayerState.where(player_id: player.id).pick(:active_card_back)
  def choose_avatar!(player, avatar) = Game::AvatarChoice.create!(player_id: player.id, event_id: SecureRandom.uuid, avatar:)
  def record_achievement!(player, achievement, at) = Game::AchievementUnlock.record(player.id, achievement, at)
  def held_card_season_id(player) = Game::Holding.where(player_id: player.id).pick(:card_season_id)
  def set_tier_reached?(player) = Game::SetTier.exists?(player_id: player.id)
  def capacity_slot?(player) = Game::CapacitySlot.exists?(player_id: player.id)
end
