module Game
  class SetTier < ApplicationRecord
    self.table_name = "game_set_tiers"

    TIERS = Catalog::TierTable::ALL
    REACHED_BY = %w[pack trade allocation].freeze

    TIER_ORDER_SQL = "unnest(ARRAY[:tiers]::varchar[]) WITH ORDINALITY AS tier_order (tier, position)".freeze

    def self.record_sql
      <<~SQL.squish
        WITH held AS (#{HeldGames.held_sql}),
        candidates AS (
          SELECT DISTINCT members.set_id
            FROM (#{card_seasons}) AS credited
            JOIN (#{card_seasons}) AS published
              ON published.card_id = credited.card_id AND published.season_id = :season_id
            JOIN (#{memberships}) AS members ON members.card_season_id = published.id
           WHERE credited.id IN (:card_season_ids)
        ),
        progress AS (
          SELECT members.set_id, COUNT(held.card_id) AS held
            FROM candidates
            JOIN (#{memberships}) AS members ON members.set_id = candidates.set_id
            JOIN (#{card_seasons}) AS member ON member.id = members.card_season_id
            LEFT JOIN held ON held.card_id = member.card_id
           GROUP BY members.set_id
        ),
        inserted AS (
          INSERT INTO game_set_tiers (player_id, set_id, tier, held, reached_by, pack_id, reached_at, created_at, updated_at)
          SELECT :player_id, progress.set_id, tiers.tier, progress.held, :reached_by, :pack_id, :now, :now, :now
            FROM progress
            JOIN (#{tiers}) AS tiers ON tiers.set_id = progress.set_id AND progress.held >= tiers.required
            JOIN (#{tiers}) AS complete ON complete.set_id = progress.set_id AND complete.tier = 'complete'
            JOIN #{TIER_ORDER_SQL} ON tier_order.tier = tiers.tier
           WHERE tiers.tier = 'complete' OR complete.required >= :smallest_tiered
           ORDER BY progress.set_id, tiers.required, tier_order.position
              ON CONFLICT (player_id, set_id, tier) DO NOTHING
          RETURNING set_id, tier
        )
        SELECT inserted.set_id, inserted.tier
          FROM inserted
          JOIN (#{tiers}) AS tiers ON tiers.set_id = inserted.set_id AND tiers.tier = inserted.tier
          JOIN #{TIER_ORDER_SQL} ON tier_order.tier = inserted.tier
         ORDER BY inserted.set_id, tiers.required, tier_order.position
      SQL
    end

    def self.carried_progress_sql
      <<~SQL.squish
        WITH held AS (#{HeldGames.held_sql}),
        progress AS (
          SELECT members.set_id, COUNT(held.card_id) AS held
            FROM (#{sets}) AS sets
            JOIN (#{memberships}) AS members ON members.set_id = sets.id
            JOIN (#{card_seasons}) AS member ON member.id = members.card_season_id
            LEFT JOIN held ON held.card_id = member.card_id
           WHERE sets.season_id = :season_id
           GROUP BY members.set_id
          HAVING COUNT(held.card_id) > 0
        )
      SQL
    end

    def self.carried_tiers_sql
      <<~SQL.squish
        FROM progress
          JOIN (#{tiers}) AS tiers ON tiers.set_id = progress.set_id AND progress.held >= tiers.required
          JOIN (#{tiers}) AS complete ON complete.set_id = progress.set_id AND complete.tier = 'complete'
          JOIN #{TIER_ORDER_SQL} ON tier_order.tier = tiers.tier
         WHERE tiers.tier = 'complete' OR complete.required >= :smallest_tiered
         ORDER BY progress.set_id, tiers.required, tier_order.position
      SQL
    end

    def self.receive_sql
      <<~SQL.squish
        #{carried_progress_sql}
        INSERT INTO game_set_tiers (player_id, set_id, tier, held, reached_by, pack_id, reached_at, created_at, updated_at)
        SELECT :player_id, progress.set_id, tiers.tier, progress.held, 'allocation', NULL, :now, :now, :now
          #{carried_tiers_sql}
            ON CONFLICT (player_id, set_id, tier) DO NOTHING
        RETURNING set_id, tier
      SQL
    end

    def self.carried_sql = "#{carried_progress_sql} SELECT progress.set_id, tiers.tier #{carried_tiers_sql}"

    def self.card_seasons = Catalog::Relations.card_seasons.facts.to_sql

    def self.memberships = Catalog::Relations.set_memberships.facts.to_sql

    def self.tiers = Catalog::Relations.set_tiers.facts.to_sql

    def self.sets = Catalog::Relations.sets.facts.to_sql

    private_class_method :record_sql, :carried_progress_sql, :carried_tiers_sql, :receive_sql, :carried_sql, :card_seasons, :memberships, :tiers, :sets

    def self.carried(player_id:, season_id:)
      binds = { player_id:, season_id:, tiers: TIERS, smallest_tiered: Catalog::TierTable::SMALLEST_TIERED }
      rows = connection.select_rows(sanitize_sql_array([ carried_sql, binds ]), "Game::SetTier Carried")
      rows.map { |set_id, tier| [ set_id.to_i, tier ] }
    end

    def self.receive(player_id:, season_id:, now:)
      binds = { player_id:, season_id:, now:, tiers: TIERS, smallest_tiered: Catalog::TierTable::SMALLEST_TIERED }
      rows = connection.select_rows(sanitize_sql_array([ receive_sql, binds ]), "Game::SetTier Receive")
      rows.map { |set_id, tier| [ set_id.to_i, tier ] }
    end

    def self.record(player_id:, card_season_ids:, season_id:, reached_by:, pack_id:, now:)
      return [] if card_season_ids.empty?

      binds = { player_id:, card_season_ids: card_season_ids.uniq, season_id:, reached_by:, pack_id:, now:, tiers: TIERS,
                smallest_tiered: Catalog::TierTable::SMALLEST_TIERED }
      rows = connection.select_rows(sanitize_sql_array([ record_sql, binds ]), "Game::SetTier Record")
      rows.map { |set_id, tier| [ set_id.to_i, tier ] }
    end
  end
end
