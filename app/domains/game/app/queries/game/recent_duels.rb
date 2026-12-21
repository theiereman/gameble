module Game
  module RecentDuels
    LIMIT = 10

    Result = Data.define(:token, :outcome, :opponent_id, :ending, :score, :opponent_score)

    def self.call(player, war: nil, limit: LIMIT)
      return [] if player.nil?

      counted = Duel.where(state: "finished", rules_version: [ DuelRules::VERSION, DuelRules.shooting::VERSION, DuelRules.of_kind(:lanes)::VERSION ]).where.not(mode: "practice")
      counted = counted.where(squad_war_id: war.id).where.not(ending: "removed") if war
      seats = DuelSeat.where(player_id: player.id).joins(:duel).merge(counted)
        .preload(duel: :seats).order("game_duels.ended_at DESC, game_duels.id DESC").limit(limit)
      seats.map { result_of(it) }
    end

    def self.result_of(seat)
      duel = seat.duel
      other = duel.seats.find { it.role != seat.role }
      Result.new(token: duel.token, outcome: outcome_of(duel.result, seat.role), opponent_id: other.player_id,
        ending: (duel.ending.to_sym if duel.lanes?), score: duel[:"#{seat.role}_score"], opponent_score: duel[:"#{other.role}_score"])
    end

    def self.outcome_of(result, role)
      return :draw if result == "draw"

      result == role ? :win : :loss
    end

    private_class_method :result_of, :outcome_of
  end
end
