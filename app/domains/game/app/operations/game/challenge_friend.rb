module Game
  class ChallengeFriend < Operation
    include DuelChallenging

    def call(player:, friend_token:, days: nil, deck_token: nil)
      player = step require_player(player)
      step shot_days(days)
      friend = step befriended(player, Accounts::PlayerByToken.call(friend_token))

      transaction do
        TradeLocks.players(player.id, friend.id)
        step free(player, friend, days)
        deck = step FrozenDeck.for(player, deck_token:)
        duel = open_challenge(player, friend, deck, days)
        step duel_published(DuelChallengeSent, player, duel, duel.seats.index_by { it.role.to_sym })
        enqueue_deadline(duel)
        duel
      end
    end

    private

    def befriended(player, friend)
      FriendshipBetween.call(player, friend) && Visibility.open_to_friends?(friend) ? Success(friend) : Failure(:not_a_friend)
    end

    def shot_days(days) = days.nil? || DuelClock::DEFERRED_SHOT_DAYS.cover?(days) ? Success() : Failure(:invalid_days)

    def free(player, friend, days)
      return Success() if days

      return Failure(:already_in_duel) if live_seat?(player)
      return Failure(:friend_busy) if live_seat?(friend)

      ReachableFriends.call(player).include?(friend) ? Success() : Failure(:friend_unreachable)
    end

    def live_seat?(player) = DuelSeat.exists?(player_id: player.id, mode: "live", status: %w[seated invited])

    def open_challenge(player, friend, deck, days, link = {})
      mode = days ? "deferred" : "live"
      duel = Duel.create!(state: "challenged", rules_version: DuelRules.current, mode:, days_column => days, challenger_cards: snapshot(deck),
        move_deadline_at: Time.current + (days ? DuelClock::DEFERRED_START : DuelClock::ACCEPT), **link)
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, recipe: deck.recipe, status: "seated", mode:)
      DuelSeat.create!(duel:, role: "opponent", player_id: friend.id, status: "invited", mode:)
      duel.reload
    end
  end
end
