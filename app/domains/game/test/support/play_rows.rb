require_relative "game_packs"
require_relative "achievement_records"

# Packs, daily bonuses, the weekly goal and its rewards, arranged and read for the tests of the web layer.
module PlayRows
  include GamePacks
  include AchievementRecords

  def create_pack_row!(**attributes) = Game::Pack.create!(attributes)
  def bank_packs(player) = Game::Pack.where(player_id: player.id).to_a
  def pack_count(player = nil) = Game::Pack.where({ player_id: player&.id }.compact).count
  def unopened_pack_count(player) = Game::Pack.where(player_id: player.id, opened_at: nil).count
  def opened_pack_count(player = nil) = Game::Pack.where({ player_id: player&.id }.compact).where.not(opened_at: nil).count
  def reward_pack_count_of(player) = Game::Pack.where(player_id: player.id).reward.count
  def sole_bonus_pack(player) = Game::Pack.where(player_id: player.id).bonus.sole
  def sole_opened_pack(player) = Game::Pack.where(player_id: player.id).where.not(opened_at: nil).sole
  def first_available_pack(player, at) = Game::Pack.where(player_id: player.id).available(at).first
  def pack_with_key(player, idempotency_key) = Game::Pack.find_by!(player_id: player.id, idempotency_key:)
  def pack_reveal_modes(player) = Game::Pack.where(player_id: player.id).order(:id).pluck(:reveal_mode)
  def pack_openings(player) = Game::Pack.where(player_id: player.id).order(:id).pluck(:id, :opened_at, :idempotency_key, :card_back)
  def opening_hours(player) = Game::Pack.where(player_id: player.id).where.not(opened_at: nil).pluck(:opened_local_hour)

  def daily_bonus_claim_count(player = nil) = Game::DailyBonusClaim.where({ player_id: player&.id }.compact).count
  def forget_daily_bonus_claims! = Game::DailyBonusClaim.delete_all

  def week_of(time) = Game::WeeklyGoal.week_start(time)
  def weekly_goal!(week_start:, total:, target:) = Game::WeeklyGoal.create!(week_start:, total:, target:)
  def insert_weekly_goal!(**row) = Game::WeeklyGoal.insert!(row)
  def update_weekly_goal!(week_start, **attributes) = Game::WeeklyGoal.where(week_start:).update_all(attributes)

  def ensure_weekly_goal!(week_start:, total:, target:)
    Game::WeeklyGoal.find_or_create_by!(week_start:) { it.assign_attributes(total:, target:) }
  end

  def weekly_contribution!(player, week_start:, openings: 1)
    Game::WeeklyContribution.create!(player_id: player.id, week_start:, openings:)
  end

  def insert_weekly_contribution!(**row) = Game::WeeklyContribution.insert!(row)
  def sum_weekly_goal! = Game::SumWeeklyGoalJob.new.perform

  def goal_reward!(player, week_start:) = Game::GoalReward.create!(player_id: player.id, week_start:)
  def goal_reward_pack_ids(player) = Game::GoalReward.where(player_id: player.id).pluck(:pack_id)
  def insert_fortunes!(rows) = Game::Fortune.insert_all!(rows)
end
