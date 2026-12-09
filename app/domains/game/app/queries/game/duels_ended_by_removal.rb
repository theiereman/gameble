module Game
  # The duels a player's removal (a ban, a deletion or a switch to private) ended since a given instant,
  # read from the rows the removal left: the state, the ending and the seats the duel closed.
  module DuelsEndedByRemoval
    KINDS = { "finished" => :finished, "lapsed" => :lapsed, "cancelled" => :cancelled }.freeze

    Ending = Data.define(:kind, :duel_id, :challenger_id, :opponent_id, :trade_id, :winner_id) do
      def finished? = kind == :finished

      def data
        base = { duel_id:, challenger_id:, opponent_id: }
        trade_id ? base.merge(trade_id:) : base
      end
    end

    def self.call(player_id:, since:, released: false)
      seats = released ? DuelSeat.where(player_id: nil, status: "left") : DuelSeat.where(player_id:)
      duels = Duel.where(state: KINDS.keys, ended_at: since.floor(6)..).where(id: seats.select(:duel_id))
      duels = duels.where.not(state: "finished").or(duels.where(ending: "removed"))
      removed_id = player_id if released
      DuelsById.call(duels.select(:id)).map { ending_of(it, removed_id) }
    end

    def self.ending_of(duel, removed_id)
      seats = duel.seats.index_by(&:role)
      challenger_id, opponent_id = seats.values_at("challenger", "opponent").map { seat_player(it, duel, removed_id) }
      winner_id = { "challenger" => challenger_id, "opponent" => opponent_id }[duel.result]
      Ending.new(kind: KINDS.fetch(duel.state), duel_id: duel.id, challenger_id:, opponent_id:, trade_id: duel.trade_id, winner_id:)
    end

    # A deleted player's seat no longer names them; the bot's seat of a practice duel never does.
    def self.seat_player(seat, duel, removed_id)
      seat.player_id || (removed_id unless duel.practice? && seat.role == "opponent")
    end

    private_class_method :ending_of, :seat_player
  end
end
