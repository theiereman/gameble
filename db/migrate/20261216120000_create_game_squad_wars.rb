class CreateGameSquadWars < ActiveRecord::Migration[8.1]
  def change
    create_table :game_squad_war_rounds do |t|
      t.datetime :starts_at, null: false
      t.datetime :created_at, null: false

      t.index :starts_at, unique: true
      t.check_constraint "extract(isodow FROM starts_at) = 1", name: "game_squad_war_rounds_monday_check"
    end

    create_table :game_squad_wars do |t|
      t.string :token, null: false, limit: 24
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.string :status, null: false, default: "running", limit: 10
      t.bigint :winner_side_id
      t.string :decided_by, limit: 10
      t.datetime :settled_at
      t.timestamps

      t.index :token, unique: true
      t.index :starts_at
      t.index %i[id starts_at], unique: true, name: "index_game_squad_wars_on_id_and_starts_at"
      t.index :status, where: "status = 'running'", name: "index_game_squad_wars_running"
      t.check_constraint "ends_at = starts_at + interval '7 days'", name: "game_squad_wars_window_check"
      t.check_constraint "extract(isodow FROM starts_at) = 1", name: "game_squad_wars_monday_check"
      t.check_constraint "status = 'running' OR status = 'settled'", name: "game_squad_wars_status_check"
      t.check_constraint "decided_by IS NULL OR (decided_by = 'fronts' OR decided_by = 'capsules' OR decided_by = 'sales' OR decided_by = 'age')", name: "game_squad_wars_decided_by_check"
      t.foreign_key :game_squad_war_rounds, column: :starts_at, primary_key: :starts_at
    end

    create_table :game_squad_war_sides do |t|
      t.bigint :war_id, null: false
      t.datetime :starts_at, null: false
      t.references :squad, null: false, foreign_key: { to_table: :game_squads }, index: false
      t.integer :duels
      t.integer :capsules
      t.bigint :sales
      t.integer :fronts_won
      t.timestamps

      t.index %i[squad_id starts_at], unique: true
      t.index %i[war_id squad_id], unique: true
      t.index %i[id starts_at], unique: true, name: "index_game_squad_war_sides_on_id_and_starts_at"
      t.foreign_key :game_squad_wars, column: %i[war_id starts_at], primary_key: %i[id starts_at]
    end

    safety_assured { add_foreign_key :game_squad_wars, :game_squad_war_sides, column: :winner_side_id }

    create_table :game_squad_war_members do |t|
      t.bigint :side_id, null: false
      t.datetime :starts_at, null: false
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }, index: false
      t.datetime :left_at
      t.references :capsule_pack, foreign_key: { to_table: :game_packs }, index: { unique: true }
      t.timestamps

      t.index %i[player_id starts_at], unique: true
      t.index %i[side_id starts_at]
      t.foreign_key :game_squad_war_sides, column: %i[side_id starts_at], primary_key: %i[id starts_at]
    end

    create_table :game_squad_sit_outs do |t|
      t.references :squad, null: false, foreign_key: { to_table: :game_squads }, index: false
      t.datetime :starts_at, null: false
      t.string :reason, null: false, limit: 10
      t.datetime :created_at, null: false

      t.index %i[squad_id starts_at], unique: true
      t.index :starts_at
      t.check_constraint "reason = 'ineligible' OR reason = 'odd'", name: "game_squad_sit_outs_reason_check"
    end
  end
end
