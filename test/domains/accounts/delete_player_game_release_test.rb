require "test_helper"
require_relative "../../support/game_packs"
require_relative "../../support/game_trades"
require_relative "../../support/custom_sets"
require_relative "../../support/feed_reactions"
require_relative "../../support/player_deletions"
require_relative "../../../app/domains/game/test/support/holdings"
require_relative "../../../app/domains/game/test/support/capacity_slots"
require_relative "../../../app/domains/game/test/support/player_footprint"
require_relative "../../../app/domains/game/test/support/cosmetics"
require_relative "../../../app/domains/game/test/support/set_tiers"
require_relative "../../../app/domains/game/test/support/feed_entries"
require_relative "../../../app/domains/game/test/support/discoveries"
require_relative "../../../app/domains/game/test/support/weekly_goals"
require_relative "../../../app/domains/game/test/support/game_internals"
require_relative "../../../app/domains/game/test/support/service_grades"
require_relative "../../../app/domains/game/test/support/mission_records"
require_relative "../../../app/domains/accounts/test/support/player_records"

# What Accounts::DeletePlayer has Game release (Game::Handlers::PlayerDeleted, Game::ReleasePlayer).
class Accounts::DeletePlayerGameReleaseTest < ActiveSupport::TestCase
  include GamePacks
  include GameTrades
  include CustomSets
  include FeedReactions
  include PlayerDeletions
  include Holdings
  include CapacitySlots
  include PlayerFootprint
  include Cosmetics
  include SetTiers
  include FeedEntries
  include Discoveries
  include WeeklyGoals
  include GameInternals
  include PlayerRecords
  include ServiceGrades
  include MissionRecords

  # A player with a bank, an opened pack (holdings, feed entries, a weekly
  # contribution), a card of it in their showcase, a daily bonus claim and
  # a friend code.
  def play(player)
    Game::FillBank.new.call(player:).value!
    Game::OpenPack.new.call(player:).value!
    Game::AddToShowcase.new.call(player:, card_season_id: held_card_season_id(player)).value!
    Game::CollectDailyBonus.new.call(player:)
    Game::CreateFriendCode.new.call(player:).value!
    see_personal_message(player)
  end

  def see_personal_message(player)
    mechanism = Game::PersonalTemplates.library(:new_player, :direction, locale: :fr).keys.first
    Game::RecordPersonalMessageSeen.new.call(player:, situation: :new_player, register: :direction, mechanism:).value!
  end

  test "the reactions a player made go with the account, and so do those on their entries; others' stay" do
    own_entry = feed_entry_of(@player)
    other_entry = feed_entry_of(@other)
    react(@player, other_entry, "heart")
    react(@other, own_entry, "wow")
    stranger = accounts_players(:administrator)
    react(stranger, other_entry, "gg")

    assert delete_account.success?

    assert_equal [ [ stranger.id, "gg" ] ], reactions_made
    assert_not feed_entry_exists?(own_entry.id)
  end

  test "what the player held is released, goal rewards, finished missions, achievements and the state row included; the weekly contribution stays; another player is untouched" do
    play(@player)
    play(@other)
    [ @player, @other ].each { grant_achievements!(it) }
    [ @player, @other ].each { unlock_card_back!(it, "aurore") }
    [ @player, @other ].each { choose_avatar!(it, "aurore") }
    Game::CreatePlayerState.new.call(player: @player).value!
    Game::CreatePlayerState.new.call(player: @other).value!
    week = contributed_week_of(@player)
    weekly_goal!(week_start: week, total: 1, target: 1)
    [ @player, @other ].each { |player| Game::GrantGoalReward.new.call(player:, week_start: week).value! }
    [ @player, @other ].each { |player| mission_completion!(player, "capsules", pack: create_pack(player, kind: :daily_mission)) }
    before = game_rows(@other)
    assert game_rows(@player).values.all?(&:positive?), game_rows(@player).inspect

    assert delete_account.success?

    assert_equal({ packs: 0, holdings: 0, showcase: 0, feed: 0, claims: 0, codes: 0, missions: 0, rewards: 0, achievements: 0, card_backs: 0, avatar_choices: 0, personal_messages: 0, states: 0 }, game_rows(@player))
    assert weekly_contributor?(@player)
    assert_equal before, game_rows(@other)
  end

  test "the player's custom sets and the Steam library set are erased with their games; another player's stay" do
    mine = create_custom_set(@player)
    library = create_library_set(@player, card_ids: fixture_card_ids)
    theirs = create_custom_set(@other)

    assert delete_account.success?

    assert_not custom_set_of?(@player)
    assert_equal 0, custom_set_game_count([ mine.id, library.id ])
    assert_equal 3, custom_set_game_count(theirs.id)
  end

  test "the player's decks are erased with their cards, the copies they blocked and the bought slots; another player's stay" do
    portal = catalog_card_seasons(:portal_one)
    [ @player, @other ].each do |player|
      deck = Game::Deck.create!(player_id: player.id, name: "Vieux briscards")
      Game::DeckCard.insert_all!([ { deck_id: deck.id, card_season_id: portal.id, card_id: portal.card_id, slot: 1 } ])
      hold(player, portal.id, reserved: 1)
      own_slots(player, kind: "deck", bought: 1)
    end

    assert delete_account.success?

    assert_not Game::Deck.exists?(player_id: @player.id)
    assert_not held_card_season_id(@player)
    assert_not capacity_slot?(@player)
    assert capacity_slot?(@other)
    assert_equal 1, Game::DeckCard.where(deck_id: Game::Deck.where(player_id: @other.id).select(:id)).count
  end

  test "the trades naming the player on either side leave the feed; a trade between others stays" do
    third = accounts_players(:administrator)
    portal = catalog_card_seasons(:portal_one).id
    rare = catalog_card_seasons(:rare_card_one).id
    conclude_trade(@player, @other, offer: { portal => 1 }, request: { rare => 1 })
    conclude_trade(@other, @player, offer: { portal => 1 }, request: { rare => 1 })
    kept = conclude_trade(@other, third, offer: { portal => 1 }, request: { rare => 1 })

    assert delete_account.success?

    assert_equal [ kept.id ], feed_trade_ids
  end

  test "set tiers are deleted; first discoveries stay, their pack forgotten, so the card is not discovered again" do
    common = fixture_tier_ids[0]
    forget_discoveries!(common)
    create_pack(@player, cards: [ common ] * 5)
    Game::OpenPack.new.call(player: @player).value!
    create_pack(@player, cards: [ catalog_card_seasons(:portal_one).id ] * 5)
    Game::OpenPack.new.call(player: @player).value!
    create_pack(@other, cards: [ catalog_card_seasons(:portal_one).id ] * 5)
    Game::OpenPack.new.call(player: @other).value!
    assert set_tier_reached?(@player)

    assert delete_account.success?

    assert_equal [ [ @player.id, nil ] ], discoveries_of(common)
    assert_not set_tier_reached?(@player)
    assert set_tier_reached?(@other)
    create_pack(@other, cards: [ common ] * 5)
    Game::OpenPack.new.call(player: @other).value!
    assert_empty game_events(@other, Game::CardDiscovered)
  end

  test "the Steam id signs up again as a new player, with a new bank" do
    steam_id = @player.steam_id
    play(@player)
    delete_account

    result = Accounts::SignIn.new.call(steam_id:)

    assert result.success?
    newcomer = result.value!
    assert_not_equal @player.id, newcomer.id
    assert_equal steam_id, newcomer.steam_id
    assert_not newcomer.deleted?
    assert_equal bank_size, pack_count(newcomer)
    assert_equal 0, pack_count(@player)
  end

  test "jobs walking the players skip a deleted one, banned included or not, and the backfills do not count it" do
    Game::CreateFriendCode.new.call(player: @player).value!
    Game::CreatePlayerState.new.call(player: @player).value!
    without_code = players_without_a_friend_code
    without_row = players_without_a_state_row

    delete_account

    [ false, true ].each do |include_banned|
      ids = []
      Accounts::PlayersInBatches.call(include_banned:) { |players| ids.concat(players.map(&:id)) }
      assert_not_includes ids, @player.id
      assert_includes ids, @other.id
    end
    assert_equal without_code, players_without_a_friend_code
    assert_equal without_row, players_without_a_state_row
  end

  test "every bank operation refuses a deleted player" do
    delete_account

    [ Game::OpenPack, Game::CollectDailyBonus, Game::FillBank, Game::HealBank ].each do |operation|
      assert_equal Dry::Monads::Failure(:player_required), operation.new.call(player: @player), operation.name
    end
    assert_equal Dry::Monads::Failure(:player_required), Game::GrantGoalReward.new.call(player: @player, week_start: Date.current.beginning_of_week)
    assert_equal 0, pack_count(@player)
  end

  test "Game releases only a saved player" do
    assert_equal Dry::Monads::Failure(:player_required), Game::ReleasePlayer.new.call(player: nil)
    assert_equal Dry::Monads::Failure(:player_required), Game::ReleasePlayer.new.call(player: unsaved_player)
  end

  test "the weeks a player was named first pioneer are kept without them; another player's are untouched" do
    weekly_pioneer!(@player, Date.new(2026, 11, 2))
    weekly_pioneer!(@other, Date.new(2026, 11, 9))

    assert delete_account.success?

    assert_equal [ [ Date.new(2026, 11, 2), nil ], [ Date.new(2026, 11, 9), @other.id ] ], weekly_pioneers
  end

  test "the account's service grades, standings and weekly snapshots go with it" do
    [ @player, @other ].each do |player|
      give_grade!(player, "archives", 2)
      standing!(player, "archives", figure: 3, percentile: 50)
      service_snapshot!(player, "archives", week_start: Date.new(2026, 11, 30), figure: 3, percentile: 50)
    end

    assert delete_account.success?

    assert_equal [ 0, 0, 0 ], service_records_of(@player)
    assert_equal [ 1, 1, 1 ], service_records_of(@other)
  end

  test "the account's seats become vacant, their rows kept, and its seat notices go; another holder keeps theirs" do
    seat!("archives", 2, @player)
    seat!("bourse", 2, @other)
    seat_notice!(@player, 2)
    seat_notice!(@other, 2)

    assert delete_account.success?

    assert_equal({ "archives" => nil, "bourse" => @other.id }, seat_holders)
    assert_equal [ @other.id ], seat_notice_player_ids
  end
end
