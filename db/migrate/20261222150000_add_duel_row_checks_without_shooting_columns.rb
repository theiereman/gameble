# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class AddDuelRowChecksWithoutShootingColumns < ActiveRecord::Migration[8.1]
  ENDINGS = %w[ko own_riposte_ko life absence removed].freeze
  LEFTOVERS = {
    "open shooting duel(s)" => "SELECT COUNT(*) FROM game_duels WHERE rules_version = 2 AND state IN ('challenged', 'accepted', 'active')",
    "seum gauge(s)" => "SELECT COUNT(*) FROM game_duel_seum",
    "shooting duel notice(s)" => "SELECT COUNT(*) FROM game_duel_notices WHERE kind IN ('your_shot', 'to_launch')"
  }.freeze

  def up
    refuse_leftovers
    add_check_constraint :game_duels, "NOT (rules_version = 1) OR ending IS NULL", name: "game_duels_version_1_ending_check", validate: false
    add_check_constraint :game_duels, "NOT (rules_version = 2) OR (state <> 'refused' AND (ending IS NOT NULL) = (state = 'finished') AND " \
      "(ending IS NULL OR (#{one_of(:ending, ENDINGS)})) AND forfeited_by IS NULL)", name: "game_duels_version_2_row_check", validate: false
  end

  def down
    remove_check_constraint :game_duels, name: "game_duels_version_2_row_check"
    remove_check_constraint :game_duels, name: "game_duels_version_1_ending_check"
  end

  private

  def refuse_leftovers
    left = LEFTOVERS.transform_values { select_value(it).to_i }.select { |_what, count| count.positive? }
    return if left.empty?

    raise "#{left.map { |what, count| "#{count} #{what}" }.join(", ")} left: run game:switch_to_rules_version_3 with the previous release first"
  end

  def one_of(column, values) = values.map { "#{column}::text = #{connection.quote(it)}::text" }.join(" OR ")
end
