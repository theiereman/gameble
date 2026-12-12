class AddAnnouncementsToGameFeedEntries < ActiveRecord::Migration[8.1]
  SERVICES = "service = 'archives' OR service = 'bourse' OR service = 'exchanges' OR service = 'exploration' OR service = 'strategy'".freeze
  KINDS = %w[pull discovery trade repost set verdict sale promotion reorganisation nomination].freeze
  WITHOUT_CARD = "kind = 'set' OR kind = 'verdict' OR kind = 'promotion' OR kind = 'reorganisation' OR kind = 'nomination'".freeze

  def change
    add_column :game_feed_entries, :service, :string
    add_column :game_feed_entries, :grade, :integer, limit: 2
    add_column :game_feed_entries, :season_number, :integer

    add_check_constraint :game_feed_entries, KINDS.map { "kind = '#{it}'" }.join(" OR "),
      name: "game_feed_entries_kind_v3_check", validate: false
    add_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (#{WITHOUT_CARD}) = (card_season_id IS NULL) AND (#{WITHOUT_CARD}) = (rarity IS NULL)",
      name: "game_feed_entries_set_v3_check", validate: false
    add_check_constraint :game_feed_entries, "(kind = 'reorganisation' OR kind = 'nomination') = (player_id IS NULL)",
      name: "game_feed_entries_player_check", validate: false
    add_check_constraint :game_feed_entries, "(kind = 'promotion') = (service IS NOT NULL AND grade IS NOT NULL)",
      name: "game_feed_entries_promotion_check", validate: false
    add_check_constraint :game_feed_entries, "(kind = 'nomination') = (season_number IS NOT NULL)",
      name: "game_feed_entries_nomination_check", validate: false

    create_table :game_promotion_notices do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.string :service, null: false
      t.integer :grade, limit: 2, null: false
      t.timestamps

      t.index [ :player_id, :service, :grade ], unique: true, name: "index_game_promotion_notices_one_per_grade"
      t.check_constraint SERVICES, name: "game_promotion_notices_service_check"
      t.check_constraint "grade BETWEEN 2 AND 5", name: "game_promotion_notices_grade_check"
    end
  end
end
