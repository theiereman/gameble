module Game
  # The duel a trade is or was played in, seen from one of its two players.
  module TradeDuels
    SHOWN_STATES = %w[challenged active finished].freeze

    Duelled = Data.define(:token, :move_number, :state, :by_you, :deck_token, :lanes, :days_per_move, :turn, :your_turn, :deadline, :your_tally,
      :their_tally, :shots, :outcome) do
      def proposed? = state == "challenged"
      def active? = state == "active"
      def finished? = state == "finished"
      def unplayed? = state == "lapsed"
      def over? = finished? || unplayed?
      def draw? = outcome == :draw
      def lanes? = lanes
    end

    def self.for(player, trades)
      ids = trades.map(&:id)
      return {} if ids.empty?

      duels = shown(ids).includes(:seats, :placements).order(:id).to_a.index_by(&:trade_id)
      shots = DuelShot.where(duel_id: duels.values.map(&:id)).group(:duel_id).count
      duels.transform_values { |duel| seen(duel, duel.seat_of(player), shots.fetch(duel.id, 0)) }.compact
    end

    def self.shown(trade_ids)
      lapsed_after_start = Duel.where(state: "lapsed").where.not(started_at: nil)
      Duel.where(state: SHOWN_STATES).or(lapsed_after_start).where(trade_id: trade_ids)
    end
    private_class_method :shown

    def self.seen(duel, seat, shots)
      return unless seat

      role = seat.role
      other = DuelRules.other(role).to_s
      tally = duel.lanes? ? "score" : "life"
      Duelled.new(token: duel.token, move_number: duel.move_number, state: duel.state, by_you: role == "challenger", deck_token: seat.deck_token,
        lanes: duel.lanes?, days_per_move: duel.days_per_move, turn: duel.awaited_turn, your_turn: your_turn?(duel, role), deadline: duel.move_deadline_at,
        your_tally: duel[:"#{role}_#{tally}"], their_tally: duel[:"#{other}_#{tally}"], shots:, outcome: outcome(duel, role))
    end
    private_class_method :seen

    def self.your_turn?(duel, role)
      return duel.shooter == role unless duel.lanes?

      duel.state == "active" && !duel.placed?(role)
    end
    private_class_method :your_turn?

    def self.outcome(duel, role)
      return unless duel.state == "finished"

      { "draw" => :draw, role => :won }.fetch(duel.result, :lost)
    end
    private_class_method :outcome
  end
end
