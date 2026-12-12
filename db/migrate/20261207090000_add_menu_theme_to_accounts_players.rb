class AddMenuThemeToAccountsPlayers < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts_players, :menu_theme, :string
  end
end
