require "test_helper"
require_relative "../../support/service_grades"

class Game::WornTitleTest < ActiveSupport::TestCase
  include ServiceGrades

  setup do
    @member = accounts_players(:player)
    Game::ServiceGrade.create!(player_id: @member.id, service: "archives", grade: 3)
    Game::PlayerState.where(player_id: @member.id).update_all(worn_service: "archives")
  end

  test "an active member wears the post of their worn service" do
    claim_days(@member, 1)

    assert_equal Game::WornTitle::Post.new("archives", 3), Game::WornTitle.call(@member)
  end

  test "a member with no claim in 30 days shows no post, and keeps the grade" do
    claim_days(@member, 1, last: 31.days.ago.utc.to_date)

    assert_nil Game::WornTitle.call(@member)
    assert Game::ServiceGrade.exists?(player_id: @member.id)
  end

  test "a member with no grade row shows no post" do
    other = accounts_players(:moderator)
    claim_days(other, 1)
    claim_days(@member, 1)

    assert_equal [ @member.id ], Game::WornTitle.for_players([ @member, other ]).keys
  end
end
