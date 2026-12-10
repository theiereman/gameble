# Slots a player has bought.
module CapacitySlots
  def own_slots(player, kind:, bought:) = Game::CapacitySlot.create!(player_id: player.id, kind: kind.to_s, bought:)
end
