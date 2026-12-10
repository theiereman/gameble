require_relative "../../app/domains/game/test/support/pack_histories"
require_relative "../../app/domains/game/test/support/trade_records"
require_relative "../../app/domains/market/test/support/market_history"

module AltSignalSeeds
  include PackHistories
  include TradeRecords
  include MarketHistory

  def settled_stake!(loser, winner, quantity: 4, closed_at: 1.day.ago)
    trade = trade!(winner, loser, offered: 1, requested: quantity, closed_at:, status: "duelled")
    duel = Game::Duel.create!(state: "challenged", rules_version: 2, mode: "deferred", shot_days: 1, trade_id: trade.id)
    duel.update_columns(state: "finished", result: "challenger", ending: "ko", ended_at: closed_at, started_at: closed_at, first_caller: "challenger",
      shooter: "challenger", challenger_life: 3, opponent_life: 0)
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: winner.id, status: "left")
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: loser.id, status: "left")
    card_season_id = catalog_card_seasons(:common_card_one).id
    Game::DuelStake.create!(duel:, side: "opponent", card_season_id:, quantity:)
    Game::DuelStake.create!(duel:, side: "challenger", card_season_id: catalog_card_seasons(:uncommon_card_one).id, quantity: 1)
    duel
  end
end
