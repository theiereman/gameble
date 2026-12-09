module Game
  # When each player opened a pack, to read and to group.
  module PackOpenings
    def self.call = ReadOnlyRelation.of(Pack.select(:player_id, :opened_at))
  end
end
