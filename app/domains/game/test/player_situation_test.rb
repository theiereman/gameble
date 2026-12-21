require "test_helper"

class Game::PlayerSituationTest < ActiveSupport::TestCase
  QUIET = {
    capsules_this_week: 10, capsules_last_week: 10, index: 100, rank: 5, ranked_count: 10, unlucky_weeks_in_a_row: 0,
    daily_bonus_streak: 0, broken_streak: nil, broken_streak_ended_days_ago: nil, days_since_last_seen: 0, account_age_days: 100,
    very_rare_card: nil, days_into_week: 3
  }.freeze

  def facts(**overrides) = Game::PlayerWeekFacts::Facts.new(**QUIET, **overrides)

  def situation(**overrides) = Game::PlayerSituation.call(facts(**overrides))

  def assert_situation(expected, inside, outside)
    assert_equal expected, situation(**inside), "inside"
    assert_nil situation(**outside), "outside"
  end

  test "nothing applies to a quiet week, and nil facts give nil" do
    assert_nil situation
    assert_nil Game::PlayerSituation.call(nil)
  end

  test "new_player" do
    assert_situation :new_player, { account_age_days: 7 }, { account_age_days: 8 }
  end

  test "return_after_absence" do
    assert_situation :return_after_absence, { days_since_last_seen: 7 }, { days_since_last_seen: 6 }
    assert_nil situation(days_since_last_seen: nil)
  end

  test "broken_streak" do
    broken = { broken_streak: 7, broken_streak_ended_days_ago: 2 }
    assert_situation :broken_streak, broken, broken.merge(broken_streak: 6)
    assert_situation :broken_streak, broken.merge(broken_streak_ended_days_ago: 4), broken.merge(broken_streak_ended_days_ago: 5)
    assert_equal :broken_streak, situation(**broken, broken_streak_ended_days_ago: 3)
    assert_nil situation(broken_streak: 7, broken_streak_ended_days_ago: 1)
  end

  test "very_rare_card" do
    card = Game::PlayerWeekFacts::VeryRareCard.new(title: "Tunic", tier: 4)
    assert_situation :very_rare_card, { very_rare_card: card }, { very_rare_card: nil }
  end

  test "three_unlucky_weeks_in_a_row" do
    assert_situation :three_unlucky_weeks_in_a_row, { unlucky_weeks_in_a_row: 3 }, { unlucky_weeks_in_a_row: 2 }
  end

  test "assiduous_but_unlucky" do
    inside = { capsules_this_week: 20, index: -100, daily_bonus_streak: 7 }
    assert_situation :assiduous_but_unlucky, inside, inside.merge(capsules_this_week: 19)
    assert_nil situation(**inside, index: -99)
    assert_nil situation(**inside, daily_bonus_streak: 6)
  end

  test "very_unlucky_and_inactive" do
    inside = { capsules_this_week: 3, index: -300 }
    assert_situation :very_unlucky_and_inactive, inside, inside.merge(capsules_this_week: 4)
    assert_nil situation(**inside, index: -299)
    assert_nil situation(capsules_this_week: 0, index: nil, rank: nil, ranked_count: nil, capsules_last_week: 0)
  end

  test "last_of_the_ranking" do
    inside = { rank: 3, ranked_count: 3, index: -1 }
    assert_situation :last_of_the_ranking, inside, inside.merge(index: 0)
    assert_nil situation(**inside, rank: 2, index: -60)
    assert_nil situation(rank: 2, ranked_count: 2, index: -1)
  end

  test "top_of_the_ranking" do
    assert_situation :top_of_the_ranking, { rank: 10, ranked_count: 100 }, { rank: 11, ranked_count: 100 }
    assert_equal :top_of_the_ranking, situation(rank: 1, ranked_count: 5)
    assert_nil situation(rank: 2, ranked_count: 5)
    assert_nil situation(rank: nil, ranked_count: nil, index: nil)
  end

  test "top_of_the_ranking needs three ranked players and a positive index" do
    assert_nil situation(rank: 1, ranked_count: 2)
    assert_equal :top_of_the_ranking, situation(rank: 1, ranked_count: 3)
    assert_nil situation(rank: 1, ranked_count: 5, index: 0)
    assert_nil situation(rank: 1, ranked_count: 5, index: -20)
  end

  test "very_lucky" do
    assert_situation :very_lucky, { index: 300 }, { index: 299 }
  end

  test "long_streak" do
    assert_situation :long_streak, { daily_bonus_streak: 14 }, { daily_bonus_streak: 13 }
  end

  test "heavy_opener" do
    assert_situation :heavy_opener, { capsules_this_week: 25 }, { capsules_this_week: 24 }
  end

  test "week_without_capsule" do
    inside = { capsules_this_week: 0, capsules_last_week: 5, index: nil, rank: nil, ranked_count: nil }
    assert_situation :week_without_capsule, inside, inside.merge(capsules_last_week: 4)
    assert_equal :week_without_capsule, situation(**inside, capsules_last_week: 40)
    assert_nil situation(**inside, capsules_last_week: 41)
    assert_nil situation(**inside, capsules_this_week: 1)
  end

  test "week_without_capsule waits for Thursday" do
    inside = { capsules_this_week: 0, capsules_last_week: 5, index: nil, rank: nil, ranked_count: nil }

    assert_nil situation(**inside, days_into_week: 2)
    assert_equal :week_without_capsule, situation(**inside, days_into_week: 3)
  end

  test "middle_of_the_ranking" do
    inside = { index: 49, rank: 4, ranked_count: 9 }
    assert_situation :middle_of_the_ranking, inside, inside.merge(index: 50)
    assert_equal :middle_of_the_ranking, situation(index: -49, rank: 6, ranked_count: 9)
    assert_nil situation(**inside, rank: 3)
    assert_nil situation(**inside, rank: 7)
  end

  test "the first situation in the precedence wins" do
    assert_equal :new_player, situation(account_age_days: 1, days_since_last_seen: 9, index: 400)
    assert_equal :return_after_absence, situation(days_since_last_seen: 9, broken_streak: 8, broken_streak_ended_days_ago: 2)
    assert_equal :top_of_the_ranking, situation(rank: 1, ranked_count: 10, index: 400, daily_bonus_streak: 40)
    assert_equal :very_lucky, situation(index: 400, daily_bonus_streak: 40)
    assert_equal :long_streak, situation(daily_bonus_streak: 40, capsules_this_week: 30)
    assert_equal :heavy_opener, situation(capsules_this_week: 30, index: 0, rank: 4, ranked_count: 9)
    assert_equal :three_unlucky_weeks_in_a_row, situation(unlucky_weeks_in_a_row: 3, index: -400, capsules_this_week: 1)
  end
end
