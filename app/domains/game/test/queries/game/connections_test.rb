require "test_helper"

class Game::ConnectionsTest < ActiveSupport::TestCase
  setup do
    @ada = accounts_players(:player)
    @sam = accounts_players(:moderator)
    @stranger = accounts_players(:administrator)
    @since = Time.utc(2026, 9, 1, 10, 0)
    low, high = [ @ada.id, @sam.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high, created_at: @since)
  end

  test "friends are connected in both directions, with their kind and the date of the friendship" do
    assert Game::Connections.connected?(@ada, @sam)
    assert Game::Connections.connected?(@sam, @ada)
    assert_equal :friend, Game::Connections.kind(@ada, @sam)
    assert_equal @since, Game::Connections.since(@sam, @ada)
  end

  test "since_by_id maps each friend to the date of the friendship" do
    assert_equal({ @sam.id => @since }, Game::Connections.since_by_id(@ada))
  end

  test "strangers are not connected" do
    assert_not Game::Connections.connected?(@ada, @stranger)
    assert_nil Game::Connections.kind(@ada, @stranger)
    assert_nil Game::Connections.since(@ada, @stranger)
  end

  test "a player is not connected to themselves or to nobody" do
    assert_not Game::Connections.connected?(@ada, @ada)
    assert_not Game::Connections.connected?(@ada, nil)
    assert_not Game::Connections.connected?(nil, @ada)
    assert_nil Game::Connections.since(nil, @ada)
  end

  test "among returns the connected ids in one query" do
    assert_queries_count(1) { assert_equal [ @sam.id ], Game::Connections.among(@ada, [ @sam.id, @stranger.id, @ada.id ]) }
    assert_empty Game::Connections.among(nil, [ @sam.id ])
  end

  test "ids_for filters by kind, and no squadmate exists yet" do
    assert_equal [ @sam.id ], Game::Connections.ids_for(@ada)
    assert_equal [ @sam.id ], Game::Connections.ids_for(@ada, kinds: [ :friend ])
    assert_empty Game::Connections.ids_for(@ada, kinds: [ :squadmate ])
  end

  test "scope is a relation of the connected player ids" do
    assert_equal [ @sam.id ], Accounts::PlayerDirectory.call.where(id: Game::Connections.scope(@ada)).ids
  end

  test "a squadmate counts as connected, and as both when also a friend" do
    ada_id = @ada.id
    squadmates = [ @sam.id, @stranger.id ]
    original = Game::Connections.method(:squadmate_ids)
    Game::Connections.define_singleton_method(:squadmate_ids) { |id| id == ada_id ? squadmates : [] }

    assert_equal :both, Game::Connections.kind(@ada, @sam)
    assert_equal :squadmate, Game::Connections.kind(@ada, @stranger)
    assert Game::Connections.connected?(@ada, @stranger)
    assert_equal squadmates.sort, Game::Connections.ids_for(@ada).sort
    assert_equal squadmates.sort, Game::Connections.ids_for(@ada, kinds: [ :squadmate ]).sort
  ensure
    Game::Connections.define_singleton_method(:squadmate_ids, original)
  end
end
