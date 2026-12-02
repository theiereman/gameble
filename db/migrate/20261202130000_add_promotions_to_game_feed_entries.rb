# A member's promotion to grade 3 or more is a feed entry naming the service
# and grade, a promotion to grade 2 a notice in the member's bell alone, and
# the Direction's one reorganisation of services a feed entry by no player.
class AddPromotionsToGameFeedEntries < ActiveRecord::Migration[8.1]
  SERVICES = "service = 'archives' OR service = 'bourse' OR service = 'exchanges' OR service = 'exploration' OR service = 'strategy'".freeze

  def change
    add_column :game_feed_entries, :service, :string
    add_column :game_feed_entries, :grade, :integer, limit: 2

    remove_check_constraint :game_feed_entries,
      "kind = 'pull' OR kind = 'discovery' OR kind = 'trade' OR kind = 'repost' OR kind = 'set' OR kind = 'verdict' OR kind = 'sale' " \
      "OR kind = 'duel_stats'",
      name: "game_feed_entries_kind_check"
    add_check_constraint :game_feed_entries,
      "kind = 'pull' OR kind = 'discovery' OR kind = 'trade' OR kind = 'repost' OR kind = 'set' OR kind = 'verdict' OR kind = 'sale' " \
      "OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation'",
      name: "game_feed_entries_kind_check", validate: false

    remove_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats') = (card_season_id IS NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats') = (rarity IS NULL)",
      name: "game_feed_entries_set_check"
    add_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation') = (card_season_id IS NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation') = (rarity IS NULL)",
      name: "game_feed_entries_set_check", validate: false

    remove_check_constraint :game_feed_entries,
      "(kind = 'duel_stats') = (player_id IS NULL) AND (kind = 'duel_stats') = (moves IS NOT NULL)",
      name: "game_feed_entries_duel_stats_check"
    add_check_constraint :game_feed_entries,
      "(kind = 'duel_stats' OR kind = 'reorganisation') = (player_id IS NULL) AND (kind = 'duel_stats') = (moves IS NOT NULL)",
      name: "game_feed_entries_duel_stats_check", validate: false

    add_check_constraint :game_feed_entries, "(kind = 'promotion') = (service IS NOT NULL AND grade IS NOT NULL)",
      name: "game_feed_entries_promotion_check", validate: false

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
