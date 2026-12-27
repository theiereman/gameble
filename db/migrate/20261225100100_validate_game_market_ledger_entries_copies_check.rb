class ValidateGameMarketLedgerEntriesCopiesCheck < ActiveRecord::Migration[8.1]
  def change
    validate_check_constraint :game_market_ledger_entries, name: "game_market_ledger_entries_copies_check"
  end
end
