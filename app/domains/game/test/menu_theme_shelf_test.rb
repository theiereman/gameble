require "test_helper"
require "support/game_sets"
require_relative "../../catalog/test/support/season_records"

class Game::MenuThemeShelfTest < ActiveSupport::TestCase
  include GameSets
  include SeasonRecords

  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def shelf = Game::MenuThemeShelf.call(@player)
  def row(key) = shelf.find { it.key == key }
  def states = shelf.to_h { [ it.key, it.state ] }

  def complete(key, player: @player, season: catalog_seasons(:one))
    set_id = insert_set([], { bronze: 1, complete: 5 }, key:, season:)
    Game::SetTier.create!(player_id: player.id, set_id:, tier: "complete", reached_by: "trade", reached_at: Time.current)
  end

  def choose(key) = Game::ChooseMenuTheme.new.call(player: @player, theme: key).value!

  test "the default theme comes first, then the 43 themes in the back catalogue's order" do
    assert_equal [ "default", *Game::CardBackCatalog::THEME_KEYS ], shelf.map(&:key)
    assert_equal 44, shelf.size
  end

  test "a new account has the default theme active and every other theme locked" do
    assert_equal :active, states["default"]
    assert_equal [ :locked ], states.except("default").values.uniq
    assert_predicate row("default"), :default?
    assert_nil row("default").progress
  end

  test "a theme whose set is complete is unlocked, for the player who completed it only" do
    complete("rpg")
    complete("horror", player: @other)

    assert_equal [ :unlocked, :locked ], states.values_at("rpg", "horror")
    assert_equal :active, states["default"]
  end

  test "a chosen theme is the active one and the default theme is then unlocked" do
    complete("rpg")
    choose("rpg")

    assert_equal [ :active, :unlocked ], states.values_at("rpg", "default")
    assert_predicate row("rpg"), :active?
    assert_equal 1, shelf.count(&:active?)
  end

  test "a locked theme counts the cards held in its set of the published season" do
    members = [ catalog_card_seasons(:common_card_one).id, catalog_card_seasons(:rare_card_one).id, *unheld_cards(2) ]
    insert_set(members, { bronze: 1, silver: 2, complete: 4 }, key: "rpg")
    Game::Holding.create!(player_id: @player.id, card_season_id: members.first, quantity: 1)

    progress = row("rpg").progress

    assert_predicate row("rpg"), :locked?
    assert_equal [ 1, 4 ], [ progress.held, progress.total ]
  end

  test "handed every set's progress, the shelf is the one it reads alone" do
    members = [ catalog_card_seasons(:common_card_one).id, *unheld_cards(3) ]
    insert_set(members, { bronze: 1, complete: 4 }, key: "rpg")
    complete("horror")
    Game::Holding.create!(player_id: @player.id, card_season_id: members.first, quantity: 1)

    assert_equal shelf, Game::MenuThemeShelf.call(@player, progress: Game::SetBackProgress.call(@player))
  end

  test "a locked theme whose set is not in the published season has no progress" do
    insert_set([], { complete: 4 }, key: "horror", season: draft_season!(number: 2))

    assert_nil row("horror").progress
    assert_nil row("rpg").progress
  end

  test "an unlocked theme reads no progress" do
    members = [ catalog_card_seasons(:common_card_one).id, *unheld_cards(1) ]
    set_id = insert_set(members, { complete: 2 }, key: "rpg")
    Game::SetTier.create!(player_id: @player.id, set_id:, tier: "complete", reached_by: "trade", reached_at: Time.current)

    assert_equal :unlocked, row("rpg").state
    assert_nil row("rpg").progress
  end
end
