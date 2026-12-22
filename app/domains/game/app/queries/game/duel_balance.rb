module Game
  module DuelBalance
    Figures = Data.define(:finished, :shots, :ko, :own_riposte_ko, :first_shooter_wins, :draws, :passed_turns, :absence_losses, :staked,
      :long_shots, :long_shots_landed)
    LanesFigures = Data.define(:finished, :draws, :on_points, :points_scored, :points_gap, :seat_turns, :empty_turns, :absence_losses,
      :staked, :challenger_wins)
    Pairs = Data.define(:pairs, :capsules, :most_capsules)
    Report = Data.define(:rules_version, :kind, :live, :practice, :pairs, :regulars) do
      def figures_kind = DuelRules::TURN_KINDS.include?(kind) ? :lanes : kind
    end

    REGULAR_DUELS = 5

    CHANCE_UNDER_30 = "roll IS NOT NULL AND attack * 100 < 30 * (attack + defence)".freeze

    FIGURES_SQL = <<~SQL.squish.freeze
      SELECT (duel.mode = 'practice') AS practice, COUNT(*) AS finished,
             COALESCE(SUM(shot.total), 0)::bigint AS shots,
             COUNT(*) FILTER (WHERE duel.ending = 'ko') AS ko,
             COUNT(*) FILTER (WHERE duel.ending = 'own_riposte_ko') AS own_riposte_ko,
             COUNT(*) FILTER (WHERE duel.result = duel.first_caller) AS first_shooter_wins,
             COUNT(*) FILTER (WHERE duel.result = 'draw') AS draws,
             COALESCE(SUM(shot.passes), 0)::bigint AS passed_turns,
             COUNT(*) FILTER (WHERE duel.ending = 'absence') AS absence_losses,
             COUNT(*) FILTER (WHERE EXISTS (SELECT 1 FROM game_duel_stakes AS stake WHERE stake.duel_id = duel.id)) AS staked,
             COALESCE(SUM(shot.long_total), 0)::bigint AS long_shots,
             COALESCE(SUM(shot.long_landed), 0)::bigint AS long_shots_landed
        FROM game_duels AS duel
        LEFT JOIN LATERAL (
          SELECT COUNT(*) AS total, COUNT(*) FILTER (WHERE passed) AS passes,
                 COUNT(*) FILTER (WHERE #{CHANCE_UNDER_30}) AS long_total,
                 COUNT(*) FILTER (WHERE #{CHANCE_UNDER_30} AND hit) AS long_landed
            FROM game_duel_shots WHERE duel_id = duel.id
        ) AS shot ON TRUE
       WHERE duel.state = 'finished' AND duel.rules_version = :rules_version
       GROUP BY 1
    SQL

    LANES_FIGURES_SQL = <<~SQL.squish.freeze
      SELECT (duel.mode = 'practice') AS practice, COUNT(*) AS finished,
             COUNT(*) FILTER (WHERE duel.result = 'draw') AS draws,
             COUNT(*) FILTER (WHERE duel.ending = 'points') AS on_points,
             COALESCE(SUM(duel.challenger_score + duel.opponent_score) FILTER (WHERE duel.ending = 'points'), 0)::bigint AS points_scored,
             COALESCE(SUM(ABS(duel.challenger_score - duel.opponent_score)) FILTER (WHERE duel.ending = 'points'), 0)::bigint AS points_gap,
             COALESCE(SUM(2 * duel.revealed_turns), 0)::bigint AS seat_turns,
             COALESCE(SUM(2 * duel.revealed_turns - placed.seat_turns), 0)::bigint AS empty_turns,
             COUNT(*) FILTER (WHERE duel.ending = 'absence') AS absence_losses,
             COUNT(*) FILTER (WHERE EXISTS (SELECT 1 FROM game_duel_stakes AS stake WHERE stake.duel_id = duel.id)) AS staked,
             COUNT(*) FILTER (WHERE duel.result = 'challenger') AS challenger_wins
        FROM game_duels AS duel
        LEFT JOIN LATERAL (
          SELECT COUNT(DISTINCT (turn, role)) AS seat_turns
            FROM game_duel_placements WHERE duel_id = duel.id AND turn <= duel.revealed_turns
        ) AS placed ON TRUE
       WHERE duel.state = 'finished' AND NOT duel.guided AND duel.rules_version = :rules_version
       GROUP BY 1
    SQL

    REGULARS_SQL = <<~SQL.squish.freeze
      SELECT COUNT(*)
        FROM (
          SELECT seat.player_id
            FROM game_duels AS duel
            JOIN game_duel_seats AS seat ON seat.duel_id = duel.id
           WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND duel.rules_version = :rules_version
             AND seat.player_id IS NOT NULL
           GROUP BY seat.player_id
          HAVING COUNT(*) >= #{REGULAR_DUELS}
        ) AS regulars
    SQL

    PAIRS_SQL = <<~SQL.squish.freeze
      SELECT COUNT(*) AS pairs, COALESCE(SUM(capsules), 0)::bigint AS capsules, COALESCE(MAX(capsules), 0) AS most_capsules
        FROM (
          SELECT COUNT(*) FILTER (WHERE duel.capsule = 'granted') AS capsules
            FROM game_duels AS duel
            JOIN game_duel_seats AS challenger ON challenger.duel_id = duel.id AND challenger.role = 'challenger'
            JOIN game_duel_seats AS opponent ON opponent.duel_id = duel.id AND opponent.role = 'opponent'
           WHERE duel.state = 'finished' AND duel.mode <> 'practice' AND duel.rules_version = :rules_version
             AND challenger.player_id IS NOT NULL AND opponent.player_id IS NOT NULL
           GROUP BY LEAST(challenger.player_id, opponent.player_id), GREATEST(challenger.player_id, opponent.player_id)
        ) AS pairs
    SQL

    SHOOTING = [ FIGURES_SQL, Figures ].freeze
    LANES = [ LANES_FIGURES_SQL, LanesFigures ].freeze

    def self.versions
      finished = Duel.where(state: "finished", rules_version: DuelRules.shooting::VERSION..).distinct.pluck(:rules_version)
      (finished | [ DuelRules.shooting::VERSION, DuelRules.current ]).sort.reverse
    end

    def self.call(rules_version)
      kind = DuelRules.for(rules_version)::KIND
      live, practice = figures(rules_version, *(DuelRules::TURN_KINDS.include?(kind) ? LANES : SHOOTING))
      pairs = Pairs.new(**select_all(PAIRS_SQL, rules_version).first.symbolize_keys)
      regulars = select_all(REGULARS_SQL, rules_version).first.fetch("count") if DuelRules::TURN_KINDS.include?(kind)
      Report.new(rules_version:, kind:, live:, practice:, pairs:, regulars:)
    end

    def self.figures(rules_version, sql, shape)
      rows = select_all(sql, rules_version).to_h { [ it.delete("practice"), shape.new(**it.symbolize_keys) ] }
      none = shape.new(**shape.members.index_with { 0 })
      [ rows.fetch(false, none), rows.fetch(true, none) ]
    end

    def self.select_all(sql, rules_version)
      Duel.connection.select_all(Duel.sanitize_sql_array([ sql, { rules_version: } ]), "Game::DuelBalance").to_a
    end
    private_class_method :figures, :select_all
  end
end
