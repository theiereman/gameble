class AddYourTurnToGameDuelNoticeKinds < ActiveRecord::Migration[8.1]
  KINDS = %w[received your_turn your_shot reminder to_launch lapsed finished].freeze

  def change
    add_check_constraint :game_duel_notices, "kind ~ '^(#{KINDS.join("|")})$'", name: "game_duel_notices_kind_v3_check", validate: false
  end
end
