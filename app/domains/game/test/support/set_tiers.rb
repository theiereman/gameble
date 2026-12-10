# Set tiers players reached, written and read straight.
module SetTiers
  def set_tier_count = Game::SetTier.count
  def forget_set_tiers!(player) = Game::SetTier.where(player_id: player.id).delete_all
  def insert_reached_tiers!(rows) = Game::SetTier.insert_all!(rows)
  def set_tier_reached?(player) = Game::SetTier.exists?(player_id: player.id)

  def record_set_tier!(player, set_id, tier, reached_by: "trade", reached_at: Time.current, held: nil, pack_id: nil)
    Game::SetTier.create!(player_id: player.id, set_id:, tier: tier.to_s, reached_by:, reached_at:, held:, pack_id:)
  end
end
