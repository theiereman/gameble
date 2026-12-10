module Steam
  module OwnedCards
    def self.call(steam_id:) = OwnedGames.call(steam_id:)
  end
end
