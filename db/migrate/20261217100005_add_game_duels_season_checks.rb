# The lanes checks narrow to the lanes rules, and the season duel gets its own: a deck of fifteen, a score that fatigue
# can push below zero, and up to 200 turns for the duel and its seats.
class AddGameDuelsSeasonChecks < ActiveRecord::Migration[8.1]
  LANES_ENDINGS = %w[points absence removed].freeze
  SEASON_ENDINGS = %w[points spent absence removed].freeze

  def change
    add_check_constraint :game_duels, shape(3, LANES_ENDINGS, 4), name: "game_duels_lanes_v3_check", validate: false
    add_check_constraint :game_duels, started(3, 8, 12), name: "game_duels_started_lanes_v3_check", validate: false
    add_check_constraint :game_duels, shape(4, SEASON_ENDINGS, 200), name: "game_duels_season_check", validate: false
    add_check_constraint :game_duels, started(4, 15, 15), name: "game_duels_started_season_check", validate: false
    add_check_constraint :game_duels,
      "(rules_version = 4 OR (challenger_score >= 0 AND opponent_score >= 0)) AND " \
      "(rules_version <> 1 OR (challenger_score <= 10 AND opponent_score <= 10 AND challenger_score + opponent_score <= 10))",
      name: "game_duels_scores_by_rules_check", validate: false

    remove_check_constraint :game_duel_seats, "seen_turn >= 0 AND seen_turn <= 4", name: "game_duel_seats_seen_turn_check"
    add_check_constraint :game_duel_seats, "seen_turn >= 0 AND seen_turn <= 200", name: "game_duel_seats_seen_turn_check", validate: false
    remove_check_constraint :game_duel_seats, "clock_restarted_turn IS NULL OR (clock_restarted_turn >= 1 AND clock_restarted_turn <= 4)",
      name: "game_duel_seats_clock_restarted_turn_check"
    add_check_constraint :game_duel_seats, "clock_restarted_turn IS NULL OR (clock_restarted_turn >= 1 AND clock_restarted_turn <= 200)",
      name: "game_duel_seats_clock_restarted_turn_check", validate: false
  end

  private

  def shape(version, endings, turns)
    "rules_version <> #{version} OR (state <> 'accepted' AND state <> 'refused' AND (ending IS NOT NULL) = (state = 'finished') AND " \
      "(ending IS NULL OR (#{one_of(:ending, endings)})) AND revealed_turns >= 0 AND revealed_turns <= #{turns} AND " \
      "(state <> 'active' OR revealed_turns < #{turns}) AND (mode = 'deferred') = (turn_days IS NOT NULL) AND " \
      "(turn_days IS NULL OR (turn_days >= 1 AND turn_days <= 3)))"
  end

  def started(version, fewest, most)
    "rules_version <> #{version} OR (state <> 'active' AND state <> 'finished') OR (started_at IS NOT NULL AND " \
      "#{snapshot_complete(:challenger, fewest, most)} AND #{snapshot_complete(:opponent, fewest, most)})"
  end

  def snapshot_complete(role, fewest, most)
    size = "COALESCE(CASE WHEN jsonb_typeof(#{role}_cards) = 'array' THEN jsonb_array_length(#{role}_cards) END, 0)"
    "(#{size} BETWEEN #{fewest} AND #{most} AND COALESCE(cardinality(#{role}_draw_order), 0) = #{size})"
  end

  def one_of(column, values) = values.map { "#{column}::text = #{connection.quote(it)}::text" }.join(" OR ")
end
