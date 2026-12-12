require "test_helper"
require "support/game_sets"
require_relative "../../catalog/test/support/season_records"

class Game::MenuThemesTest < ActiveSupport::TestCase
  include GameSets
  include SeasonRecords

  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def reach(key, tier: "complete", kind: "theme", season: catalog_seasons(:one), player: @player)
    set_id = insert_set([], { bronze: 1, complete: 5 }, kind:, key:, params: { kind => key }, season:)
    Game::SetTier.create!(player_id: player.id, set_id:, tier:, reached_by: "trade", reached_at: Time.current)
    set_id
  end

  def choose(key, player: @player) = player.update!(menu_theme: key)

  test "every theme set has a menu theme, a hall of fame set has none, and no theme is named as the default is" do
    assert_equal Game::CardBackCatalog::THEME_KEYS, Game::MenuThemes::KEYS
    assert_equal 43, Game::MenuThemes::KEYS.size
    assert_empty Game::MenuThemes::KEYS & Game::CardBackCatalog::HALL_OF_FAME_KEYS
    assert_not_includes Game::MenuThemes::KEYS, Game::MenuThemes::DEFAULT
  end

  test "a theme is held once its set is complete, in any season, once, and only by the player who completed it" do
    another_season = published_season!(number: 2)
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

  test "a chosen theme is the active one, read from the player with no query" do
    choose("rpg")

    key = nil
    assert_no_queries { key = Game::MenuThemes.active(@player) }
    assert_equal "rpg", key
  end

  test "a stored key outside the catalogue reads as the default" do
    choose("not-a-theme")

    assert_nil Game::MenuThemes.active(@player)
  end
end
