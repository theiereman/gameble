module Game
  class LaunchDuel < Operation
    include DuelChallenging

    def call(player:, token:, move_number:, first: engine::ROLES[SecureRandom.random_number(engine::ROLES.size)])
      player = step require_player(player)
      duel = step seated_duel(player, token)
      step refused(player, duel, move_number) unless still_allowed?(player, duel)

      transaction do
        duel, seats = lock_duel(duel)
        step launchable(duel, seats, player, move_number)
        start(duel, seats, first)
        Trade.find(duel.trade_id).update!(status: "duelled", closed_at: Time.current) if duel.trade_id
        step duel_published(DuelChallengeAccepted, player, duel, seats)
        duel
      end
    end

    private

    def launchable(duel, seats, player, move_number)
      return Failure(:challenge_over) unless duel.state == "accepted" && !DuelClock.new(duel, seats.values).due?(Time.current)

      seats[:challenger].player_id == player.id && duel.move_number == move_number ? Success() : Failure(:not_your_move)
    end

    def still_allowed?(player, duel)
      return true unless duel.seat_of(player)&.role == "challenger"

      friend = Accounts::PlayerById.call(duel.seats.find { it.role == "opponent" }.player_id)
      friend && FriendshipBetween.call(player, friend) && Visibility.open_to_friends?(friend) && !Market::TiedAccounts.call(player).include?(friend.id)
    end

    def refused(player, duel, move_number)
      WithdrawChallenge.new.call(player:, token: duel.token, move_number:)
      Failure(:stake_unavailable)
    end
  end
end
