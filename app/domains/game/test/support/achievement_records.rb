# Achievements of a player, written and read straight.
module AchievementRecords
  def all_unlocked_achievements = Game::AchievementUnlock.pluck(:player_id, :achievement).sort
  def enqueued_achievement_grants = enqueued_jobs.select { it[:job] == Game::GrantAchievementsJob }.map { it[:args].first }

  def record_achievement!(player, key, at: Time.current, claimed: false)
    Game::AchievementUnlock.record(player.id, key, at, claimed:)
  end

  def claim_achievement_straight!(player, key, at: Time.current)
    Game::AchievementUnlock.create!(player_id: player.id, achievement: key, unlocked_at: at, claimed_at: at)
  end

  def offered_achievement_count = Game::Achievements.offered.size
  def offered_achievement_thresholds = Game::Achievements.offered.map(&:threshold)
  def every_achievement_key = Game::Achievements::CATALOGUE.map(&:key)

  def unlocked_achievements(player = @player) = Game::AchievementUnlock.where(player_id: player.id).order(:id).pluck(:achievement)

  def claimed_achievement_count(key = nil) = Game::AchievementUnlock.claimed.where({ achievement: key }.compact).count
end
