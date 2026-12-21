module Game
  module CompletingCard
    def self.sql
      <<~SQL.squish
        WITH card_seasons AS (#{Catalog::CardSeasonFacts.call.to_sql}),
        members AS (
          SELECT member.card_id
            FROM (#{Catalog::SetMembershipFacts.call.to_sql}) AS memberships
            JOIN card_seasons AS member ON member.id = memberships.card_season_id
           WHERE memberships.set_id = :set_id
        ),
        first_copies AS (
          SELECT DISTINCT ON (editions.card_id) game_holdings.card_season_id, game_holdings.created_at
            FROM game_holdings
            JOIN card_seasons AS editions ON editions.id = game_holdings.card_season_id
           WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
             AND editions.card_id IN (SELECT members.card_id FROM members)
           ORDER BY editions.card_id, game_holdings.created_at, game_holdings.card_season_id
        )
        SELECT card_season_id FROM first_copies ORDER BY created_at DESC, card_season_id DESC LIMIT 1
      SQL
    end
    private_class_method :sql

    def self.call(player, set_id:)
      Holding.connection.select_value(Holding.sanitize_sql_array([ sql, { player_id: player.id, set_id: } ]), "Game::CompletingCard")
    end
  end
end
