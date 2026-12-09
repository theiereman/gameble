module Game
  class LoseByRemoval < Operation
    include DuelShooting

    def self.counterpart_ids(player)
      duels = open_duels(player)
      opponents = DuelSeat.where(duel_id: duels.map(&:id)).where.not(player_id: nil).distinct.pluck(:player_id)
      partners = Trade.in_progress.where(proposer_id: player.id).pluck(:recipient_id) + Trade.in_progress.where(recipient_id: player.id).pluck(:proposer_id)
      opponents | partners | [ player.id ]
    end

    def self.open_duels(player)
      ids = DuelSeat.where(player_id: player.id, status: %w[invited seated]).select(:duel_id)
      Duel.where(id: ids, state: %w[challenged accepted active]).order(:id).to_a
    end

    def initialize(end_version_one_duel: EndVersionOneDuel.new, season_allocation: ReceiveSeasonAllocation.new)
      super()
      @end_version_one_duel = end_version_one_duel
      @season_allocation = season_allocation
    end

    def call(player:)
      player = step require_account(player)

      transaction do
        TradeLocks.players(*self.class.counterpart_ids(player))
        self.class.open_duels(player).each { |duel| step end_duel(player, duel) }
        player
      end
    end

    class Silent < LoseByRemoval
      include Game::Silent

      def initialize(end_version_one_duel: EndVersionOneDuel::Silent.new, season_allocation: ReceiveSeasonAllocation::Silent.new) = super
    end

    private

    attr_reader :season_allocation

    def end_duel(player, duel)
      duel, seats = lock_duel(duel)
      return Success() unless %w[challenged accepted active].include?(duel.state)
      return lapse(player, duel, seats) unless duel.state == "active"
      return @end_version_one_duel.call(token: duel.token) unless duel.shooting?

      conclude(duel, seats, engine.lose(duel.engine_state, seat_role(seats, player), :removed))
      Success()
    end
  end
end
