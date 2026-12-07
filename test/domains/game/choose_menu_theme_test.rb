require "test_helper"
require_relative "../../support/game_packs"
require_relative "../../support/game_sets"

class Game::ChooseMenuThemeTest < ActiveSupport::TestCase
  include GamePacks
  include GameSets

  setup do
    @player = accounts_players(:player)
    complete("rpg")
  end

  def complete(key, player: @player)
    set_id = insert_set([], { complete: 5 }, key:)
    Game::SetTier.create!(player_id: player.id, set_id:, tier: "complete", reached_by: "trade", reached_at: Time.current)
  end

  def choose(theme, player: @player) = Game::ChooseMenuTheme.new.call(player:, theme:)

  def stored = Game::PlayerState.where(player_id: @player.id).pick(:active_menu_theme)

  def events = game_events(@player, Game::MenuThemeChosen)

  test "a held theme is stored, becomes the active one and is published once, with no feed entry" do
    result = nil

    assert_no_difference -> { Game::FeedEntry.count } do
      result = choose("rpg")
    end

    assert_equal "rpg", result.value!
    assert_equal "rpg", stored
    assert_equal "rpg", Game::MenuThemes.active(@player)
    assert_equal [ { player_id: @player.id, theme: "rpg" } ], events.map(&:data)
  end

  test "an empty choice returns to the default theme and is published" do
    choose("rpg")

    [ "", nil ].each { assert_nil choose(it).value! }

    assert_nil stored
    assert_nil Game::MenuThemes.active(@player)
    assert_equal [ "rpg", nil, nil ], events.map { it.data[:theme] }
  end

  test "a theme whose set is not complete is refused and writes nothing" do
    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      assert_equal :theme_locked, choose("horror").failure
    end

    assert_nil stored
  end

  test "another player's complete set does not unlock the theme" do
    complete("horror", player: accounts_players(:moderator))

    assert_equal :theme_locked, choose("horror").failure
    assert_nil stored
  end

  test "a key outside the catalogue is refused and writes nothing" do
    assert_no_difference -> { Rails.configuration.event_store.read.count } do
      %w[not-a-theme set-theme-rpg default intouchables].each { assert_equal :unknown_theme, choose(it).failure, it }
    end

    assert_nil stored
  end

  test "a refused choice leaves the active theme as it was" do
    choose("rpg")

    choose("horror")
    choose("not-a-theme")

    assert_equal "rpg", stored
  end

  test "a banned player cannot choose a theme" do
    @player.update!(banned_at: Time.current)

    assert_equal :player_required, choose("rpg").failure
  end

  test "both refusals have a message in each locale" do
    %i[en fr].each do |locale|
      I18n.with_locale(locale) do
        %i[theme_locked unknown_theme].each { assert_not_includes Game::ChooseMenuTheme.failure_message(it), "translation missing" }
      end
    end
  end
end
