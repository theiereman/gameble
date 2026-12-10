module Game
  # The duel a trade is or was played in, seen from one of its two players.
  module TradeDuels
    SHOWN_STATES = %w[challenged active finished].freeze

    Duelled = Data.define(:token, :move_number, :state, :by_you, :deck_token, :lanes, :days_per_move, :your_turn, :deadline, :your_life, :their_life, :shots, :outcome) do
      def proposed? = state == "challenged"
      def active? = state == "active"
      def finished? = state == "finished"
      def draw? = outcome == :draw
      def lanes? = lanes
    end

    def self.for(player, trades)
      ids = trades.map(&:id)
      return {} if ids.empty?

      duels = Duel.includes(:seats).where(trade_id: ids, state: SHOWN_STATES).order(:id).to_a.index_by(&:trade_id)
      shots = DuelShot.where(duel_id: duels.values.map(&:id)).group(:duel_id).count
      duels.transform_values { |duel| seen(duel, duel.seat_of(player), shots.fetch(duel.id, 0)) }.compact
    end

    def self.seen(duel, seat, shots)
      return unless seat

      role = seat.role
      other = DuelRules.other(role).to_s
      Duelled.new(token: duel.token, move_number: duel.move_number, state: duel.state, by_you: role == "challenger", deck_token: seat.deck_token, lanes: duel.lanes?, days_per_move: duel.days_per_move,
        your_turn: duel.shooter == role, deadline: duel.move_deadline_at, your_life: duel[:"#{role}_life"], their_life: duel[:"#{other}_life"],
        shots:, outcome: outcome(duel, role))
    end
    private_class_method :seen

    def self.outcome(duel, role)
      return unless duel.state == "finished"

      { "draw" => :draw, role => :won }.fetch(duel.result, :lost)
    end
    private_class_method :outcome
  end
end
