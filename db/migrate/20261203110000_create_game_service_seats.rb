# Each season's Executive Committee, one seat per service and season with no
# holder when vacant; a notice for each holder who lost every seat; and
# Management's nomination feed entry, which names the season and no player.
class CreateGameServiceSeats < ActiveRecord::Migration[8.1]
  SERVICES = "service = 'archives' OR service = 'bourse' OR service = 'exchanges' OR service = 'exploration' OR service = 'strategy'".freeze

  def change
    create_table :game_service_seats do |t|
      t.string :service, null: false
      t.integer :season_number, null: false
      t.references :player, foreign_key: { to_table: :accounts_players }
      t.timestamps

      t.index [ :service, :season_number ], unique: true
      t.check_constraint SERVICES, name: "game_service_seats_service_check"
      t.check_constraint "season_number > 0", name: "game_service_seats_season_number_check"
    end

    create_table :game_seat_notices do |t|
      t.references :player, null: false, index: false, foreign_key: { to_table: :accounts_players }
      t.integer :season_number, null: false
      t.timestamps

      t.index [ :player_id, :season_number ], unique: true
      t.check_constraint "season_number > 0", name: "game_seat_notices_season_number_check"
    end

    add_column :game_feed_entries, :season_number, :integer

    remove_check_constraint :game_feed_entries,
      "kind = 'pull' OR kind = 'discovery' OR kind = 'trade' OR kind = 'repost' OR kind = 'set' OR kind = 'verdict' OR kind = 'sale' " \
      "OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation'",
      name: "game_feed_entries_kind_check"
    add_check_constraint :game_feed_entries,
      "kind = 'pull' OR kind = 'discovery' OR kind = 'trade' OR kind = 'repost' OR kind = 'set' OR kind = 'verdict' OR kind = 'sale' " \
      "OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation' OR kind = 'nomination'",
      name: "game_feed_entries_kind_check", validate: false

    remove_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation') = (card_season_id IS NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation') = (rarity IS NULL)",
      name: "game_feed_entries_set_check"
    add_check_constraint :game_feed_entries,
      "(kind = 'set') = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation' OR kind = 'nomination') = (card_season_id IS NULL) " \
      "AND (kind = 'set' OR kind = 'verdict' OR kind = 'duel_stats' OR kind = 'promotion' OR kind = 'reorganisation' OR kind = 'nomination') = (rarity IS NULL)",
      name: "game_feed_entries_set_check", validate: false

    remove_check_constraint :game_feed_entries,
      "(kind = 'duel_stats' OR kind = 'reorganisation') = (player_id IS NULL) AND (kind = 'duel_stats') = (moves IS NOT NULL)",
      name: "game_feed_entries_duel_stats_check"
    add_check_constraint :game_feed_entries,
      "(kind = 'duel_stats' OR kind = 'reorganisation' OR kind = 'nomination') = (player_id IS NULL) AND (kind = 'duel_stats') = (moves IS NOT NULL)",
      name: "game_feed_entries_duel_stats_check", validate: false

    add_check_constraint :game_feed_entries, "(kind = 'nomination') = (season_number IS NOT NULL)",
      name: "game_feed_entries_nomination_check", validate: false
  end
end
