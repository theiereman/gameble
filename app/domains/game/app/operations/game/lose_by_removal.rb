module Game
  class LoseByRemoval < Operation
    include DuelShooting

    def call(player:)
      player = step require_account(player)

      transaction do
        open_duels(player).each { |duel| step end_duel(player, duel) }
        player
      end
    end

    private

    def open_duels(player)
      ids = DuelSeat.where(player_id: player.id, status: %w[invited seated]).select(:duel_id)
      Duel.where(id: ids, state: %w[challenged accepted active]).order(:id).to_a
    end

    def end_duel(player, duel)
      duel, seats = lock_duel(duel)
      return Success() unless %w[challenged accepted active].include?(duel.state)
      return lapse(player, duel, seats) unless duel.state == "active"
      return EndVersionOneDuel.new.call(token: duel.token) unless duel.shooting?

      conclude(duel, seats, engine.lose(duel.engine_state, seat_role(seats, player), :removed))
      Success()
    end
  end
end
