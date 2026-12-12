# PostgreSQL stores `column IN (...)` on a varchar column in a form that db/schema.rb does not round-trip.
class AddVersion2ColumnsToDuels < ActiveRecord::Migration[8.1]
  V1 = "rules_version = 1".freeze
  V2 = "rules_version = 2".freeze
  ENDINGS = %w[ko own_riposte_ko life absence removed].freeze
  MODES = %w[live deferred practice].freeze

  def up
    add_column :game_duels, :mode, :string, default: "live", null: false
    add_column :game_duels, :shot_days, :integer, limit: 2
    add_column :game_duels, :challenger_life, :integer, limit: 2
    add_column :game_duels, :opponent_life, :integer, limit: 2
    add_column :game_duels, :shooter, :string
    add_column :game_duels, :ending, :string
    add_column :game_duel_seats, :mode, :string, default: "live", null: false

    safety_assured do
      execute "UPDATE game_duels SET mode = 'practice' WHERE practice"
      execute "UPDATE game_duel_seats SET mode = game_duels.mode FROM game_duels WHERE game_duels.id = game_duel_seats.duel_id"
    end

    create_shots_table
    add_duel_checks
    add_seat_checks
    replace_started_check
  end

  def down
    execute "ALTER TABLE game_duels ADD CONSTRAINT game_duels_started_check_old CHECK (#{started_check_v1}) NOT VALID"
    remove_check_constraint :game_duels, name: "game_duels_started_v1_check"
    remove_check_constraint :game_duels, name: "game_duels_started_v2_check"
    rename_constraint_back
    drop_table :game_duel_shots
    remove_column :game_duel_seats, :mode
    remove_columns :game_duels, :mode, :shot_days, :challenger_life, :opponent_life, :shooter, :ending
  end

  private

  def create_shots_table
    create_table :game_duel_shots do |t|
      t.references :duel, null: false, foreign_key: { to_table: :game_duels }, index: false
      t.integer :number, limit: 2, null: false
      t.string :shooter, null: false
      t.integer :card_index, limit: 2
      t.integer :target_index, limit: 2
      t.integer :attack, limit: 2
      t.integer :defence, limit: 2
      t.boolean :seum, null: false, default: false
      t.integer :roll, limit: 2
      t.boolean :hit
      t.integer :damage, limit: 2
      t.integer :riposte, limit: 2
      t.integer :challenger_life_after, limit: 2, null: false
      t.integer :opponent_life_after, limit: 2, null: false
      t.boolean :passed, null: false, default: false
      t.string :token
      t.datetime :created_at, null: false
    end
    add_index :game_duel_shots, %i[duel_id number], unique: true
    add_index :game_duel_shots, %i[duel_id token], unique: true, where: "token IS NOT NULL"
    add_check_constraint :game_duel_shots, "(shooter::text = 'challenger'::text OR shooter::text = 'opponent'::text)", name: "game_duel_shots_shooter_check"
    add_check_constraint :game_duel_shots, "number >= 1 AND challenger_life_after >= 0 AND opponent_life_after >= 0", name: "game_duel_shots_counts_check"
    add_check_constraint :game_duel_shots, "NOT passed OR (card_index IS NULL AND target_index IS NULL AND attack IS NULL AND defence IS NULL AND " \
      "NOT seum AND roll IS NULL AND hit IS NULL AND damage IS NULL AND riposte IS NULL)", name: "game_duel_shots_pass_check"
    add_check_constraint :game_duel_shots, "passed OR (card_index IS NOT NULL AND attack IS NOT NULL AND hit IS NOT NULL AND " \
      "damage IS NOT NULL AND riposte IS NOT NULL)", name: "game_duel_shots_shot_check"
    add_check_constraint :game_duel_shots, "(roll IS NULL) = (target_index IS NULL) AND (roll IS NULL) = (defence IS NULL)", name: "game_duel_shots_target_check"
  end

  def add_duel_checks
    add_check_constraint :game_duels, "(#{one_of(:mode, MODES)})", name: "game_duels_mode_check", validate: false
    add_check_constraint :game_duels, "NOT (#{V1}) OR (challenger_life IS NULL AND opponent_life IS NULL AND shooter IS NULL AND " \
      "ending IS NULL AND shot_days IS NULL)", name: "game_duels_version_1_check", validate: false
    add_check_constraint :game_duels, "NOT (#{V2}) OR (state <> 'refused' AND (ending IS NOT NULL) = (state = 'finished') AND " \
      "((state::text <> 'active'::text AND state::text <> 'finished'::text) OR (challenger_life IS NOT NULL AND opponent_life IS NOT NULL)) AND " \
      "(state <> 'active' OR shooter IS NOT NULL) AND (ending IS NULL OR (#{one_of(:ending, ENDINGS)})) AND " \
      "(shooter IS NULL OR (shooter::text = 'challenger'::text OR shooter::text = 'opponent'::text)) AND " \
      "(mode = 'deferred') = (shot_days IS NOT NULL) AND (shot_days IS NULL OR shot_days BETWEEN 1 AND 3) AND " \
      "NOT practice AND bot_archetype IS NULL AND forfeited_by IS NULL)", name: "game_duels_version_2_check", validate: false
  end

  def add_seat_checks
    add_check_constraint :game_duel_seats, "(#{one_of(:mode, MODES)})", name: "game_duel_seats_mode_check", validate: false
  end

  def replace_started_check
    add_check_constraint :game_duels, "NOT (#{V1}) OR state = 'cancelled' OR #{started_check_v1}", name: "game_duels_started_v1_check", validate: false
    add_check_constraint :game_duels, "NOT (#{V2}) OR state = 'cancelled' OR ((state::text = 'active'::text OR state::text = 'finished'::text)) = (started_at IS NOT NULL AND first_caller IS NOT NULL)",
      name: "game_duels_started_v2_check", validate: false
    remove_check_constraint :game_duels, name: "game_duels_started_check"
  end

  def started_check_v1
    "((state::text = 'active'::text OR state::text = 'finished'::text)) = (started_at IS NOT NULL AND first_caller IS NOT NULL AND challenger_cards IS NOT NULL AND " \
      "opponent_cards IS NOT NULL AND challenger_draw_order IS NOT NULL AND opponent_draw_order IS NOT NULL)"
  end

  def rename_constraint_back
    execute "ALTER TABLE game_duels RENAME CONSTRAINT game_duels_started_check_old TO game_duels_started_check"
  end

  def one_of(column, values) = values.map { "#{column}::text = #{connection.quote(it)}::text" }.join(" OR ")
end
