module Game
  class PlaceCards < Operation
    include DuelPlacing

    def call(player:, token:, turn:, cards:)
      player = step require_player(player)
      duel = step seated_duel(player, token)

      transaction do
        duel, seats = lock_duel(duel)
        role = step seated_role(seats, player)
        stored = placement_of(duel, turn, role)
        next stored if stored.any?

        step awaiting(duel, turn)
        step placeable(duel, role, cards)
        step place_turn(duel, seats, turn, role, cards)
        placement_of(duel, turn, role)
      end
    end

    private

    def seated_role(seats, player)
      role = seats.find { |_role, seat| seat.player_id == player.id }&.first
      role ? Success(role) : Failure(:duel_not_found)
    end
  end
end
