require "test_helper"
require_relative "../../support/game_sets"

class Game::MenuThemesTest < ActiveSupport::TestCase
  include GameSets

  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def reach(key, tier: "complete", kind: "theme", season: catalog_seasons(:one), player: @player)
    set_id = insert_set([], { bronze: 1, complete: 5 }, kind:, key:, params: { kind => key }, season:)
    Game::SetTier.create!(player_id: player.id, set_id:, tier:, reached_by: "trade", reached_at: Time.current)
    set_id
  end

  def choose(key, player: @player) = Game::PlayerState.where(player_id: player.id).update_all(active_menu_theme: key)

  def stored = Game::PlayerState.where(player_id: @player.id).pick(:active_menu_theme)

  test "every theme set has a menu theme, a hall of fame set has none, and no theme is named as the default is" do
    assert_equal Game::CardBacks::THEME_KEYS, Game::MenuThemes::KEYS
    assert_equal 43, Game::MenuThemes::KEYS.size
    assert_empty Game::MenuThemes::KEYS & Game::CardBacks::HALL_OF_FAME_KEYS
    assert_not_includes Game::MenuThemes::KEYS, Game::MenuThemes::DEFAULT
  end

  test "a theme is held once its set is complete, in any season, once, and only by the player who completed it" do
    another_season = Catalog::Season.create!(status: :published, number: 2, published_at: Time.current)
    reach("rpg")
    reach("rpg", season: another_season)
    reach("horror", season: another_season)
    reach("cosy", tier: "bronze")
    reach("pirates", player: @other)

    assert_equal %w[horror rpg], Game::MenuThemes.held(@player).sort
    assert_equal %w[pirates], Game::MenuThemes.held(@other)
  end

  test "a complete set that is not a theme set of the catalogue gives no theme" do
    reach("pepites", kind: "hall_of_fame")
    reach("rpg", kind: "studio")
    reach("not-a-theme")

    assert_empty Game::MenuThemes.held(@player)
  end

  test "a player who chose nothing wears the default theme, whatever they hold" do
    reach("rpg")

    assert_nil Game::MenuThemes.active(@player)
    assert_nil Game::MenuThemes.active(@other)
  end

  test "a chosen held theme is the active one, in one query" do
    reach("rpg")
    choose("rpg")

    key = nil
    assert_queries_count(1) { key = Game::MenuThemes.active(@player) }
    assert_equal "rpg", key
  end

  test "a chosen theme held by another player only reads as the default" do
    reach("rpg", player: @other)
    choose("rpg")

    assert_nil Game::MenuThemes.active(@player)
  end

  test "a chosen theme whose set is no longer complete reads as the default, the choice kept" do
    set_id = reach("rpg")
    choose("rpg")
    Game::SetTier.where(set_id:).delete_all

    assert_nil Game::MenuThemes.active(@player)
    assert_equal "rpg", stored
  end

  test "a stored key outside the catalogue reads as the default" do
    reach("not-a-theme")
    choose("not-a-theme")

    assert_nil Game::MenuThemes.active(@player)
  end
end
