module Game
  module Market
    # What a player can put up for sale: the editions the market sells with a free copy and a title in the locale, rarest first, then by season, title and ref.
    module SellableCopies
      Copy = Data.define(:ref, :card, :free, :reserved)

      def self.from_sql
        <<~SQL.squish
          FROM game_holdings
          #{EditionJoins.editions} #{EditionJoins.titles(localised: "JOIN")}
         WHERE game_holdings.player_id = :player_id
           AND game_holdings.quantity > game_holdings.reserved
           AND editions.rarity IN (:sold_tiers)
           AND (CAST(:card_slug AS text) IS NULL OR cards.slug = :card_slug)
        SQL
      end
      private_class_method :from_sql

      SELECT = <<~SQL.squish.freeze
        SELECT editions.id, game_holdings.quantity - game_holdings.reserved AS free, game_holdings.reserved
      SQL

      ORDER = <<~SQL.squish.freeze
        ORDER BY editions.rarity DESC, editions.season_number, localised.title COLLATE "C",
                 (cards.slug || ':' || editions.season_number) COLLATE "C"
      SQL

      # One page of the copies the filter keeps; `refs` keeps only those editions.
      def self.call(player, locale: I18n.locale, card_slug: nil, filter: CopyFilter.none, refs: nil, offset: 0, limit: nil)
        return [] if refs&.empty?

        sql = [ SELECT, from_sql, filter.conditions, (refs && "AND editions.id IN (:ids)"), ORDER, (limit && "LIMIT :limit OFFSET :offset") ].compact.join(" ")
        binds = { player_id: player.id, locale: locale.to_s, card_slug:, sold_tiers: SoldRarities.tiers, ids: refs && EntrustableCopies.resolve(refs).values, limit:, offset:,
          **filter.binds }
        rows = Holding.connection.select_rows(Holding.sanitize_sql_array([ sql, binds ]), "Game::Market::SellableCopies")
        cards = Catalog::CardViews.call(rows.map { it.first.to_i }, locale:)
        rows.filter_map do |card_season_id, free, reserved|
          card = cards[card_season_id.to_i]
          Copy.new(ref: EntrustableCopies.ref(card.id, card.season_number), card:, free: free.to_i, reserved: reserved.to_i) if card
        end
      end

      def self.count(player, locale: I18n.locale, card_slug: nil, filter: CopyFilter.none)
        sql = [ "SELECT COUNT(*)", from_sql, filter.conditions ].join(" ")
        binds = { player_id: player.id, locale: locale.to_s, card_slug:, sold_tiers: SoldRarities.tiers, **filter.binds }
        Holding.connection.select_value(Holding.sanitize_sql_array([ sql, binds ]), "Game::Market::SellableCopies").to_i
      end
    end
  end
end
