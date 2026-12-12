module Game
  # A step for another domain's operation to take copies from a player, hold them, or free them, under the bank locks the caller holds.
  # `given` leaves the player and the showcase forgets what they no longer hold; `reserved` holds copies and `released` frees them.
  module MoveCopies
    extend MoveHoldings

    def self.call(player_id:, now:, given: {}, reserved: {}, released: {})
      card_season_ids = (given.keys | reserved.keys | released.keys).sort
      holdings = LockedHoldings.of(player_id, card_season_ids)
      held = card_season_ids.to_h { [ it, reserved.fetch(it, 0) - released.fetch(it, 0) ] }.reject { |_, change| change.zero? }
      move(player_id, holdings, given:, gained: {}, released: {}, reserved: held, now:)
      ShowcaseEntry.remove_unheld(player_id, given.keys)
      nil
    end
  end
end
