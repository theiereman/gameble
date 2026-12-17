class AddFeeIndexToGameMarketLedgerEntries < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_market_ledger_entries, [ :player_id, :created_at ], where: "kind = 'stamp' OR kind = 'commission'",
      name: "index_game_market_ledger_entries_fees", algorithm: :concurrently
  end
end
