module Game
  class SlotBought < RubyEventStore::Event
    def self.with(player_id:, kind:, price:, settings_id:, goal_id: nil) = new(data: { player_id:, kind:, goal_id:, price:, settings_id: })
  end
end
