class AddFoldedNotesToAccountsPlayers < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts_players, :folded_notes, :string, array: true, default: [], null: false
  end
end
