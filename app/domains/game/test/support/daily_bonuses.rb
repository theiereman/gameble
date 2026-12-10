# Daily bonus claims, written and counted straight.
module DailyBonuses
  def record_daily_bonus_claim(player, day:, pack:)
    Game::DailyBonusClaim.create!(player_id: player.id, day:, pack_id: pack.id)
  end

  def daily_bonus_claim_count(player = nil) = Game::DailyBonusClaim.where({ player_id: player&.id }.compact).count
  def forget_daily_bonus_claims! = Game::DailyBonusClaim.delete_all
  def daily_bonus_day(time = Time.current) = Game::DailyBonusClaim.day_of(time)
end
