module Game
  module DuelSteps
    private

    def seated_duel(player, token)
      duel = Duel.joins(:seats).find_by(token:, game_duel_seats: { player_id: player.id }) if token.is_a?(String)
      duel ? Success(duel) : Failure(:duel_not_found)
    end

    def lock_duel(duel)
      TradeLocks.players(*DuelSeat.where(duel_id: duel.id).where.not(player_id: nil).pluck(:player_id))
      Trade.lock.find(duel.trade_id) if duel.trade_id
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

    def end_challenge(state, event, player, duel, seats, open: DuelClock::CHALLENGE_STATES)
      return Failure(:not_your_move) unless open.include?(duel.state)

      free_seum(duel, seats)
      ReleaseStakes.new.call(player:, duel:).bind do
        duel.update!(state:, ended_at: Time.current, move_number: next_move(duel), started_at: nil, first_caller: nil)
        close_seats(event, player, duel, seats)
      end
    end

    def free_seum(duel, seats)
      DuelSeum.where(held_by_id: duel.id).order(:id).lock.each { it.update!(held_by_id: nil) }
      seats.each_value { it.update!(seum_ready: false) if it.seum_ready }
    end

    def close_seats(event, player, duel, seats)
      leave(seats)
      published = duel_published(event, player, duel, seats)
      release_deleted(seats)
      published
    end

    def lapse(player, duel, seats) = end_challenge("lapsed", DuelChallengeLapsed, player, duel, seats, open: DuelClock::LAPSABLE)

    def due(state, duel, seats, move_number)
      current = Array(state).include?(duel.state) && duel.move_number == move_number && DuelClock.new(duel, seats.values).due?(Time.current)
      current ? Success() : Failure(:not_due)
    end

    def duel_published(event, player, duel, seats)
      data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent].player_id }
      data[:trade_id] = duel.trade_id if duel.trade_id
      DuelNotice.follow(duel, seats)
      publish(event.new(data:), stream_name: stream_name(player.id))
    end
  end
end
