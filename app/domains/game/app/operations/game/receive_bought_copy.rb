module Game
  # A step for another domain's operation that hands a player a copy they bought: it receives the player's pending season
  # allocation first, then credits the copy and records the set tiers it reaches. The caller's event is the one event, except for the tiers.
  class ReceiveBoughtCopy < Operation
    include MoveHoldings

    def call(player:, card_season_id:, now:)
      season = Catalog::PublishedSeason.call
      step ReceiveSeasonAllocation.new.call(player:, season:)
      move(player.id, LockedHoldings.of(player.id, [ card_season_id ]), given: {}, gained: { card_season_id => 1 }, released: {}, now:)
      reached = season ? SetTier.record(player_id: player.id, card_season_ids: [ card_season_id ], season_id: season.id, reached_by: "trade", pack_id: nil, now:) : {}
      step publish_tiers(player.id, reached)
    end
  end
end
