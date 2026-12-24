module Game
  class EndSupersededDuel < ApplicationOperation
    include DuelSteps

    ENDINGS = { "challenged" => "lapsed", "accepted" => "lapsed", "active" => "cancelled" }.freeze

    def call(token:)
      duel = step open_superseded(Duel.find_by(token:))

      transaction do
        duel, seats = lock_duel(duel)
        step open_superseded(duel)
        step ReleaseStakes.new.call(player: nil, duel:)
        cancel_duelled_trade(duel)
        duel.update!(state: ENDINGS.fetch(duel.state), ended_at: Time.current, move_number: next_move(duel))
        DuelNotice.where(duel_id: duel.id).delete_all
        leave(seats)
        publish_superseded(duel, seats)
        release_deleted(seats)
        duel
      end
    end

    private

    def open_superseded(duel)
      superseded = duel&.turns? && !duel.current_rules? && ENDINGS.key?(duel.state)
      superseded ? Success(duel) : Failure(:not_superseded)
    end

    def cancel_duelled_trade(duel)
      trade = duel.trade_id && Trade.find_by(id: duel.trade_id, status: "duelled", closed_at: nil)
      trade&.update!(status: "cancelled", closed_at: Time.current)
    end

    def publish_superseded(duel, seats)
      data = { duel_id: duel.id, challenger_id: seats[:challenger].player_id, opponent_id: seats[:opponent]&.player_id }
      data[:trade_id] = duel.trade_id if duel.trade_id
      publish(DuelSuperseded.new(data:), stream_name: Operation.stream_name(seats[:challenger].player_id))
    end
  end
end
