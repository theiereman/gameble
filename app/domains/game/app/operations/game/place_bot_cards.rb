module Game
  class PlaceBotCards < ApplicationOperation
    include DuelPlacing

    def call(token:, turn:)
      duel = step practice_duel(token)
      cards = step planned_cards(duel, turn)

      transaction do
        duel, seats = lock_duel(duel)
        placed = placement_of(duel, turn, DuelClock::BOT_ROLE)
        next placed if placed.any?

        step awaiting(duel, turn)
        step placeable(duel, DuelClock::BOT_ROLE, cards)
        step place_turn(duel, seats, turn, DuelClock::BOT_ROLE, cards)
        placement_of(duel, turn, DuelClock::BOT_ROLE)
      end
    end

    private

    def practice_duel(token)
      duel = DuelByToken.call(token)
      duel&.practice? && duel.turns? ? Success(duel) : Failure(:duel_not_found)
    end

    # Planned before the lock: the planner is slow and must not hold the duel's locks.
    def planned_cards(duel, turn)
      return Success([]) if duel.placed?(DuelClock::BOT_ROLE, turn)

      step awaiting(duel, turn)
      return Success(arena_placements(duel).map(&:to_h)) if duel.arena?

      seat = duel.seats.find { it.role == DuelClock::BOT_ROLE.to_s }
      Success(LanesPlanner.for(LanesDuelView.for(duel, seat)).placements.map(&:to_h))
    end

    def arena_placements(duel)
      board = duel.revealed_board
      scripted = GuidedDuel.bot_placements(board) if duel.guided?
      scripted || ArenaPlanner.new(board:, role: DuelClock::BOT_ROLE).placements
    end
  end
end
