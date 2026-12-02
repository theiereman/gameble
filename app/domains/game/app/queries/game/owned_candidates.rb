module Game
  module OwnedCandidates
    def self.call(player)
      Holding.where(player_id: player.id).where("game_holdings.quantity > 0")
        .joins("JOIN catalog_card_seasons ON catalog_card_seasons.id = game_holdings.card_season_id")
        .where.not(catalog_card_seasons: { duel_attack: nil })
        .order("catalog_card_seasons.id")
        .pluck("catalog_card_seasons.id", "catalog_card_seasons.card_id", "catalog_card_seasons.duel_attack", "catalog_card_seasons.duel_defence")
        .map { DeckBuilder::Candidate.new(*it) }
    end
  end
end
