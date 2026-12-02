module Game
  module ReservedCopies
    Reserved = Data.define(:on_sale, :at_stake, :in_trade)

    SQL = <<~SQL.squish.freeze
      SELECT catalog_card_seasons.card_id, SUM(game_holdings.reserved) AS reserved,
             SUM(LEAST(COALESCE(listed.copies, 0), game_holdings.reserved)) AS on_sale,
             SUM(LEAST(COALESCE(staked.copies, 0), game_holdings.reserved - LEAST(COALESCE(listed.copies, 0), game_holdings.reserved))) AS at_stake
        FROM game_holdings
        JOIN catalog_card_seasons ON catalog_card_seasons.id = game_holdings.card_season_id
        LEFT JOIN (%{listed}) listed ON listed.card_season_id = game_holdings.card_season_id
  LEFT JOIN (%{staked}) staked ON staked.card_season_id = game_holdings.card_season_id
       WHERE game_holdings.player_id = :player_id AND game_holdings.reserved > 0
         AND catalog_card_seasons.card_id IN (:card_ids)
       GROUP BY catalog_card_seasons.card_id
    SQL

    STAKED = <<~SQL.squish.freeze
      SELECT game_duel_stakes.card_season_id, SUM(game_duel_stakes.quantity) AS copies
        FROM game_duel_stakes
        JOIN game_duel_seats ON game_duel_seats.duel_id = game_duel_stakes.duel_id AND game_duel_seats.role = game_duel_stakes.side
       WHERE game_duel_seats.player_id = :player_id AND game_duel_stakes.reserved_at IS NOT NULL
       GROUP BY game_duel_stakes.card_season_id
    SQL

    def self.call(player, card_ids:)
      return {} if player.nil? || card_ids.empty?

      sql = Holding.sanitize_sql_array([ format(SQL, listed: listed(player).to_sql, staked: STAKED), { player_id: player.id, card_ids: card_ids.uniq } ])
      Holding.connection.select_rows(sql, "Game::ReservedCopies").to_h do |card_id, reserved, on_sale, at_stake|
        on_sale = on_sale.to_i
        at_stake = at_stake.to_i
        [ card_id.to_i, Reserved.new(on_sale:, at_stake:, in_trade: [ reserved.to_i - on_sale - at_stake, 0 ].max) ]
      end
    end

    def self.listed(player)
      Market::Listing.open_now.where(seller_id: player.id).group(:card_season_id).select(:card_season_id, Arel.sql("COUNT(*) AS copies"))
    end
    private_class_method :listed
  end
end
