module Game
  module LockedHoldings
    def self.of(player_id, card_season_ids)
      Holding.where(player_id:, card_season_id: card_season_ids).order(:card_season_id).lock.index_by(&:card_season_id)
    end
  end
end
