module Game
  class PlaceBotCards < ApplicationOperation
    include DuelPlacing

    def call(token:, turn:)
      duel = step practice_duel(token)
      cards = step planned_cards(duel, turn)

      transaction do
        duel, seats = lock_duel(duel)
        placed = placement_of(duel, turn, DuelShooting::BOT_ROLE)
        next placed if placed.any?

        step awaiting(duel, turn)
        step placeable(duel, DuelShooting::BOT_ROLE, cards)
        step place_turn(duel, seats, turn, DuelShooting::BOT_ROLE, cards)
        placement_of(duel, turn, DuelShooting::BOT_ROLE)
      end
    end

    private

    def practice_duel(token)
      duel = DuelByToken.call(token)
      duel&.practice? && duel.lanes? ? Success(duel) : Failure(:duel_not_found)
    end

    # Planned before the lock: the planner is slow and must not hold the duel's locks.
    def planned_cards(duel, turn)
      return Success([]) if duel.placed?(DuelShooting::BOT_ROLE, turn)

      step awaiting(duel, turn)
      seat = duel.seats.find { it.role == DuelShooting::BOT_ROLE.to_s }
      Success(LanesPlanner.for(DuelView.for(duel, seat)).placements.map(&:to_h))
    end
  end
end
