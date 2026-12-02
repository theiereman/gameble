module Game
  class ChallengeFriend < Operation
    include DuelChallenging

    def call(player:, friend_token:)
      player = step require_player(player)
      friend = step befriended(player, Accounts::PlayerByToken.call(friend_token))

      transaction do
        TradeLocks.players(player.id, friend.id)
        step free(player, friend)
        deck = step FrozenDeck.for(player)
        duel = open_challenge(player, friend, deck)
        step duel_published(DuelChallengeSent, player, duel, duel.seats.index_by { it.role.to_sym })
        lapse_enqueued(duel)
        duel
      end
    end

    private

    def befriended(player, friend)
      FriendshipBetween.call(player, friend) && Visibility.open_to_friends?(friend) ? Success(friend) : Failure(:not_a_friend)
    end

    def free(player, friend)
      return Failure(:already_in_duel) if live_seat?(player)
      return Failure(:friend_busy) if live_seat?(friend)

      ReachableFriends.call(player).include?(friend) ? Success() : Failure(:friend_unreachable)
    end

    def live_seat?(player) = DuelSeat.exists?(player_id: player.id, mode: "live", status: %w[seated invited])

    def open_challenge(player, friend, deck)
      duel = Duel.create!(state: "challenged", rules_version: engine::VERSION, mode: "live", challenger_cards: snapshot(deck),
        move_deadline_at: Time.current + DuelClock::ACCEPT)
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, status: "seated", mode: "live")
      DuelSeat.create!(duel:, role: "opponent", player_id: friend.id, status: "invited", mode: "live")
      duel.reload
    end
  end
end
