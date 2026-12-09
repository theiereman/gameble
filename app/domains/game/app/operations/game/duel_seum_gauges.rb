module Game
  module DuelSeumGauges
    private

    def hold_seum(duel, seats)
      return if duel.practice?

      ids = seats.values.map(&:player_id)
      DuelSeum.where(player_id: ids, opponent_id: ids, notches: DuelSeum::FULL, held_by_id: nil).order(:id).lock.each do |gauge|
        gauge.update!(held_by_id: duel.id)
        seats.values.find { it.player_id == gauge.player_id }.update!(seum_ready: true)
      end
    end

    def seum_available(seat) = seat.seum_ready ? Success() : Failure(:seum_unavailable)

    def spend_seum(duel, seat)
      gauge = DuelSeum.lock.find_by!(player_id: seat.player_id, held_by_id: duel.id)
      gauge.notches = 0 if gauge.notches == DuelSeum::FULL
      gauge.update!(held_by_id: nil)
      seat.update!(seum_ready: false)
    end

    def settle_seum(duel, seats, winner)
      DuelSeum.where(held_by_id: duel.id).order(:id).lock.each { it.update!(held_by_id: nil) }
      return Success() unless DuelStake.exists?(duel_id: duel.id) && DuelRules.shooting::ROLES.include?(winner)

      won = seats.fetch(winner).player_id
      lost = seats.fetch(DuelRules.shooting.other(winner)).player_id
      return Success() unless won && lost

      fill_seum(lost, won)
      empty_seum(won, lost)
      Success()
    end

    def fill_seum(player_id, opponent_id)
      gauge = DuelSeum.lock.find_or_create_by!(player_id:, opponent_id:)
      gauge.update!(notches: [ gauge.notches + 1, DuelSeum::FULL ].min)
    end

    def empty_seum(player_id, opponent_id)
      DuelSeum.where(player_id:, opponent_id:).update_all(notches: 0, updated_at: Time.current)
    end
  end
end
