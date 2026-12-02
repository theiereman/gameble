module Game
  module DuelSteps
    private

    def seated_duel(player, token)
      duel = Duel.joins(:seats).find_by(token:, game_duel_seats: { player_id: player.id }) if token.is_a?(String)
      duel ? Success(duel) : Failure(:duel_not_found)
    end

    def lock_duel(duel)
      TradeLocks.players(*Accounts::Player.in_good_standing.where(id: DuelSeat.where(duel_id: duel.id).select(:player_id)).ids)
      locked = Duel.lock.find(duel.id)
      seats = DuelSeat.where(duel_id: duel.id).order(:id).lock.to_a
      [ locked, seats.index_by { it.role.to_sym } ]
    end

    def next_move(duel) = duel.move_number + 1

    def leave(seats)
      seats.each_value { it.update!(status: "left") }
    end

    def release_deleted(seats)
      deleted = Accounts::Player.where(id: seats.values.filter_map(&:player_id)).where.not(deleted_at: nil).ids
      seats.each_value { it.update!(player_id: nil) if deleted.include?(it.player_id) }
    end

    def end_challenge(state, event, player, duel, seats)
      return Failure(:not_your_move) unless duel.state == "challenged"

      duel.update!(state:, ended_at: Time.current, move_number: next_move(duel))
      close_seats(event, player, duel, seats)
    end

    def close_seats(event, player, duel, seats)
      leave(seats)
      published = duel_published(event, player, duel, seats)
      release_deleted(seats)
      published
    end

    def lapse(player, duel, seats) = end_challenge("lapsed", DuelChallengeLapsed, player, duel, seats)

    def due(state, duel, seats, move_number, rules = nil)
      current = duel.state == state && duel.move_number == move_number && DuelClock.new(duel, seats.values, rules).due?(Time.current)
      current ? Success() : Failure(:not_due)
    end

    def duel_published(event, player, duel, seats)
      data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent].player_id }
      publish(event.new(data:), stream_name: stream_name(player.id))
    end
  end
end
