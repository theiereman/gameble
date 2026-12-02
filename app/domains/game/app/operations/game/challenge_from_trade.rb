module Game
  class ChallengeFromTrade < ChallengeFriend
    def call(player:, trade_id:, days: nil)
      player = step require_player(player)
      step shot_days(days)
      trade = step find_trade(player, trade_id)
      step turn(trade, player, :recipient_id)

      transaction do
        trade = lock_trade(trade)
        step proposal_open(trade, player)
        friend = Accounts::Player.find(trade.proposer_id)
        step befriended(player, friend)
        request = side_of(trade, "request")
        offer = side_of(trade, "offer")
        step(request.empty? || offer.empty? ? Failure(:open_request) : Success())
        step free(player, friend, days)
        deck = step FrozenDeck.for(player)
        holdings = step stakeable(player, friend, request, offer)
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
    end
  end
end
