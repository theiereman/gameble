require "test_helper"

# A member's promotion to grade 3 or more is announced in the feed; one to
# grade 2 in the member's bell alone; a retroactive grading announces nothing.
class Game::PromotionsTest < ActiveSupport::TestCase
  setup do
    @member = accounts_players(:player)
  end

  def store(grades) = grades.each { |service, grade| Game::ServiceGrade.create!(player_id: @member.id, service:, grade:) }

  def grade(grades, retroactive: false) = Game::GradeMember.new.call(player: @member, grades:, retroactive:).value!

  def promotions = Game::FeedEntry.where(kind: "promotion").pluck(:player_id, :service, :grade)

  def notices = Game::PromotionNotice.pluck(:player_id, :service, :grade)

  test "a promotion to grade 3 is a feed entry and no notice" do
    store({ "archives" => 2 })

    grade({ "archives" => 3 })

    assert_equal [ [ @member.id, "archives", 3 ] ], promotions
    assert_empty notices
  end

  test "a promotion to grade 2 is a notice and no feed entry" do
    grade({ "archives" => 2 })

    assert_equal [ [ @member.id, "archives", 2 ] ], notices
    assert_empty promotions
  end

  test "a jump from 1 to 4 is one feed entry at grade 4 and no notice" do
    grade({ "archives" => 4 })

    assert_equal [ [ @member.id, "archives", 4 ] ], promotions
    assert_empty notices
  end

  test "two services raised in one night give a notice and a feed entry" do
    grade({ "archives" => 2, "exchanges" => 3 })

    assert_equal [ [ @member.id, "archives", 2 ] ], notices
    assert_equal [ [ @member.id, "exchanges", 3 ] ], promotions
  end

  test "a retroactive grading stores the grades and announces nothing" do
    grade({ "archives" => 2, "exchanges" => 4 }, retroactive: true)

    assert_equal({ "archives" => 2, "exchanges" => 4 }, Game::ServiceGrade.where(player_id: @member.id).pluck(:service, :grade).to_h)
    assert_empty promotions
    assert_empty notices
  end

  test "a released account loses its promotion notices and entries" do
    grade({ "archives" => 2, "exchanges" => 3 })

    Game::ReleasePlayer.new.call(player: @member).value!

    assert_empty notices
    assert_empty promotions
  end
end
