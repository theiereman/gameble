module Game
  module DuelBalance
    Figures = Data.define(:finished, :shots, :ko, :own_riposte_ko, :first_shooter_wins, :draws, :passed_turns, :absence_losses, :staked,
      :long_shots, :long_shots_landed)
    Pairs = Data.define(:pairs, :capsules, :most_capsules)
    Report = Data.define(:rules_version, :live, :practice, :pairs)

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

    NONE = Figures.new(**Figures.members.index_with { 0 })

    def self.versions
      finished = Duel.where(state: "finished", rules_version: DuelRules.shooting::VERSION..).distinct.pluck(:rules_version)
      (finished | [ DuelRules.shooting::VERSION ]).sort.reverse
    end

    def self.call(rules_version)
      rows = select_all(FIGURES_SQL, rules_version).to_h { [ it.delete("practice"), Figures.new(**it.symbolize_keys) ] }
      pairs = Pairs.new(**select_all(PAIRS_SQL, rules_version).first.symbolize_keys)
      Report.new(rules_version:, live: rows.fetch(false, NONE), practice: rows.fetch(true, NONE), pairs:)
    end

    def self.select_all(sql, rules_version)
      Duel.connection.select_all(Duel.sanitize_sql_array([ sql, { rules_version: } ]), "Game::DuelBalance").to_a
    end
    private_class_method :select_all
  end
end
