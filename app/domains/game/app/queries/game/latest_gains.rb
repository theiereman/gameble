module Game
  module LatestGains
    def self.call(player, season:, limit:)
      return [] if player.nil? || season.nil?

      Holding.where(player_id: player.id).where("game_holdings.quantity > 0")
        .joins("JOIN (#{Catalog::Relations.card_seasons.facts.of_season(season.id).to_sql}) AS editions ON editions.id = game_holdings.card_season_id")
        .order(Arel.sql("game_holdings.last_gained_at DESC NULLS LAST, editions.rarity DESC, game_holdings.card_season_id"))
        .limit(limit)
        .pluck(:card_season_id)
    end
  end
end
