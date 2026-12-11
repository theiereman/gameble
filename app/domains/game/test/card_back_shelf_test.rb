require "test_helper"
require "support/game_sets"
require_relative "../../catalog/test/support/season_records"

class Game::CardBackShelfTest < ActiveSupport::TestCase
  include GameSets
  include SeasonRecords

  setup do
    @player = accounts_players(:player)
  end

  def shelf = Game::CardBackShelf.call(@player)
  def row(key) = shelf.find { it.key == key }
  def states = shelf.to_h { [ it.key, it.state ] }

  test "a new account has Standard active, the other base backs unlocked and every other back locked" do
    assert_equal Game::CardBackCatalog::KEYS - [ "duelliste" ], shelf.map(&:key)
    assert_equal :active, states["standard"]
    assert_equal [ :unlocked ], states.slice("emeraude", "amethyste", "rubis", "argent").values.uniq
    assert_equal [ :locked ], states.except(*Game::CardBackCatalog::BASE_KEYS).values.uniq
  end

  test "the shelf leaves out the back a withheld duel achievement unlocks" do
    assert_not_includes shelf.map(&:key), "duelliste"
  end

  test "an unlocked back is offered and the chosen one is active" do
    Game::CardBackUnlock.record(@player.id, "set-theme-rpg", Time.current)

    assert_equal :unlocked, states["set-theme-rpg"]

    Game::ChooseCardBack.new.call(player: @player, back: "set-theme-rpg").value!

    assert_equal [ :active, :unlocked ], states.values_at("set-theme-rpg", "standard")
  end

  test "each row carries the unlock of the catalogue" do
    rpg = row("set-theme-rpg")

    assert_equal [ :set_tier, [ "theme", "rpg" ] ], [ rpg.unlock.kind, rpg.unlock.target ]
    assert_predicate rpg, :locked?
  end

  test "each back sits in its group, the groups in their order and the catalogue's order kept inside each" do
    groups = shelf.group_by(&:group)

    assert_equal Game::CardBackShelf::GROUPS, groups.keys.sort_by { Game::CardBackShelf::GROUPS.index(it) }
    assert_equal %w[standard emeraude amethyste rubis argent], groups[:base].map(&:key)
    assert_equal %w[centurion etoile-dor aurore trefle-fane assidu siege-social contrat], groups[:achievement].map(&:key)
    assert_equal Game::CardBackCatalog::THEME_KEYS.map { "set-theme-#{it}" }, groups[:theme].map(&:key)
    assert_equal Game::CardBackCatalog::HALL_OF_FAME_KEYS.map { "set-hall_of_fame-#{it}" }, groups[:hall_of_fame].map(&:key)
  end

  test "an unlocked back carries the time it was unlocked, Standard none" do
    unlocked_at = Time.zone.local(2026, 10, 24, 18, 30)
    Game::CardBackUnlock.record(@player.id, "centurion", unlocked_at)

    assert_equal unlocked_at, row("centurion").unlocked_at
    assert_nil row("standard").unlocked_at
  end

  test "an earned set back carries every season it was earned in and the back tier of the latest" do
    later = published_season!(number: 2)
    first = insert_set([], { novice: 1, apprentice: 2, adept: 3, complete: 5 }, key: "roguelike", season: catalog_seasons(:one))
    second = insert_set([], { novice: 1, adept: 2, expert: 3, complete: 5 }, key: "roguelike", season: later)
    { first => "adept", second => "expert" }.each do |set_id, tier|
      Game::SetTier.create!(player_id: @player.id, set_id:, tier:, reached_by: "trade", reached_at: Time.current)
    end
    Game::CardBackUnlock.record(@player.id, "set-theme-roguelike", Time.current)

    roguelike = row("set-theme-roguelike")

    assert_equal [ [ 1, 2 ], "expert" ], [ roguelike.seasons, roguelike.tier ]
    assert_nil roguelike.progress
  end

  test "a locked set back counts the cards held in the published season against its back tier" do
    members = [ catalog_card_seasons(:common_card_one).id, catalog_card_seasons(:rare_card_one).id, *unheld_cards(2) ]
    insert_set(members, { bronze: 1, silver: 2, complete: 4 }, key: "horror")
    Game::Holding.create!(player_id: @player.id, card_season_id: members.first, quantity: 1)

    progress = row("set-theme-horror").progress

    assert_equal [ 1, 4, 2, 1 ], [ progress.held, progress.total, progress.required, progress.missing ]
  end

  test "handed every set's progress, the shelf is the one it reads alone" do
    members = [ catalog_card_seasons(:common_card_one).id, *unheld_cards(3) ]
    insert_set(members, { bronze: 1, silver: 2, complete: 4 }, key: "horror")
    insert_set(members, { bronze: 1, complete: 4 }, key: "rpg")
    Game::Holding.create!(player_id: @player.id, card_season_id: members.first, quantity: 1)
    Game::CardBackUnlock.record(@player.id, "set-theme-rpg", Time.current)

    assert_includes Game::SetBackProgress.call(@player).keys, "set-theme-rpg"
    assert_nil row("set-theme-rpg").progress
    assert_equal shelf, Game::CardBackShelf.call(@player, progress: Game::SetBackProgress.call(@player))
  end

  test "a locked set back whose set is not in the published season has no progress" do
    insert_set([], { complete: 4 }, key: "horror", season: draft_season!(number: 2))

    assert_nil row("set-theme-horror").progress
    assert_nil row("set-theme-rpg").progress
  end
end
