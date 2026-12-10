# Achievements, tiers and showcases of a player, written and read straight.
module AchievementRecords
  def unlocked_achievements(player) = Game::AchievementUnlock.where(player_id: player.id).order(:id).pluck(:achievement)

  def all_unlocked_achievements = Game::AchievementUnlock.pluck(:player_id, :achievement).sort

  def record_daily_bonus_claim(player, day:, pack:)
    Game::DailyBonusClaim.create!(player_id: player.id, day:, pack_id: pack.id)
  end

  def enqueued_achievement_grants = enqueued_jobs.select { it[:job] == Game::GrantAchievementsJob }.map { it[:args].first }

  def fill_showcase(player, card_season_ids)
    card_season_ids.each_with_index { |card_season_id, position| Game::ShowcaseEntry.create!(player_id: player.id, card_season_id:, position:) }
  end

  def award_set_tier(player, set_id, tier, reached_by: "trade")
    Game::SetTier.insert_all!([ { player_id: player.id, set_id:, tier: tier.to_s, reached_by:, reached_at: Time.current } ])
  end
end
