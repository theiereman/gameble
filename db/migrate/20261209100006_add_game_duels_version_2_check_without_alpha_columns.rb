# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class AddGameDuelsVersion2CheckWithoutAlphaColumns < ActiveRecord::Migration[8.1]
  ENDINGS = %w[ko own_riposte_ko life absence removed].freeze

  def change
    add_check_constraint :game_duels, "NOT (rules_version = 2) OR (state <> 'refused' AND (ending IS NOT NULL) = (state = 'finished') AND " \
      "((state::text <> 'active'::text AND state::text <> 'finished'::text) OR (challenger_life IS NOT NULL AND opponent_life IS NOT NULL)) AND " \
      "(state <> 'active' OR shooter IS NOT NULL) AND (ending IS NULL OR (#{one_of(:ending, ENDINGS)})) AND " \
      "(shooter IS NULL OR (shooter::text = 'challenger'::text OR shooter::text = 'opponent'::text)) AND " \
      "(mode = 'deferred') = (shot_days IS NOT NULL) AND (shot_days IS NULL OR shot_days BETWEEN 1 AND 3) AND " \
      "forfeited_by IS NULL)", name: "game_duels_version_2_shape_check", validate: false
  end

  private

  def one_of(column, values) = values.map { "#{column}::text = #{connection.quote(it)}::text" }.join(" OR ")
end
