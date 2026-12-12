require "test_helper"
require_relative "../../../../test/support/active_titles"
require_relative "../../catalog/test/support/season_records"
require_relative "../../accounts/test/support/player_records"

class Game::ServiceStarTest < ActiveSupport::TestCase
  include ActiveTitles
  include SeasonRecords
  include PlayerRecords

  setup do
    @member = accounts_players(:player)
    @viewer = accounts_players(:administrator)
    @stranger = create_player(steam_id: "76561197960287990")
  end

  def stand(player, figures_and_percentiles)
    Game::ServiceStanding.insert_all!(figures_and_percentiles.map { |service, (figure, percentile)| { player_id: player.id, service:, figure:, percentile: } })
  end

  def befriend(player, other)
    low, high = [ player.id, other.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  test "a public member's star reads the worn post, a row per service with its grade, figure and percentile" do
    wear_post(@member, grade: 3)
    Game::ServiceGrade.insert_all!([ { player_id: @member.id, service: "exchanges", grade: 2 } ])
    stand(@member, Game::Services::KEYS.index_with { [ 4, 10 ] }.merge("archives" => [ 7, 75 ]))

    star = Game::ServiceStar.for(@member, @stranger)

    assert_equal Game::WornTitle::Post.new("archives", 3), star.title
    assert_equal "archives", star.worn_service
    assert star.measured?
    assert_equal Game::Services::KEYS, star.rows.map(&:service)
    assert_equal Game::ServiceStar::Row.new("archives", 3, 7, 75, nil), star.rows.first
    assert_equal Game::ServiceStar::Row.new("exchanges", 2, 4, 10, nil), star.rows[2]
    assert_equal Game::ServiceStar::Row.new("bourse", nil, 4, 10, nil), star.rows[1]
  end

  test "a seat of the latest published season shows on its service's row and the seat's branch is the worn one" do
    wear_post(@member, grade: 3)
    stand(@member, Game::Services::KEYS.index_with { [ 4, 10 ] })
    Game::ServiceSeat.create!(service: "strategy", season_number: 1, player_id: @member.id)

    star = Game::ServiceStar.for(@member, @stranger)

    assert_equal Game::WornTitle::Seat.new("strategy"), star.title
    assert_equal "strategy", star.worn_service
    assert_equal [ nil, nil, nil, nil, 1 ], star.rows.map(&:seat_season)
  end

  test "a seat of an earlier season is no longer shown once the next season is awarded, and stays while it is not" do
    wear_post(@member, grade: 3)
    Game::ServiceSeat.create!(service: "strategy", season_number: 1, player_id: @member.id)
    published_season!(number: 2)

    assert_equal [ nil, nil, nil, nil, 1 ], Game::ServiceStar.for(@member, @stranger).rows.map(&:seat_season)

    Game::ServiceSeat.create!(service: "strategy", season_number: 2)

    assert_equal [ nil ], Game::ServiceStar.for(@member, @stranger).rows.map(&:seat_season).uniq
  end

  test "the stored worn service is carried apart from the title shown" do
    wear_post(@member, grade: 3)
    stand(@member, Game::Services::KEYS.index_with { [ 4, 10 ] })
    Game::PlayerState.where(player_id: @member.id).update_all(title_display: "none")

    star = Game::ServiceStar.for(@member, @member)

    assert_nil star.title
    assert_nil star.worn_service
    assert_equal "archives", star.post_service
  end

  test "a member never measured has rows without figures and is not measured" do
    star = Game::ServiceStar.for(@member, nil)

    assert_nil star.title
    assert_nil star.worn_service
    assert_not star.measured?
    assert_equal [ nil ], star.rows.map(&:percentile).uniq
  end

  test "a moderator wearing the staff title has no worn service" do
    moderator = accounts_players(:moderator)
    Game::ChooseTitleDisplay.new.call(player: moderator, display: "staff").value!

    star = Game::ServiceStar.for(moderator, @stranger)

    assert_equal Game::WornTitle::Staff.new("moderator"), star.title
    assert_nil star.worn_service
  end

  test "the star follows the profile's visibility" do
    @member.update!(visibility: "private")
    assert_nil Game::ServiceStar.for(@member, @stranger)
    assert Game::ServiceStar.for(@member, @member)
    assert Game::ServiceStar.for(@member, @viewer), "staff see every profile"

    @member.update!(visibility: "friends_only")
    assert_nil Game::ServiceStar.for(@member, @stranger)
    assert_nil Game::ServiceStar.for(@member, nil)
    befriend(@member, @stranger)
    assert Game::ServiceStar.for(@member, @stranger)

    assert_nil Game::ServiceStar.for(accounts_players(:banned), @stranger)
    assert_nil Game::ServiceStar.for(nil, @stranger)
  end
end
