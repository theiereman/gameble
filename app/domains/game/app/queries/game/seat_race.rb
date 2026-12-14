module Game
  module SeatRace
    Standing = Data.define(:player_id, :figure, :last_counted_at)

    SQL = <<~SQL.squish.freeze
      WITH counted (service, player_id, amount, counted_at) AS (%<counted>s)
      SELECT counted.service, counted.player_id, SUM(counted.amount)::bigint AS figure, MAX(counted.counted_at) AS last_counted_at
        FROM counted
        JOIN game_service_grades ON game_service_grades.player_id = counted.player_id
         AND game_service_grades.service = counted.service AND game_service_grades.grade >= :grade
       WHERE counted.counted_at >= COALESCE(:from, '-infinity'::timestamp) AND counted.counted_at < :to
         AND counted.player_id IN (%<active_members>s)
       GROUP BY counted.service, counted.player_id
      HAVING SUM(counted.amount) >= 1
       ORDER BY counted.service, figure DESC, last_counted_at, counted.player_id
    SQL

    def self.call(from:, to:, service: nil, grade: Services::SEATED_GRADE)
      services = service ? [ service ] : Services::KEYS
      sql = format(DailyBonusClaim.sanitize_sql_array([ SQL, { grade:, from:, to: } ]),
        counted: ServiceFigures.counted(services), active_members: DailyBonusClaim.of_active_members(to).select(:player_id).to_sql)
      standings = DailyBonusClaim.connection.select_all(sql, "Game::SeatRace").cast_values
        .group_by(&:first).transform_values { |rows| rows.map { |_, player_id, figure, at| Standing.new(player_id:, figure:, last_counted_at: at) } }
      services.to_h { [ it, standings.fetch(it, []) ] }
    end
  end
end
