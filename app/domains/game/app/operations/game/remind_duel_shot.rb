module Game
  class RemindDuelShot < ApplicationOperation
    include DuelShooting

    def call(token:, move_number:)
      duel = step open_duel(token)

      transaction do
        duel, seats = lock_duel(duel)
        step shooting_duel(duel, seats, move_number)
        step(duel.deferred? ? Success() : Failure(:not_deferred))
        DuelNotice.remind(duel, seats)
        data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent].player_id }
        publish(DuelShotReminded.new(data:), stream_name: Operation.stream_name(seats[duel.shooter.to_sym].player_id))
        duel
      end
    end
  end
end
