require_relative "game_packs"

module ServiceGrades
  include GamePacks

  def claim_days(player, count, last: Game::DailyBonusClaim.day_of(Time.current))
    pack = create_pack(player, kind: :bonus)
    Game::DailyBonusClaim.insert_all!(Array.new(count) { { player_id: player.id, day: last - it, pack_id: pack.id } })
  end

  def grade_members(**options) = Game::GradeMembersJob.perform_now(minimum_cohort: 1, **options)

  def complete_sets(player, count)
    Game::SetTier.insert_all!(Array.new(count) do |index|
      { player_id: player.id, set_id: 900_000 + index, tier: "complete", reached_by: "trade", reached_at: Time.current }
    end)
  end
end
