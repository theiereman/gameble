class BackfillReferralEarnedAtAndValidateReferralChecks < ActiveRecord::Migration[8.1]
  def up
    safety_assured { execute "UPDATE game_referrals SET earned_at = settled_at WHERE pack_id IS NOT NULL AND earned_at IS NULL" }

    validate_check_constraint :game_packs, name: "game_packs_kind_check"
    validate_check_constraint :game_packs, name: "game_packs_card_season_ids_check"
    validate_check_constraint :game_fortunes, name: "game_fortunes_packs_check"
  end

  def down
  end
end
