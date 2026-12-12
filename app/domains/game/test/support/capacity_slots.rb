# Slots players have bought.
module CapacitySlots
  def own_slots(player, kind:, bought:) = Game::CapacitySlot.create!(player_id: player.id, kind: kind.to_s, bought:)
  def capacity_slot?(player) = Game::CapacitySlot.exists?(player_id: player.id)
  def bought_slot_total = Game::CapacitySlot.sum(:bought)

  def bought_slots(player, kind) = Game::CapacitySlot.where(player_id: player.id, kind: kind.to_s).pick(:bought)

  def capacity_slot_count(player = nil) = Game::CapacitySlot.where({ player_id: player&.id }.compact).count
end
