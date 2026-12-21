class CreateGameSquadInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :game_squad_invitations do |t|
      t.string :token, null: false, limit: 24
      t.references :squad, null: false, foreign_key: { to_table: :game_squads }
      t.references :inviter, null: false, foreign_key: { to_table: :accounts_players }
      t.references :invitee, null: false, foreign_key: { to_table: :accounts_players }
      t.string :status, null: false, default: "pending", limit: 10
      t.datetime :expires_at, null: false
      t.timestamps

      t.index :token, unique: true
      t.index %i[squad_id invitee_id], unique: true, where: "status = 'pending'", name: "index_game_squad_invitations_on_pending_pair"
      t.check_constraint "status = 'pending' OR status = 'accepted' OR status = 'ignored' OR status = 'expired' OR status = 'void'", name: "game_squad_invitations_status_check"
    end

    create_table :game_squad_exclusions do |t|
      t.references :squad, null: false, foreign_key: { to_table: :game_squads }
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }
      t.datetime :created_at, null: false

      t.index %i[squad_id player_id], unique: true
    end

    create_table :game_squad_notices do |t|
      t.references :player, null: false, foreign_key: { to_table: :accounts_players }
      t.string :kind, null: false, limit: 20
      t.string :subject_token, null: false, limit: 24
      t.datetime :created_at, null: false

      t.index %i[player_id kind subject_token], unique: true, name: "index_game_squad_notices_on_player_kind_subject"
      t.check_constraint "kind = 'war_started' OR kind = 'war_result' OR kind = 'removed' OR kind = 'invitation' OR kind = 'name_hidden'", name: "game_squad_notices_kind_check"
    end
  end
end
