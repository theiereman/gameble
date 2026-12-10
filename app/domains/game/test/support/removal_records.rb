# What a removed or released player may still hold, written and read straight.
module RemovalRecords
  def reach_set_tier(player, set_id, tier, held: 1, reached_by: "trade", reached_at: Time.current)
    Game::SetTier.create!(player_id: player.id, set_id:, tier: tier.to_s, held:, reached_by:, reached_at:)
  end

  def showcased?(player, card_season_id) = Game::ShowcaseEntry.exists?(player_id: player.id, card_season_id:)

  def reaction_reactor_ids(entry) = Game::ReactionNotice.where(feed_entry_id: entry.id).order(:id).pluck(:reactor_id)

  def reaction_notice_count(**where) = Game::ReactionNotice.where(where).count

  def bought_slots(player, kind:) = Game::CapacitySlot.where(player_id: player.id, kind: kind.to_s).pick(:bought)

  def capacity_slot_count(**where) = Game::CapacitySlot.where(where).count

  def bought_slot_total = Game::CapacitySlot.sum(:bought)

  def custom_set_count = Game::CustomSet.count

  def deck_count = Game::Deck.count

  def weekly_contribution_count = Game::WeeklyContribution.count
end
