# Custom sets made through the operation, over the fixture season's five
# published cards unless other card ids are given; a Steam library set
# written straight, as a sync leaves it; and what the sets hold.
module CustomSets
  def fixture_card_ids
    %i[common_card uncommon_card rare_card portal legendary_card].map { catalog_cards(it).id }
  end

  def create_custom_set(player, name: "Mes favoris", card_ids: fixture_card_ids.first(3))
    Game::CreateCustomSet.new.call(player:, name:, card_ids:).value!
  end

  def create_library_set(player, card_ids: fixture_card_ids.first(3), synced_at: 1.day.ago, library_private_since: nil)
    library_set = Game::CustomSet.create!(player_id: player.id, kind: Game::CustomSet::STEAM_LIBRARY, synced_at:, library_private_since:)
    Game::CustomSetGame.insert_all!(card_ids.map { { custom_set_id: library_set.id, card_id: it } }) if card_ids.any?
    library_set
  end

  # Shown sets of one game each, followed: written straight, past the author's slots and the follow limit.
  def insert_followed_sets(owner, follower, count)
    count.times do |index|
      set = Game::CustomSet.create!(player_id: owner.id, name: "Set #{index}", kind: Game::CustomSet::CUSTOM, shared_at: Time.current)
      Game::CustomSetGame.create!(custom_set_id: set.id, card_id: catalog_cards(:portal).id)
      Game::CustomSetFollow.create!(player_id: follower.id, custom_set_id: set.id)
    end
  end

  def library_set_count(player) = Game::CustomSet.steam_library.where(player_id: player.id).count
  def any_library_set? = Game::CustomSet.steam_library.exists?
  def library_set?(player) = Game::CustomSet.steam_library.exists?(player_id: player.id)
  def library_set_of(player) = Game::CustomSet.steam_library.find_by!(player_id: player.id)
  def custom_set?(id) = Game::CustomSet.exists?(id)
  def custom_set_of?(player) = Game::CustomSet.exists?(player_id: player.id)
  def delete_custom_set!(id) = Game::CustomSet.where(id:).delete_all
  def custom_set_card_ids(custom_set_id) = Game::CustomSetGame.where(custom_set_id:).order(:card_id).pluck(:card_id)
  def latest_custom_set = Game::CustomSet.last
  def unsync_library_sets!(player) = Game::CustomSet.steam_library.where(player_id: player.id).update_all(synced_at: nil)
  def custom_set_game_ids(custom_set) = Game::CustomSetGame.where(custom_set_id: custom_set.id).order(:id).pluck(:card_id)
  def custom_set_game_row_ids(custom_set) = Game::CustomSetGame.where(custom_set_id: custom_set.id).pluck(:id, :card_id).flatten
  def add_custom_set_game!(custom_set, card_id) = Game::CustomSetGame.create!(custom_set_id: custom_set.id, card_id:)

  def custom_set_count = Game::CustomSet.count

  # The games of one set, of several (ids) or of every set.
  def custom_set_game_count(custom_set_ids = nil) = Game::CustomSetGame.where({ custom_set_id: custom_set_ids }.compact).count
end
