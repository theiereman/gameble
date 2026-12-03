module Game
  class ChallengeFriend < Operation
    include DuelChallenging
    include TradeSteps

    def call(player:, friend_token:, stake: nil, days: nil, deck_token: nil)
      player = step require_player(player)
      step shot_days(days)
      friend = step befriended(player, Accounts::PlayerByToken.call(friend_token))
      offer, request = step stake_lines(stake)

      transaction do
        TradeLocks.players(player.id, friend.id)
        step free(player, friend, days)
        deck = step FrozenDeck.for(player, deck_token:)
        holdings = step stakeable(player, friend, offer, request)
        duel = open_challenge(player, friend, deck, days)
        stake_both_sides(duel, offer, request, holdings)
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

    def stake_lines(stake)
      return Success([]) unless stake

      offer = normalise(stake[:offer], :invalid_offer, fewest: 1)
      request = normalise(stake[:request], :invalid_request, fewest: 1)
      offer.bind { |lines| request.bind { |other| known_cards(other).fmap { [ lines, other ] } } }
    end

    def stakeable(player, friend, offer, request)
      return Success(nil) unless offer
      return Failure(:stake_unavailable) if Market::TiedAccounts.call(player).include?(friend.id)

      holdings = TradeLocks.holdings(player.id, offer.keys)
      requestable(request, friend.id).bind { enough_copies(offer, holdings) }.fmap { holdings }
    end

    def stake_both_sides(duel, offer, request, holdings)
      return unless offer

      now = Time.current
      rows = { "challenger" => [ offer, now ], "opponent" => [ request, nil ] }.flat_map do |side, (lines, reserved_at)|
        lines.map { |card_season_id, quantity| { duel_id: duel.id, side:, card_season_id:, quantity:, reserved_at:, created_at: now, updated_at: now } }
      end
      DuelStake.insert_all!(rows)
      reserve(offer, holdings, now)
    end

    def live_seat?(player) = DuelSeat.exists?(player_id: player.id, mode: "live", status: %w[seated invited])

    def open_challenge(player, friend, deck, days, link = {})
      mode = days ? "deferred" : "live"
      duel = Duel.create!(state: "challenged", rules_version: engine::VERSION, mode:, shot_days: days, challenger_cards: snapshot(deck),
        move_deadline_at: Time.current + (days ? DuelClock::DEFERRED_START : DuelClock::ACCEPT), **link)
      DuelSeat.create!(duel:, role: "challenger", player_id: player.id, deck_token: deck.deck_token, status: "seated", mode:)
      DuelSeat.create!(duel:, role: "opponent", player_id: friend.id, status: "invited", mode:)
      duel.reload
    end
  end
end
