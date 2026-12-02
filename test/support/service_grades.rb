require_relative "game_packs"

# Builds the figures the services measure straight into the tables: days of
# daily bonus claimed up to a given day, and sets completed.
module ServiceGrades
  include GamePacks

  def claim_days(player, count, last: Game::DailyBonusClaim.day_of(Time.current))
    pack = create_pack(player, kind: :bonus)
    Game::DailyBonusClaim.insert_all!(Array.new(count) { { player_id: player.id, day: last - it, pack_id: pack.id } })
  end

  def complete_sets(player, count)
    Game::SetTier.insert_all!(Array.new(count) do |index|
      { player_id: player.id, set_id: 900_000 + index, tier: "complete", reached_by: "trade", reached_at: Time.current }
    end)
  end
end
