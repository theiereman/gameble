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

  test "ids_for filters by kind" do
    assert_equal [ @sam.id ], Game::Connections.ids_for(@ada)
    assert_equal [ @sam.id ], Game::Connections.ids_for(@ada, kinds: [ :friend ])
    assert_empty Game::Connections.ids_for(@ada, kinds: [ :squadmate ])
  end

  test "scope is a relation of the connected player ids" do
    assert_equal [ @sam.id ], Accounts::PlayerDirectory.call.where(id: Game::Connections.scope(@ada)).ids
  end

  test "a squadmate counts as connected, and as both when also a friend" do
    seat(@ada, @sam, @stranger)

    assert_equal :both, Game::Connections.kind(@ada, @sam)
    assert_equal :squadmate, Game::Connections.kind(@ada, @stranger)
    assert_equal :squadmate, Game::Connections.kind(@stranger, @ada)
    assert Game::Connections.connected?(@ada, @stranger)
    assert_equal [ @sam.id, @stranger.id ].sort, Game::Connections.ids_for(@ada).sort
    assert_equal [ @sam.id, @stranger.id ].sort, Game::Connections.ids_for(@ada, kinds: [ :squadmate ]).sort
    assert_equal [ @sam.id ], Game::Connections.ids_for(@ada, kinds: [ :friend ])
  end

  test "among answers friends and squadmates in one query" do
    seat(@ada, @stranger)

    assert_queries_count(1) { assert_equal [ @sam.id, @stranger.id ].sort, Game::Connections.among(@ada, [ @sam.id, @stranger.id, @ada.id ]).sort }
  end

  test "players of different squads are not connected" do
    seat(@ada, @stranger)
    other = Game::Squad.create!(name: "Duo", name_key: "duo", leader_id: @sam.id, **Game::Squads::Crest.columns)
    Game::SquadMember.create!(squad: other, player_id: @sam.id, joined_at: Time.current)

    assert_not Game::Connections.connected?(@stranger, @sam)
  end

  test "a player who left is no longer a squadmate" do
    seat(@ada, @stranger)
    Game::SquadMember.where(player_id: @stranger.id).delete_all

    assert_not Game::Connections.connected?(@ada, @stranger)
  end

  test "scope, since and since_by_id include squadmates, dated by the later joining" do
    seat(@ada, @stranger, joined_at: [ Time.utc(2026, 10, 1), Time.utc(2026, 11, 1) ])

    assert_equal [ @sam.id, @stranger.id ].sort, Accounts::PlayerDirectory.call.where(id: Game::Connections.scope(@ada)).ids.sort
    assert_equal Time.utc(2026, 11, 1), Game::Connections.since(@ada, @stranger)
    assert_equal Time.utc(2026, 11, 1), Game::Connections.since(@stranger, @ada)
    assert_equal({ @sam.id => @since, @stranger.id => Time.utc(2026, 11, 1) }, Game::Connections.since_by_id(@ada))
  end

  test "a player who is both a friend and a squadmate is dated by the friendship" do
    seat(@ada, @sam, joined_at: [ Time.utc(2026, 10, 1), Time.utc(2026, 11, 1) ])

    assert_equal @since, Game::Connections.since(@ada, @sam)
    assert_equal({ @sam.id => @since }, Game::Connections.since_by_id(@ada))
  end

  private

  def seat(*players, joined_at: [])
    squad = Game::Squad.create!(name: "Trio", name_key: "trio", leader_id: players.first.id, **Game::Squads::Crest.columns)
    players.each_with_index { |player, index| Game::SquadMember.create!(squad:, player_id: player.id, joined_at: joined_at[index] || Time.current) }
  end
end
