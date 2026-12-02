class IndexGameDuelsOnTrade < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    add_index :game_duels, :trade_id, where: "trade_id IS NOT NULL", algorithm: :concurrently
  end
end
