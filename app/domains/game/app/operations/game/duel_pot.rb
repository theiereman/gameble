module Game
  module DuelPot
    include TradeSteps
    include MoveHoldings
    include TierPublishing

    private

    def season_allocation = ReceiveSeasonAllocation.new

    def settle_stakes(duel, seats, winner)
      stakes = DuelStake.reserved.where(duel_id: duel.id).order(:card_season_id).lock.to_a
      return Success() if stakes.empty?

      sides = DuelStake::SIDES.to_h { |side| [ side, stakes.select { it.side == side }.to_h { [ it.card_season_id, it.quantity ] } ] }
      now = Time.current
      owners = seats.transform_values(&:player_id)
      reopened = settle_trade(duel, winner, now)
      if winner == :draw || owners[winner].nil? then (reopened ? %w[challenger] : sides.keys).each { release_side(owners, sides, it, now) }
      else step award_pot(owners, sides, winner.to_s, now)
      end
      DuelStake.where(id: stakes.map(&:id)).update_all(reserved_at: nil, updated_at: now)
      Success()
    end

    def settle_trade(duel, winner, now)
      trade = duel.trade_id && Trade.find_by(id: duel.trade_id, status: "duelled", closed_at: nil)
      return false unless trade

      if winner == :draw && Friendship.exists?(low_player_id: trade.low_player_id, high_player_id: trade.high_player_id)
        trade.update!(status: "open", expires_at: now + Trade::LIFETIME)
      else
        trade.update!(status: winner == :draw ? "cancelled" : "duelled", closed_at: now)
      end
      trade.open?
    end

    def award_pot(owners, sides, winner_side, now)
      loser_side = DuelStake::SIDES.find { it != winner_side }
      winner_id = owners.fetch(winner_side.to_sym)
      loser_id = owners.fetch(loser_side.to_sym)
      season = Catalog::PublishedSeason.call
      Accounts::Player.in_good_standing.where(id: [ winner_id, loser_id ].compact).order(:id).each do
        step season_allocation.call(player: it, season:)
      end
      won = sides.fetch(loser_side)
      loser_holdings = loser_id ? LockedHoldings.of(loser_id, won.keys) : {}
      taken = won.select { |card_season_id, quantity| loser_holdings[card_season_id]&.quantity.to_i >= quantity }
      move(loser_id, loser_holdings, given: taken, gained: {}, released: taken, now:)
      skipped = won.except(*taken.keys).filter_map { |id, quantity| [ id, [ quantity, loser_holdings[id].reserved ].min ] if loser_holdings[id] }.to_h
      release(skipped, loser_holdings, now)
      release_side({ winner_side.to_sym => winner_id }, sides, winner_side, now)
      pay_winner(winner_id, loser_id, taken, season, now)
      Success()
    end

    def pay_winner(winner_id, loser_id, taken, season, now)
      return if taken.empty?

      move(winner_id, LockedHoldings.of(winner_id, taken.keys), given: {}, gained: taken, released: {}, now:)
      ShowcaseEntry.remove_unheld(loser_id, taken.keys)
      reached = season ? SetTier.record(player_id: winner_id, card_season_ids: taken.keys, season_id: season.id, reached_by: "trade", pack_id: nil, now:) : []
      step publish_tiers(winner_id, reached)
    end

    def release_side(owners, sides, side, now)
      owner_id = owners.fetch(side.to_sym)
      return unless owner_id

      lines = sides.fetch(side)
      release(lines, LockedHoldings.of(owner_id, lines.keys), now)
    end
  end
end
