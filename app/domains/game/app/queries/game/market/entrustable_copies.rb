module Game
  module Market
    # What a player can entrust: every unreserved copy of an edition that has a rarity, with what the Brotherhood pays for it,
    # most valuable first, then by season, title and ref.
    module EntrustableCopies
      Copy = Data.define(:ref, :title, :rarity, :season_number, :free, :owned, :value, :card)

      REF_FORMAT = /\A(?<slug>[^:]+):(?<season>\d+)\z/

      def self.from_sql
        <<~SQL.squish
          FROM game_holdings
          #{EditionJoins.editions} #{EditionJoins.titles}
         WHERE game_holdings.player_id = :player_id
           AND game_holdings.quantity > game_holdings.reserved
           AND editions.rarity IS NOT NULL
           AND (CAST(:card_slug AS text) IS NULL OR cards.slug = :card_slug)
        SQL
      end

      COLUMNS = <<~SQL.squish.freeze
        SELECT editions.id, cards.slug, editions.season_number, editions.rarity,
               game_holdings.quantity - game_holdings.reserved AS free, game_holdings.quantity AS owned,
               COALESCE(localised.title, fallback.title, cards.slug) AS title
      SQL

      ORDER = <<~SQL.squish.freeze
        ORDER BY %<value>s DESC, editions.season_number, COALESCE(localised.title, fallback.title, cards.slug) COLLATE "C",
                 (cards.slug || ':' || editions.season_number) COLLATE "C"
      SQL

      # One page of the copies the filter keeps, with the card to draw when `cards` is set; `refs` keeps only those editions.
      def self.call(player, settings:, locale: I18n.locale, card_slug: nil, filter: CopyFilter.none, refs: nil, offset: 0, limit: nil, cards: true)
        return [] if refs&.empty?

        sql = [ COLUMNS, from_sql, filter.conditions, (refs && "AND editions.id IN (:ids)"), format(ORDER, value: value_sql(settings)),
          (limit && "LIMIT :limit OFFSET :offset") ].compact.join(" ")
        binds = { player_id: player.id, locale: locale.to_s, card_slug:, ids: refs && resolve(refs).values, limit:, offset:, **filter.binds }
        rows = Holding.connection.select_rows(Holding.sanitize_sql_array([ sql, binds ]), "Game::Market::EntrustableCopies")
        views = cards ? Catalog::CardViews.call(rows.map { it.first.to_i }, locale:) : {}
        rows.map { |row| copy(row, settings, views) }
      end

      def self.count(player, locale: I18n.locale, card_slug: nil, filter: CopyFilter.none)
        sql = [ "SELECT COUNT(*)", from_sql, filter.conditions ].join(" ")
        binds = { player_id: player.id, locale: locale.to_s, card_slug:, **filter.binds }
        Holding.connection.select_value(Holding.sanitize_sql_array([ sql, binds ]), "Game::Market::EntrustableCopies").to_i
      end

      def self.copy((card_season_id, slug, season_number, rarity, free, owned, title), settings, views)
        rarity = Catalog::Rarity::TIERS.fetch(rarity.to_i)
        Copy.new(ref: ref(slug, season_number), title:, rarity:, season_number: season_number.to_i, free: free.to_i, owned: owned.to_i,
          value: settings.entrustment(rarity), card: views[card_season_id.to_i])
      end
      private_class_method :copy

      def self.value_sql(settings)
        branches = Catalog::Rarity::TIERS.map { |tier, rarity| "WHEN #{tier} THEN #{Integer(settings.entrustment(rarity))}" }
        "CASE editions.rarity #{branches.join(" ")} END"
      end
      private_class_method :value_sql, :from_sql

      def self.ref(slug, season_number) = "#{slug}:#{season_number}"

      # Card-season ids by the refs a form submits; an unknown ref is left out.
      def self.resolve(refs)
        parsed = refs.filter_map { |ref| (match = REF_FORMAT.match(ref.to_s)) && [ ref.to_s, match[:slug], match[:season].to_i ] }
        return {} if parsed.empty?

        found = Catalog::Relations.card_seasons.select(:id).with_slug.with_season_number.of_slugs(parsed.map { it[1] }).of_season_numbers(parsed.map { it[2] })
          .to_h { |edition| [ ref(edition.slug, edition.season_number), edition.id ] }
        parsed.to_h { |ref, *| [ ref, found[ref] ] }.compact
      end
    end
  end
end
