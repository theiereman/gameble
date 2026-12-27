class AddReferralCapsules < ActiveRecord::Migration[8.1]
  def change
    add_column :game_referrals, :earned_at, :datetime
    add_column :game_fortunes, :referral_packs, :integer, default: 0, null: false

    remove_check_constraint :game_packs,
      "kind = 'regular' OR kind = 'bonus' OR kind = 'reward' OR kind = 'duel' OR kind = 'pixel' OR kind = 'war' OR kind = 'daily_mission' OR kind = 'weekly_mission'",
      name: "game_packs_kind_check"
    add_check_constraint :game_packs,
      "kind = 'regular' OR kind = 'bonus' OR kind = 'reward' OR kind = 'duel' OR kind = 'pixel' OR kind = 'war' OR kind = 'daily_mission' OR kind = 'weekly_mission' " \
      "OR kind = 'referral'",
      name: "game_packs_kind_check", validate: false

    remove_check_constraint :game_packs,
      "array_ndims(card_season_ids) = 1 AND cardinality(card_season_ids) >= 1 AND array_position(card_season_ids, NULL::bigint) IS NULL AND (kind <> 'regular' OR cardinality(card_season_ids) = 5) AND (kind <> 'bonus' OR cardinality(card_season_ids) = 3) AND (kind <> 'duel' OR cardinality(card_season_ids) = 3) AND (kind <> 'pixel' OR cardinality(card_season_ids) = 3) AND (kind <> 'war' OR cardinality(card_season_ids) = 3) AND (kind <> 'daily_mission' OR cardinality(card_season_ids) = 3) AND (kind <> 'weekly_mission' OR cardinality(card_season_ids) = 3)",
      name: "game_packs_card_season_ids_check"
    add_check_constraint :game_packs,
      "array_ndims(card_season_ids) = 1 AND cardinality(card_season_ids) >= 1 AND array_position(card_season_ids, NULL::bigint) IS NULL AND (kind <> 'regular' OR cardinality(card_season_ids) = 5) AND (kind <> 'bonus' OR cardinality(card_season_ids) = 3) AND (kind <> 'duel' OR cardinality(card_season_ids) = 3) AND (kind <> 'pixel' OR cardinality(card_season_ids) = 3) AND (kind <> 'war' OR cardinality(card_season_ids) = 3) AND (kind <> 'daily_mission' OR cardinality(card_season_ids) = 3) AND (kind <> 'weekly_mission' OR cardinality(card_season_ids) = 3) " \
      "AND (kind <> 'referral' OR cardinality(card_season_ids) = 5)",
      name: "game_packs_card_season_ids_check", validate: false

    remove_check_constraint :game_fortunes,
      "regular_packs >= 0 AND bonus_packs >= 0 AND reward_packs >= 0 AND duel_packs >= 0 AND pixel_packs >= 0 AND war_packs >= 0 AND daily_mission_packs >= 0 AND weekly_mission_packs >= 0",
      name: "game_fortunes_packs_check"
    add_check_constraint :game_fortunes,
      "regular_packs >= 0 AND bonus_packs >= 0 AND reward_packs >= 0 AND duel_packs >= 0 AND pixel_packs >= 0 AND war_packs >= 0 AND daily_mission_packs >= 0 AND weekly_mission_packs >= 0 AND referral_packs >= 0",
      name: "game_fortunes_packs_check", validate: false
  end
end
