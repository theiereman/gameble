module Game
  class ChallengeFriend < Operation
    include DuelChallenging

    def call(player:, friend_token:, days: nil, deck_token: nil)
      player = step require_player(player)
      step turn_days(days)
      friend = step known(Accounts::PlayerByToken.call(friend_token))

      transaction do
        TradeLocks.players(player.id, friend.id)
        step eligible_opponent(player, friend)
        war = Squads::WarBetween.for(player, friend)
        step war_challenge_free(player, friend, war)
        step free(player, friend, days)
        deck = step FrozenDeck.for(player, deck_token:)
        duel = open_challenge(player, friend, deck, days, squad_war_id: war&.id)
        step duel_published(DuelChallengeSent, player, duel, duel.seats.index_by { it.role.to_sym })
        enqueue_deadline(duel)
        duel
      end
    end

    private

    def known(friend) = friend ? Success(friend) : Failure(:not_a_friend)

    def turn_days(days) = days.nil? || DuelClock::DEFERRED_TURN_DAYS.cover?(days) ? Success() : Failure(:invalid_days)

    def war_challenge_free(player, friend, war)
      return Success() unless war

      pending = Duel.where(squad_war_id: war.id, state: "challenged")
      mine = DuelSeat.where(duel_id: pending.select(:id), role: "challenger", player_id: player.id).select(:duel_id)
      DuelSeat.where(duel_id: mine, role: "opponent", player_id: friend.id).exists? ? Failure(:war_challenge_pending) : Success()
    end

    def free(player, friend, days)
      return Success() if days

      return Failure(:already_in_duel) if live_seat?(player)
      return Failure(:friend_busy) if live_seat?(friend)

      ReachableFriends.call(player).include?(friend) ? Success() : Failure(:friend_unreachable)
    end

    def live_seat?(player) = DuelSeat.exists?(player_id: player.id, mode: "live", status: %w[seated invited])

    def open_challenge(player, friend, deck, days, link = {})
      mode = days ? "deferred" : "live"
      duel = Duel.create!(state: "challenged", rules_version: DuelRules.current, mode:, turn_days: days, challenger_cards: snapshot(deck),
        move_deadline_at: Time.current + (days ? DuelClock::DEFERRED_START : DuelClock::ACCEPT), **link)
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, recipe: deck.recipe, status: "seated", mode:)
      DuelSeat.create!(duel:, role: "opponent", player_id: friend.id, status: "invited", mode:)
      duel.reload
    end
  end
end
