class AddCopiesToGameMarketLedgerEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :game_market_ledger_entries, :copies, :integer
    add_check_constraint :game_market_ledger_entries, "copies IS NULL OR (kind = 'mint' AND copies > 0)",
      name: "game_market_ledger_entries_copies_check", validate: false
  end
end
