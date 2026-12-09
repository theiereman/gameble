module Game
  # Shifts one player's copies of the cards of a batch, in card-season order: `given` leaves, `gained` arrives, `released` frees reserved copies, `reserved` holds more.
  module MoveHoldings
    private

    def move(player_id, holdings, given:, gained:, released:, now:, reserved: {})
      (given.keys | gained.keys | reserved.keys).sort.each do |card_season_id|
        net = gained.fetch(card_season_id, 0) - given.fetch(card_season_id, 0)
        hold = reserved.fetch(card_season_id, 0) - released.fetch(card_season_id, 0)
        holding = holdings[card_season_id]
        if holding.nil?
          Holding.insert_all!([ { player_id:, card_season_id:, quantity: net, reserved: hold, last_gained_at: now, created_at: now, updated_at: now } ],
            record_timestamps: false)
        elsif net.positive?
          Holding.where(id: holding.id).update_all([ "quantity = quantity + ?, reserved = reserved + ?, last_gained_at = ?, updated_at = ?", net, hold, now, now ])
        else
          Holding.where(id: holding.id).update_all([ "quantity = quantity + ?, reserved = reserved + ?, updated_at = ?", net, hold, now ])
        end
      end
    end
  end
end
