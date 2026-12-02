module Game
  class ReleaseStakes < Operation
    include TradeSteps

    def call(player:, duel:)
      transaction do
        seats = DuelSeat.where(duel_id: duel.id).index_by(&:role)
        TradeLocks.players(*seats.values.filter_map(&:player_id), player.id)
        now = Time.current
        DuelStake::SIDES.each { release_side(duel, it, seats[it]&.player_id, now) }
        Success(duel)
      end
    end

    private

    def trade_holds_offer?(duel) = duel.trade_id && Trade.exists?(id: duel.trade_id, status: "open")

    def release_side(duel, side, owner_id, now)
      stakes = DuelStake.reserved.where(duel_id: duel.id, side:).order(:card_season_id).lock.to_a
      return if stakes.empty?

      return stakes.each { it.update!(reserved_at: nil) } if side == "opponent" && trade_holds_offer?(duel)

      holdings = owner_id ? TradeLocks.holdings(owner_id, stakes.map(&:card_season_id)) : {}
      release(stakes.to_h { [ it.card_season_id, it.quantity ] }, holdings, now)
      DuelStake.where(id: stakes.map(&:id)).update_all(reserved_at: nil, updated_at: now)
    end
  end
end
