module Game
  # The keys of the bell lines a player has read, on whichever device.
  module BellReadKeys
    GROUPED_WANTED_KEY = BellRead::GROUPED_WANTED_KEY

    def self.call(player)
      BellRead.where(player_id: player.id).pluck(:key).to_set
    end

    def self.read_at(player, key) = BellRead.where(player_id: player.id, key:).pick(:read_at)
  end
end
