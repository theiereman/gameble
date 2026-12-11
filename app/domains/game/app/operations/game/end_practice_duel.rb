module Game
  class EndPracticeDuel < Operation
    include DuelTurnSteps

    def call(player:, token: nil)
      player = step require_player(player)
      duel = step open_practice(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        step(duel.state == "active" ? Success() : Failure(:duel_not_found))
        winner = DuelRules.for(duel.rules_version).lose(duel.revealed_board, [ :challenger ], :absence).result
        step finish(duel, seats, ending: :absence, winner:, attributes: { move_number: next_move(duel), move_deadline_at: nil })
        duel
      end
    end

    private

    def open_practice(player, token)
      seats = DuelSeat.where(player_id: player.id, mode: "practice", status: "seated")
      duel = Duel.practice.where(id: seats.select(:duel_id), **{ token: }.compact).first
      duel ? Success(duel) : Failure(:duel_not_found)
    end
  end
end
