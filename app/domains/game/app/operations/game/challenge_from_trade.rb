module Game
  # The receiver of a trade proposal offers to play it as a deferred duel, each side staking its own side of the trade.
  class ChallengeFromTrade < ChallengeFriend
    include TradeSteps

    def call(player:, trade_id:, days:, deck_token: nil)
      player = step require_player(player)
      step(DuelClock::DEFERRED_TURN_DAYS.cover?(days) ? Success() : Failure(:invalid_days))
      trade = step find_trade(player, trade_id)
      step turn(trade, player, :recipient_id)

      transaction do
        trade = lock_trade(trade)
        step proposal_open(trade, player)
        friend = Accounts::PlayerDirectory.call.find(trade.proposer_id)
        step eligible_opponent(player, friend)
        request = side_of(trade, "request")
        offer = side_of(trade, "offer")
        step(request.empty? || offer.empty? ? Failure(:open_request) : Success())
        deck = step FrozenDeck.for(player, deck_token:)
        holdings = step stakeable(player, friend, request)
        duel = open_challenge(player, friend, deck, days, trade_id: trade.id, trade_revision: trade.revision)
        stake_both_sides(duel, request, offer, holdings)
        step duel_published(DuelChallengeSent, player, duel, duel.seats.index_by { it.role.to_sym })
        enqueue_deadline(duel)
        duel
      end
    end

    private

    def proposal_open(trade, player)
      turn(trade, player, :recipient_id).bind { still_open(trade) }.bind { not_expired(trade, Time.current) }.bind { free_of_duel(trade) }
        .bind { never_duelled(trade) }
    end

    def never_duelled(trade) = Duel.where(trade_id: trade.id).where.not(started_at: nil).exists? ? Failure(:duel_played) : Success()

    def stakeable(player, friend, request)
      return Failure(:stake_unavailable) if MarketPort.tied_accounts(player).include?(friend.id)

      holdings = LockedHoldings.of(player.id, request.keys)
      enough_copies(request, holdings, :stake_unavailable).fmap { holdings }
    end

    def stake_both_sides(duel, request, offer, holdings)
      now = Time.current
      rows = { "challenger" => [ request, now ], "opponent" => [ offer, nil ] }.flat_map do |side, (lines, reserved_at)|
        lines.map { |card_season_id, quantity| { duel_id: duel.id, side:, card_season_id:, quantity:, reserved_at:, created_at: now, updated_at: now } }
      end
      DuelStake.insert_all!(rows)
      reserve(request, holdings, now)
    end
  end
end
