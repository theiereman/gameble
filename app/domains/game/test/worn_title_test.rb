require "test_helper"
require_relative "support/service_grades"
require_relative "../../catalog/test/support/season_records"

class Game::WornTitleTest < ActiveSupport::TestCase
  include ServiceGrades
  include SeasonRecords

  setup do
    @member = accounts_players(:player)
    Game::ServiceGrade.create!(player_id: @member.id, service: "archives", grade: 3)
    Game::PlayerState.where(player_id: @member.id).update_all(worn_service: "archives")
  end

  test "an active member wears the post of their worn service" do
    claim_bonus_days(@member, 1)

    assert_equal Game::WornTitle::Post.new("archives", 3), Game::WornTitle.call(@member)
  end

  test "a member with no claim in 30 days shows no post, and keeps the grade" do
    claim_bonus_days(@member, 1, last: 31.days.ago.utc.to_date)

    assert_nil Game::WornTitle.call(@member)
    assert Game::ServiceGrade.exists?(player_id: @member.id)
  end

  test "a member is dormant when a grade is stored for them, whether or not they are active" do
    assert Game::WornTitle.dormant?(@member)
    assert_not Game::WornTitle.dormant?(accounts_players(:moderator))
  end

  test "a member with no grade row shows no post" do
    other = accounts_players(:moderator)
    claim_bonus_days(other, 1)
    claim_bonus_days(@member, 1)

    assert_equal [ @member.id ], Game::WornTitle.for_players([ @member, other ]).keys
  end

  def display(player, value) = Game::PlayerState.where(player_id: player.id).update_all(title_display: value)

  test "a member who chose no title wears none, and still holds their post" do
    claim_bonus_days(@member, 1)
    display(@member, "none")

    assert_nil Game::WornTitle.call(@member)
    assert_equal Game::WornTitle::Post.new("archives", 3), Game::WornTitle.post(@member)
  end

  test "a staff member who chose the staff title wears it, even with no claim in 30 days" do
    moderator = accounts_players(:moderator)
    display(moderator, "staff")

    assert_equal Game::WornTitle::Staff.new("moderator"), Game::WornTitle.call(moderator)
    assert_nil Game::WornTitle.post(moderator)
  end

  test "a staff member with an active post who chose the staff title wears the staff title, and still holds the post" do
    moderator = accounts_players(:moderator)
    claim_bonus_days(moderator, 1)
    Game::ServiceGrade.create!(player_id: moderator.id, service: "exchanges", grade: 4)
    Game::PlayerState.where(player_id: moderator.id).update_all(worn_service: "exchanges")
    display(moderator, "staff")

    assert_equal Game::WornTitle::Staff.new("moderator"), Game::WornTitle.call(moderator)
    assert_equal Game::WornTitle::Post.new("exchanges", 4), Game::WornTitle.post(moderator)
  end

  test "a banned staff member who chose the staff title no longer wears it" do
    moderator = accounts_players(:moderator)
    display(moderator, "staff")
    moderator.update!(banned_at: Time.current)

    assert_nil Game::WornTitle.call(moderator)
  end

  test "a former staff member who chose the staff title falls back to their post" do
    claim_bonus_days(@member, 1)
    display(@member, "staff")

    assert_equal Game::WornTitle::Post.new("archives", 3), Game::WornTitle.call(@member)
  end

  test "a player with no state row wears nothing" do
    Game::PlayerState.where(player_id: @member.id).delete_all

    assert_nil Game::WornTitle.call(@member)
    assert_nil Game::WornTitle.post(@member)
  end

  def seat(player, service, season_number: 1)
    Game::ServiceSeat.create!(service:, season_number:, player_id: player.id)
  end

  test "a holder of a current seat wears the seat in place of their post, and their post choice is the seat" do
    claim_bonus_days(@member, 1)
    seat(@member, "strategy")
    seat(@member, "bourse")

    assert_equal Game::WornTitle::Seat.new("bourse"), Game::WornTitle.call(@member)
    assert_equal Game::WornTitle::Seat.new("bourse"), Game::WornTitle.post(@member)
  end

  test "the seats of the latest awarded season are worn: a new season not yet awarded keeps the previous holder's seat until its seats are written" do
    claim_bonus_days(@member, 1)
    seat(@member, "archives")
    published_season!(number: 2)

    assert_equal Game::WornTitle::Seat.new("archives"), Game::WornTitle.call(@member)

    Game::ServiceSeat.create!(service: "archives", season_number: 2)

    assert_equal Game::WornTitle::Post.new("archives", 3), Game::WornTitle.call(@member)
  end

  test "a holder who chose no title wears none, a staff holder who chose the staff title wears it, an inactive holder wears nothing" do
    moderator = accounts_players(:moderator)
    claim_bonus_days(moderator, 1)
    seat(moderator, "exchanges")
    seat(@member, "archives")
    display(moderator, "staff")
    claim_bonus_days(@member, 1, last: 31.days.ago.utc.to_date)

    assert_equal Game::WornTitle::Staff.new("moderator"), Game::WornTitle.call(moderator)
    assert_nil Game::WornTitle.call(@member)

    display(moderator, "none")

    assert_nil Game::WornTitle.call(moderator)
    assert_equal Game::WornTitle::Seat.new("exchanges"), Game::WornTitle.post(moderator)
  end

  test "the titles of several players come from one query" do
    claim_bonus_days(@member, 1)
    administrator = accounts_players(:administrator)
    moderator = accounts_players(:moderator)
    display(administrator, "staff")
    claim_bonus_days(moderator, 1)
    seat(moderator, "exploration")
    queries = 0
    count = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }

    titles = ActiveSupport::Notifications.subscribed(count, "sql.active_record") do
      Game::WornTitle.for_players([ @member, administrator, moderator ])
    end

    assert_equal 1, queries
    assert_equal({ @member.id => Game::WornTitle::Post.new("archives", 3), administrator.id => Game::WornTitle::Staff.new("administrator"),
      moderator.id => Game::WornTitle::Seat.new("exploration") }, titles)
  end
end
