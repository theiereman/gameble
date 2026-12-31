class AddGuidedToGameDuels < ActiveRecord::Migration[8.1]
  def change
    add_column :game_duels, :guided, :boolean, default: false, null: false
  end
end
