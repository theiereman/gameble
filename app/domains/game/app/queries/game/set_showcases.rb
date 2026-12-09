module Game
  module SetShowcases
    SMALL_SET = 5
    BEST_SHOWN = 3

    Showcase = Data.define(:slots, :others, :last_gained)
    Slot = Data.define(:card, :rarity) do
      def owned? = !card.nil?
    end
    LastGained = Data.define(:card, :gained_at)
    Member = Data.define(:size, :rarity, :held_id, :held_rarity, :gained_at) do
      def shown_held? = !held_id.nil? && !held_rarity.nil?
    end
    Pick = Data.define(:shown, :others, :latest) do
      def card_ids = [ *shown.filter_map(&:held_id), latest&.held_id ].compact.uniq
    end

    def self.game_set_members
      <<~SQL.squish
        members AS (
          SELECT memberships.set_id, memberships.position, memberships.id AS membership_id, member.card_id, member.rarity,
                 COUNT(*) OVER (PARTITION BY memberships.set_id) AS size
            FROM (#{Catalog::Relations.set_memberships.facts.to_sql}) AS memberships
            JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS member ON member.id = memberships.card_season_id
           WHERE memberships.set_id IN (:set_ids)
        )
      SQL
    end

    CUSTOM_SET_GAMES = <<~SQL.squish.freeze
      picked AS (
        SELECT custom_sets.token AS set_id, games.id AS position, games.card_id,
               COUNT(*) OVER (PARTITION BY games.custom_set_id) AS size
          FROM game_custom_set_games AS games
          JOIN game_custom_sets AS custom_sets ON custom_sets.id = games.custom_set_id
         WHERE custom_sets.player_id = :player_id AND custom_sets.token IN (:tokens)
      )
    SQL

    CUSTOM_SET_MEMBERS = <<~SQL.squish.freeze
      members AS (
        SELECT picked.set_id, picked.position, picked.position AS membership_id, picked.card_id, latest.rarity, picked.size
          FROM picked
          LEFT JOIN latest ON latest.card_id = picked.card_id
      )
    SQL

    def self.shown
      <<~SQL.squish
        shown_editions AS (
          SELECT DISTINCT ON (editions.card_id) editions.card_id, game_holdings.card_season_id,
                 editions.rarity, MAX(game_holdings.last_gained_at) OVER games AS gained_at
            FROM game_holdings
            JOIN (#{Catalog::Relations.card_seasons.facts.to_sql}) AS editions ON editions.id = game_holdings.card_season_id
           WHERE game_holdings.player_id = :player_id AND game_holdings.quantity > 0
             AND editions.card_id IN (SELECT members.card_id FROM members)
          WINDOW games AS (PARTITION BY editions.card_id)
           ORDER BY editions.card_id, #{HeldGames::EDITION_ORDER}
        )
        SELECT members.set_id, members.size, members.rarity, shown_editions.card_season_id, shown_editions.rarity, shown_editions.gained_at
          FROM members
          LEFT JOIN shown_editions ON shown_editions.card_id = members.card_id
         WHERE shown_editions.card_id IS NOT NULL OR members.size <= :small_set
         ORDER BY members.set_id, members.position, members.membership_id
      SQL
    end

    def self.call(player, set_ids:, season:, locale:)
      return {} if player.nil? || season.nil? || set_ids.empty?

      showcases("WITH #{game_set_members}, #{shown}", player:, season:, locale:, set_ids: set_ids.uniq)
    end

    def self.custom_sets(player, tokens:, season:, locale:)
      return {} if player.nil? || season.nil? || tokens.empty?

      showcases(custom_set_sql, player:, season:, locale:, tokens: tokens.uniq)
    end

    def self.showcases(sql, player:, season:, locale:, **binds)
      picks = members_by_set(sql, player:, season:, **binds).transform_values { pick(it) }
      views = Catalog::CardViews.call(picks.values.flat_map(&:card_ids), locale:)
      picks.transform_values { showcase(it, views) }
    end

    def self.custom_set_sql
      latest = Catalog::LatestPublishedCardSeasons.rarities.where(Catalog::Relations.card_seasons.arel_table[:card_id].in(Arel.sql("SELECT picked.card_id FROM picked"))).to_sql
      "WITH #{CUSTOM_SET_GAMES}, latest AS (#{latest}), #{CUSTOM_SET_MEMBERS}, #{shown}"
    end

    def self.members_by_set(sql, player:, season:, **binds)
      query = Holding.sanitize_sql_array([ sql, { player_id: player.id, season_id: season.id, small_set: SMALL_SET, **binds } ])
      rows = Holding.connection.select_all(query, "Game::SetShowcases").cast_values
      rows.group_by(&:first).transform_values do |set_rows|
        set_rows.map do |_set_id, size, rarity, held_id, held_rarity, gained_at|
          Member.new(size:, rarity: rarity_name(rarity), held_id:, held_rarity:, gained_at:)
        end
      end
    end

    def self.pick(members)
      held = members.select(&:shown_held?)
      shown = members.first.size <= SMALL_SET ? members.select { it.held_id.nil? || it.shown_held? } : best(held)
      Pick.new(shown:, others: held.size - shown.count(&:held_id), latest: held.select(&:gained_at).max_by(&:gained_at))
    end

    def self.showcase(pick, views)
      slots = pick.shown.filter_map do |member|
        next Slot.new(card: nil, rarity: member.rarity) if member.held_id.nil?

        views[member.held_id]&.then { Slot.new(card: it, rarity: it.rarity) }
      end
      last_gained = pick.latest&.then { |latest| views[latest.held_id]&.then { LastGained.new(card: it, gained_at: latest.gained_at) } }
      Showcase.new(slots:, others: pick.others, last_gained:)
    end

    def self.best(held)
      held.each_with_index.sort_by { |member, index| [ -member.held_rarity, index ] }.first(BEST_SHOWN).map(&:first)
    end

    def self.rarity_name(rarity)
      Catalog::Rarity::TIERS[rarity]&.to_s
    end

    private_class_method :game_set_members, :shown, :showcases, :custom_set_sql, :members_by_set, :pick, :showcase, :best, :rarity_name
  end
end
