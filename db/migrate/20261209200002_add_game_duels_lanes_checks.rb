# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class AddGameDuelsLanesChecks < ActiveRecord::Migration[8.1]
  ENDINGS = %w[points absence removed].freeze

  def change
    add_check_constraint :game_duels, lanes_shape, name: "game_duels_lanes_check", validate: false
    add_check_constraint :game_duels, started_lanes, name: "game_duels_started_lanes_check", validate: false
    add_check_constraint :game_duels,
      "challenger_score >= 0 AND opponent_score >= 0 AND " \
      "(rules_version <> 1 OR (challenger_score <= 10 AND opponent_score <= 10 AND challenger_score + opponent_score <= 10))",
      name: "game_duels_scores_by_version_check", validate: false
  end

  private

  def lanes_shape
    "rules_version < 3 OR (state <> 'accepted' AND state <> 'refused' AND (ending IS NOT NULL) = (state = 'finished') AND " \
      "(ending IS NULL OR (#{one_of(:ending, ENDINGS)})) AND revealed_turns >= 0 AND revealed_turns <= 4 AND " \
      "(state <> 'active' OR revealed_turns < 4) AND (mode = 'deferred') = (turn_days IS NOT NULL) AND " \
      "(turn_days IS NULL OR (turn_days >= 1 AND turn_days <= 3)))"
  end

  def started_lanes
    "rules_version < 3 OR (state <> 'active' AND state <> 'finished') OR (started_at IS NOT NULL AND " \
      "#{snapshot_complete(:challenger)} AND #{snapshot_complete(:opponent)})"
  end

  def snapshot_complete(role)
    size = "COALESCE(CASE WHEN jsonb_typeof(#{role}_cards) = 'array' THEN jsonb_array_length(#{role}_cards) END, 0)"
    "(#{size} BETWEEN 8 AND 12 AND COALESCE(cardinality(#{role}_draw_order), 0) = #{size})"
  end

  def one_of(column, values) = values.map { "#{column}::text = #{connection.quote(it)}::text" }.join(" OR ")
end
