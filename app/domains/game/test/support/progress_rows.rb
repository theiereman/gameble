require_relative "achievement_records"
require_relative "capacity_slots"
require_relative "custom_sets"

# A player's progress (achievements, state, tiers, backs, goals, own sets,
# showcase), arranged and read for the tests of the web layer.
module ProgressRows
  include AchievementRecords
  include CapacitySlots
  include CustomSets

  def record_achievement!(player, key, at: Time.current, claimed: false)
    Game::AchievementUnlock.record(player.id, key, at, claimed:)
  end

  def claim_achievement_straight!(player, key, at: Time.current)
    Game::AchievementUnlock.create!(player_id: player.id, achievement: key, unlocked_at: at, claimed_at: at)
  end

  def claimed_achievement_count(**where) = Game::AchievementUnlock.claimed.where(where).count
  def offered_achievement_count = Game::Achievements.offered.size
  def offered_achievement_thresholds = Game::Achievements.offered.map(&:threshold)
  def every_achievement_key = Game::Achievements::CATALOGUE.map(&:key)

  def player_state_values(player, *columns) = Game::PlayerState.where(player_id: player.id).pick(*columns)
  def player_state_snapshot(player) = Game::PlayerState.find_by!(player_id: player.id).attributes
  def player_state_count(player = nil) = Game::PlayerState.where({ player_id: player&.id }.compact).count
  def collection_watermarks = Game::PlayerState.pluck(:collection_seen_up_to)
  def update_player_state!(player, **attributes) = Game::PlayerState.where(player_id: player.id).update_all(attributes)
  def delete_player_state!(player) = Game::PlayerState.where(player_id: player.id).delete_all
  def contribution_marked?(player) = Game::PlayerState.where(player_id: player.id).where.not(code_contribution_at: nil).exists?
  def supporter_marked?(player) = Game::PlayerState.where(player_id: player.id).where.not(supporter_at: nil).exists?

  def record_set_tier!(player, set_id, tier, reached_by: "trade", reached_at: Time.current, **attributes)
    Game::SetTier.create!(player_id: player.id, set_id:, tier: tier.to_s, reached_by:, reached_at:, **attributes)
  end

  def set_tier_count = Game::SetTier.count
  def forget_set_tiers!(player) = Game::SetTier.where(player_id: player.id).delete_all
  def insert_reached_tiers!(rows) = Game::SetTier.insert_all!(rows)

  def unlock_back!(player, key, at: Time.current) = Game::CardBackUnlock.record(player.id, key, at)

  def goal_count(player = nil) = Game::Goal.where({ player_id: player&.id }.compact).count
  def goal_ids(player) = Game::Goal.where(player_id: player.id).ids
  def goal_rows(player) = Game::Goal.where(player_id: player.id).order(:position).pluck(:position, :set_kind, :set_key, :custom_set_id)

  def custom_set_count = Game::CustomSet.count
  def custom_set_exists?(id) = Game::CustomSet.exists?(id)
  def latest_custom_set = Game::CustomSet.last
  def unsync_library_sets!(player) = Game::CustomSet.steam_library.where(player_id: player.id).update_all(synced_at: nil)
  def custom_set_game_count(custom_set = nil) = Game::CustomSetGame.where({ custom_set_id: custom_set&.id }.compact).count
  def custom_set_game_ids(custom_set) = Game::CustomSetGame.where(custom_set_id: custom_set.id).order(:id).pluck(:card_id)
  def custom_set_game_row_ids(custom_set) = Game::CustomSetGame.where(custom_set_id: custom_set.id).pluck(:id, :card_id).flatten
  def add_custom_set_game!(custom_set, card_id) = Game::CustomSetGame.create!(custom_set_id: custom_set.id, card_id:)

  def bought_slots(player, kind) = Game::CapacitySlot.where(player_id: player.id, kind:).pick(:bought)
  def capacity_slot_count = Game::CapacitySlot.count

  def showcase_entry!(player, card_season_id, position:) = Game::ShowcaseEntry.create!(player_id: player.id, card_season_id:, position:)
  def showcase_entry_count = Game::ShowcaseEntry.count
  def showcase_entry_stamps = Game::ShowcaseEntry.order(:id).pluck(:position, :updated_at)
end
