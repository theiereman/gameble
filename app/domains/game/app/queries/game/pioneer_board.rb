module Game
  module PioneerBoard
    PAGE_SIZE = 50
    TOP = 3
    PERIODS = %i[week season total].freeze

    Row = Data.define(:rank, :player, :count)
    Place = Data.define(:rank, :count, :page)
    Board = Data.define(:period, :rows, :place)
    Standing = Data.define(:ranked, :to_podium)
    PERIOD_OF_SCOPE = { all: :total, current: :season, week: :week }.freeze

    def self.period_for(scope) = PERIOD_OF_SCOPE.fetch(scope)

    def self.ranked(period, now: Time.current, named: nil)
      counts = of_period(period, now)
        .where(player_id: Accounts::PlayerDirectory.call.in_good_standing.select(:id))
        .group(:player_id)
        .select(:player_id, Arel.sql("COUNT(*) AS discoveries"),
          Arel.sql("RANK() OVER (ORDER BY COUNT(*) DESC) AS pioneer_rank"),
          Arel.sql("ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC, MAX(game_first_discoveries.discovered_at), " \
            "game_first_discoveries.player_id) AS pioneer_position"))
      standings = FirstDiscovery.from(counts, :game_first_discoveries).order(:pioneer_position)
      named.blank? ? standings : standings.where(player_id: Accounts::PlayerDirectory.named(named).select(:id))
    end

    def self.rows(standings)
      players = Accounts::PlayerDirectory.call.where(id: standings.map(&:player_id)).index_by(&:id)
      standings.map { Row.new(rank: it.pioneer_rank, player: players.fetch(it.player_id), count: it.discoveries) }
    end

    def self.place(viewer, period, now: Time.current)
      standing = viewer && ranked(period, now:).find_by(player_id: viewer.id)
      return unless standing

      Place.new(rank: standing.pioneer_rank, count: standing.discoveries, page: ((standing.pioneer_position - 1) / PAGE_SIZE) + 1)
    end

    def self.standing(place, period, now: Time.current)
      standings = ranked(period, now:)
      podium = standings.offset(TOP - 1).pick(Arel.sql("discoveries")) if place.rank > TOP
      Standing.new(ranked: standings.count, to_podium: podium && (podium - place.count))
    end

    def self.board(period, viewer:, now: Time.current)
      Board.new(period:, rows: rows(ranked(period, now:).limit(TOP).to_a), place: place(viewer, period, now:))
    end

    def self.of_period(period, now)
      monday = now.utc.beginning_of_week(:monday)
      case period
      when :week then FirstDiscovery.where(discovered_at: monday..)
      when :last_week then FirstDiscovery.where(discovered_at: (monday - 1.week)...monday)
      when :season then credited(:current)
      when :total then credited(:all)
      else raise ArgumentError, "unknown period #{period.inspect}"
      end
    end

    def self.credited(scope)
      season = Catalog::PublishedSeason.call
      return FirstDiscovery.none unless season

      FirstDiscovery.from(FirstDiscovery.sanitize_sql_array([ "(#{GrandInventory.discoveries_sql}) AS game_first_discoveries",
        { season_id: season.id, all_seasons: scope == :all } ]))
    end

    private_class_method :of_period, :credited
  end
end
