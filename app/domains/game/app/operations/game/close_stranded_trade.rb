module Game
  class CloseStrandedTrade < ApplicationOperation
    def call(token:)
      trade = step stranded(Trade.find_by(token:))

      transaction do
        TradeLocks.players(trade.proposer_id, trade.recipient_id)
        trade = Trade.lock.find(trade.id)
        step stranded(trade)
        trade.update!(status: "cancelled", closed_at: Time.current)
        data = { trade_id: trade.id, proposer_id: trade.proposer_id, recipient_id: trade.recipient_id }
        publish(StrandedTradeClosed.new(data:), stream_name: Operation.stream_name(trade.proposer_id))
        trade
      end
    end

    private

    def stranded(trade)
      stranded = trade&.status == "duelled" && trade.closed_at.nil? && !Duel.exists?(trade_id: trade.id, state: DuelClock::LAPSABLE)
      stranded ? Success(trade) : Failure(:trade_not_stranded)
    end
  end
end
