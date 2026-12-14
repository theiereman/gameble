module Game
  class GrandInventory
    SCOPES = %i[all current week].freeze
    STATES = %w[found all missing mine].freeze
    DEFAULT_STATE = "all"

    Discovery = Data.define(:card, :player, :discovered_at)

    SetProgress = Data.define(:set_id, :found, :total, :completed_at) do
      def complete? = found == total

      def missing = total - found
    end

    def self.discoveries_sql
      <<~SQL.squish
        SELECT DISTINCT ON (editions.card_id) editions.card_id, game_first_discoveries.player_id, game_first_discoveries.discovered_at
          FROM game_first_discoveries
          JOIN (#{Catalog::CardSeasonFacts.call.to_sql}) AS editions ON editions.id = game_first_discoveries.card_season_id
         WHERE editions.card_id IN (SELECT card_id FROM (#{Catalog::CardSeasonFacts.call.rated.to_sql}) AS published WHERE published.season_id = :season_id)
           AND (:all_seasons OR editions.season_id = :season_id)
         ORDER BY editions.card_id, game_first_discoveries.discovered_at, game_first_discoveries.id
      SQL
    end

    def self.states(asked, viewer: nil)
      offered = viewer ? STATES : STATES - [ "mine" ]
      chosen = offered & Array(asked).map(&:to_s)
      chosen -= [ DEFAULT_STATE ] if chosen.size > 1
      chosen.presence || [ DEFAULT_STATE ]
    end

    attr_reader :scope, :season

    def initialize(seasons: :all, season: Catalog::PublishedSeason.call, locale: I18n.locale)
      raise ArgumentError, "unknown scope #{seasons.inspect}" unless SCOPES.include?(seasons)

      @scope = seasons
      @season = season
      @locale = locale
    end

    def total = @total ||= @cards ? cards.size : count_of(cards_sql)

    def found_count = @found_count ||= @found ? found.size : count_of(discoveries_sql)

    def found?(card) = found.key?(card_id_of(card))

    def pioneer_of(card) = pioneers_of([ card_id_of(card) ]).values.first

    def pioneers_of(card_ids)
      ids = card_ids.select { found.key?(it) && cards.key?(it) }
      return {} if ids.empty?

      players = Accounts::PlayerDirectory.call.where(id: ids.map { found[it].first }.uniq).index_by(&:id)
      views = Catalog::CardViews.call(ids.map { cards[it].first }, locale: @locale)
      ids.to_h do |card_id|
        player_id, discovered_at = found[card_id]
        [ card_id, Discovery.new(card: views[cards[card_id].first], player: players[player_id], discovered_at:) ]
      end
    end

    def latest_discovery
      return @latest_discovery if defined?(@latest_discovery)

      player_id, discovered_at, card_season_id = rows(latest_sql).first
      @latest_discovery = card_season_id && Discovery.new(card: Catalog::CardViews.call([ card_season_id ], locale: @locale)[card_season_id],
        player: Accounts::PlayerDirectory.call.find_by(id: player_id), discovered_at:)
    end

    def found_since(time)
      count_of("SELECT * FROM (#{discoveries_sql}) AS inventory WHERE inventory.discovered_at >= :time", time:)
    end

    def per_rarity
      tally = Catalog::Rarity::TIERS.values.index_with { [ 0, 0 ] }
      cards.each do |card_id, (_card_season_id, rarity)|
        found_total = tally.fetch(rarity)
        found_total[0] += 1 if found.key?(card_id)
        found_total[1] += 1
      end
      tally
    end

    def set_progress(set)
      progress = set_progresses(kind: set.kind, key: set.key).first
      progress ? [ progress.found, progress.total ] : [ 0, 0 ]
    end

    def set_progresses(kind: nil, key: nil)
      return [] if season.nil?

      rows(set_progress_sql, set_kind: kind, set_key: key).map do |set_id, found_count, total, last_found|
        SetProgress.new(set_id:, found: found_count, total:, completed_at: (last_found if found_count == total))
      end
    end

    def cards_in_order(relation, states:, viewer: nil)
      relation = relation.left_joined_by_card(FirstDiscovery.sanitize_sql_array([ discoveries_sql, binds ]), as: "inventory")
      chosen = self.class.states(states, viewer:)
      relation = relation.where(chosen.map { "(#{state_condition(it, viewer)})" }.join(" OR ")) unless chosen.include?(DEFAULT_STATE)
      relation.reorder(Arel.sql("inventory.discovered_at DESC NULLS LAST"), :number, :id)
    end

    private
      def discoveries_sql
        return self.class.discoveries_sql unless scope == :week

        "SELECT * FROM (#{self.class.discoveries_sql}) AS discoveries WHERE discoveries.discovered_at >= :week_start"
      end

      def binds
        @binds ||= { season_id: season&.id, all_seasons: scope != :current, week_start: Time.current.utc.beginning_of_week(:monday) }
      end

      def cards_sql
        "SELECT card_id, id, rarity FROM (#{Catalog::CardSeasonFacts.call.rated.to_sql}) AS published WHERE published.season_id = :season_id"
      end

      def set_progress_sql
        <<~SQL.squish
          SELECT members.set_id, COUNT(inventory.card_id) AS found, COUNT(*) AS total, MAX(inventory.discovered_at) AS last_found
            FROM (#{Catalog::SetMembershipFacts.call.to_sql}) AS members
            JOIN (#{Catalog::CardSeasonFacts.call.rated.to_sql}) AS member ON member.id = members.card_season_id
            LEFT JOIN (#{discoveries_sql}) AS inventory ON inventory.card_id = member.card_id
           WHERE member.season_id = :season_id
             AND (CAST(:set_kind AS varchar) IS NULL OR members.set_id IN (
               SELECT id FROM (#{Catalog::SetFacts.call.to_sql}) AS sets WHERE sets.season_id = :season_id AND sets.kind = :set_kind AND sets.key = :set_key
             ))
           GROUP BY members.set_id
        SQL
      end

      def latest_sql
        <<~SQL.squish
          SELECT inventory.player_id, inventory.discovered_at, published.id
            FROM (#{discoveries_sql}) AS inventory
            JOIN (#{Catalog::CardSeasonFacts.call.to_sql}) AS published ON published.card_id = inventory.card_id AND published.season_id = :season_id
           ORDER BY inventory.discovered_at DESC, inventory.card_id DESC
           LIMIT 1
        SQL
      end

      def state_condition(state, viewer)
        case state
        when "found" then "inventory.card_id IS NOT NULL"
        when "missing" then "inventory.card_id IS NULL"
        when "mine" then FirstDiscovery.sanitize_sql_array([ "inventory.player_id = ?", viewer.id ])
        end
      end

      def card_id_of(card)
        card.is_a?(Integer) ? card : card.try(:card_id) || card.id
      end

      def cards
        @cards ||= rows(cards_sql).to_h { |card_id, id, rarity| [ card_id, [ id, Catalog::Rarity::TIERS.fetch(rarity) ] ] }
      end

      def found
        @found ||= rows(discoveries_sql).to_h { |card_id, player_id, discovered_at| [ card_id, [ player_id, discovered_at ] ] }
      end

      def count_of(sql, **extra)
        rows("SELECT COUNT(*) FROM (#{sql}) AS counted", **extra).first || 0
      end

      def rows(sql, **extra)
        return [] if season.nil?

        query = FirstDiscovery.sanitize_sql_array([ sql, { **binds, **extra } ])
        FirstDiscovery.connection.select_all(query, "Game::GrandInventory").cast_values
      end
  end
end
