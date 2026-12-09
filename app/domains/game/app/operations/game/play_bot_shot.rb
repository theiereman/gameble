module Game
  class PlayBotShot < ApplicationOperation
    include DuelShooting

    def call(token:, move_number:)
      duel = step practice_duel(token)
      choice = step planned_choice(duel, move_number)

      transaction do
        duel, seats = lock_duel(duel)
        step shooting_duel(duel, seats, move_number)
        state = duel.engine_state
        step(state.shooter == BOT_ROLE ? Success() : Failure(:not_your_move))
        play(duel, seats, drawn_shot(state, BOT_ROLE, choice.card, choice.target))
      end
    end

    private

    # Planned before the lock: the planner is slow and must not hold the duel and trade locks.
    def planned_choice(duel, move_number)
      return Failure(:not_your_move) unless duel.move_number == move_number && duel.engine_state.shooter == BOT_ROLE

      seat = duel.seats.find { |s| s.role.to_sym == BOT_ROLE }
      Success(DuelPlanner.new(DuelView.for(duel, seat)).choice)
    end

    def practice_duel(token)
      duel = Duel.practice.find_by(token:)
      return Failure(:duel_not_found) unless duel&.shooting?

      duel.current_rules? ? Success(duel) : Failure(:superseded)
    end
  end
end
