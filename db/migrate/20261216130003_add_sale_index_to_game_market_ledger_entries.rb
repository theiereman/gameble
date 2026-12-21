class AddSaleIndexToGameMarketLedgerEntries < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_market_ledger_entries, [ :player_id, :created_at ], where: "kind = 'sale'",
      name: "index_game_market_ledger_entries_sales", algorithm: :concurrently
  end
end
