class AddIconColorToGameSquads < ActiveRecord::Migration[8.1]
  def change
    add_column :game_squads, :crest_icon_color, :string, limit: 20, null: false, default: "white"
  end
end
