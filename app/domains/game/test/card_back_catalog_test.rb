require "test_helper"
require "support/game_packs"

class Game::CardBackCatalogTest < ActiveSupport::TestCase
  include GamePacks

  setup do
    @player = accounts_players(:player)
    Game::CreatePlayerState.new.call(player: @player).value!
  end

  def choose(key, player: @player) = Game::PlayerState.where(player_id: player.id).update_all(active_card_back: key)
  def unlock(key, player: @player) = Game::CardBackUnlock.record(player.id, key, Time.current)

  test "the catalogue opens with the five base backs, Standard first, which need no unlock row" do
    assert_equal %w[standard emeraude amethyste rubis argent], Game::CardBackCatalog::KEYS.first(5)
    assert_equal [ :always ], Game::CardBackCatalog::BASE_KEYS.map { Game::CardBackCatalog.find(it).unlock.kind }.uniq
    assert_nil Game::CardBackCatalog.find("unknown")
  end

  test "every theme and hall of fame set has a back, and no other set does" do
    assert_equal Catalog::Themes.keys.sort, Game::CardBackCatalog::THEME_KEYS.sort
    assert_equal Catalog::HallOfFame.keys.sort, Game::CardBackCatalog::HALL_OF_FAME_KEYS.sort
  end

  test "a set back is keyed by its kind and key and unlocks on that set's tier" do
    back = Game::CardBackCatalog.find("set-hall_of_fame-mal-aimes")

    assert_equal "back-hall_of_fame-mal-aimes", back.asset
    assert_equal :set_tier, back.unlock.kind
    assert_equal [ "hall_of_fame", "mal-aimes" ], back.unlock.target
    assert_equal 5 + 43 + 4 + 8, Game::CardBackCatalog::KEYS.size
  end

  test "every back has its image in the five card sizes" do
    sizes = %w[xs s m l xl]
    missing = Game::CardBackCatalog::CATALOGUE.flat_map { |back| sizes.map { |size| "#{back.asset}-#{size}.png" } }
      .reject { |file| Rails.root.join("app/frontend/images/pixel", file).exist? }

    assert_empty missing
  end

  test "a new account wears Standard" do
    assert_equal "standard", Game::CardBackCatalog.active_key(@player)
  end

  test "a player without a state row wears Standard" do
    assert_equal "standard", Game::CardBackCatalog.active_key(accounts_players(:moderator))
  end

  test "an unlocked chosen back is the active one, in one query" do
    unlock("aurore")
    choose("aurore")

    key = nil
    assert_queries_count(1) { key = Game::CardBackCatalog.active_key(@player) }
    assert_equal "aurore", key
  end

  test "a chosen base back is the active one without an unlock row" do
    choose("rubis")

    assert_equal "rubis", Game::CardBackCatalog.active_key(@player)
  end

  test "a chosen back that is not unlocked falls back to Standard" do
    choose("aurore")

    assert_equal "standard", Game::CardBackCatalog.active_key(@player)
  end

  test "a chosen back since retired from the catalogue falls back to Standard, its unlock kept" do
    unlock("saison-1")
    choose("saison-1")

    assert_equal "standard", Game::CardBackCatalog.active_key(@player)
    assert_equal :active, Game::CardBackShelf.call(@player).find { it.key == "standard" }.state
  end

  test "another player's unlock does not make a back active" do
    unlock("aurore", player: accounts_players(:moderator))
    choose("aurore")

    assert_equal "standard", Game::CardBackCatalog.active_key(@player)
  end
end
