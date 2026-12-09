module Game
  # The copies each player holds of each card season, to read and to join; `reserved` is how many of them are held back.
  module HoldingFacts
    def self.call = ReadOnlyRelation.of(Holding.select(:player_id, :card_season_id, :quantity, :reserved))
  end
end
