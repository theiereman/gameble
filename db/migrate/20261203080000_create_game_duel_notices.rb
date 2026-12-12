class CreateGameDuelNotices < ActiveRecord::Migration[8.1]
  KINDS = %w[received your_shot to_launch lapsed finished].freeze

  def change
    create_table :game_duel_notices do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.references :duel, null: false, index: false, foreign_key: { to_table: :game_duels }
      t.string :kind, null: false
      t.datetime :noticed_at, null: false

      t.check_constraint "kind ~ '^(#{KINDS.join("|")})$'", name: "game_duel_notices_kind_check"
    end
  end
end
