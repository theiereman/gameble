module Game
  module HeldGames
    Edition = Data.define(:card_season_id, :copies, :new, :editions, :gained_at)

    def self.held_sql(editions = Catalog::Relations.card_seasons.facts)
      <<~SQL.squish
        SELECT editions.card_id, MAX(editions.rarity) AS rarity, MAX(game_holdings.last_gained_at) AS gained_at
          FROM game_holdings
          JOIN (#{editions.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
         GROUP BY editions.card_id
      SQL
    end

    EDITION_ORDER = <<~SQL.squish.freeze
      editions.rarity DESC NULLS LAST, (editions.season_id = :season_id) DESC, editions.id DESC
    SQL

    def self.call(player_id, card_ids: nil)
      return {} if card_ids&.empty?

      sql = "SELECT held.card_id, held.rarity FROM (#{held_sql}) AS held"
      sql += " WHERE held.card_id IN (:card_ids)" if card_ids
      rows = Holding.connection.select_rows(Holding.sanitize_sql_array([ sql, { player_id:, card_ids: } ]), "Game::HeldGames")
      rows.to_h { |card_id, rarity| [ card_id.to_i, rarity&.to_i ] }
    end

    def self.among_players(player_ids, card_ids:)
      return {} if card_ids.empty?

      sql = Holding.sanitize_sql_array([ <<~SQL.squish, { player_ids: } ])
        SELECT DISTINCT game_holdings.player_id, editions.card_id
          FROM game_holdings
          JOIN (#{Catalog::Relations.card_seasons.facts.of_cards(card_ids).to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id IN (:player_ids) AND game_holdings.quantity > 0
      SQL
      Holding.connection.select_rows(sql, "Game::HeldGames.among_players")
        .each_with_object({}) { |(player_id, card_id), held| (held[player_id.to_i] ||= Set.new) << card_id.to_i }
    end

    def self.count(player)
      return 0 if player.nil?

      sql = Holding.sanitize_sql_array([ "SELECT COUNT(*) FROM (#{held_sql}) AS held", { player_id: player.id } ])
      Holding.connection.select_value(sql, "Game::HeldGames.count").to_i
    end

    def self.by_rarity(player)
      tally_by_rarity(player, held_sql, player_id: player&.id)
    end

    def self.held_before_opening
      <<~SQL.squish
        SELECT editions.card_id, MAX(editions.rarity) AS rarity
          FROM game_holdings
          JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
         WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
           AND game_holdings.created_at <> :opened_at
         GROUP BY editions.card_id
      SQL
    end
    private_class_method :held_before_opening

    def self.by_rarity_before_opening(player, pack)
      tally_by_rarity(player, held_before_opening, player_id: player&.id, opened_at: pack.opened_at)
    end

    def self.tally_by_rarity(player, held, **binds)
      counts = Catalog::Rarity::TIERS.keys.index_with(0)
      return counts if player.nil?

      sql = Holding.sanitize_sql_array([
        "SELECT held.rarity, COUNT(*) FROM (#{held}) AS held WHERE held.rarity IS NOT NULL GROUP BY held.rarity", binds
      ])
      Holding.connection.select_rows(sql, "Game::HeldGames.by_rarity").each { |tier, games| counts[tier.to_i] = games.to_i }
      counts
    end
    private_class_method :tally_by_rarity

    def self.editions(player, card_ids:, season:)
      return {} if player.nil? || card_ids.empty?

      sql = Holding.sanitize_sql_array([ editions_sql(card_ids.uniq), { player_id: player.id, season_id: season.id } ])
      Holding.connection.select_all(sql, "Game::HeldGames.editions").cast_values.to_h do |card_id, card_season_id, copies, fresh, editions, gained_at|
        [ card_id, Edition.new(card_season_id:, copies: copies.to_i, new: fresh, editions: editions.to_i, gained_at:) ]
      end
    end

    def self.editions_sql(card_ids)
      <<~SQL.squish
        SELECT DISTINCT ON (editions.card_id) editions.card_id, game_holdings.card_season_id,
               SUM(game_holdings.quantity) OVER games AS copies,
               BOOL_OR(#{CollectionSlots::NEW}) OVER games AS new,
               COUNT(*) OVER games AS editions,
               MAX(game_holdings.last_gained_at) OVER games AS gained_at
          FROM game_holdings
          JOIN (#{Catalog::Relations.card_seasons.facts.of_cards(card_ids).to_sql}) AS editions ON editions.id = game_holdings.card_season_id
          LEFT JOIN game_player_states ON game_player_states.player_id = game_holdings.player_id
         WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
        WINDOW games AS (PARTITION BY editions.card_id)
         ORDER BY editions.card_id, #{EDITION_ORDER}
      SQL
    end
    private_class_method :editions_sql
  end
end
