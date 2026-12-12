# What players show on their profile, written and read straight.
module Showcases
  def fill_showcase(player, card_season_ids)
    card_season_ids.each_with_index { |card_season_id, position| Game::ShowcaseEntry.create!(player_id: player.id, card_season_id:, position:) }
  end

  def showcased?(player, card_season_id) = Game::ShowcaseEntry.exists?(player_id: player.id, card_season_id:)
  def showcase_entry!(player, card_season_id, position:) = Game::ShowcaseEntry.create!(player_id: player.id, card_season_id:, position:)
  def showcase_entry_count = Game::ShowcaseEntry.count
  def showcase_entry_stamps = Game::ShowcaseEntry.order(:id).pluck(:position, :updated_at)
end
