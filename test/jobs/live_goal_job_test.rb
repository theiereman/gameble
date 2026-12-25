require "test_helper"
require_relative "../../app/domains/game/test/support/weekly_goals"

class LiveGoalJobTest < ActiveSupport::TestCase
  include ActionCable::TestHelper
  include WeeklyGoals

  def received(locale)
    Nokogiri::HTML5.fragment(ActiveSupport::JSON.decode(broadcasts(LiveStream.goal_streamables(locale).join(":")).sole))
  end

  def panel(locale)
    stream = received(locale).css("turbo-stream[action=replace][target=community-goal-progress]").sole
    Nokogiri::HTML5.fragment(stream.at_css("template").inner_html)
  end

  test "every hub's goal panel is replaced with the figures last summed, once per locale" do
    weekly_goal!(week_start: week_of(Time.current), total: 1_250, target: 5_000)

    LiveGoalJob.perform_now

    english = panel(:en)
    assert_equal "1,250 / 5,000", english.at_css("#community-goal-progress .hub-goal__figures").text
    assert_empty received(:en).css("turbo-stream[target=community-goal]")
    assert_equal 6, english.css(".gauge__segment--lit").size
    assert_empty english.css("[style]")
    assert_match(/\A1[\s  ]250 \/ 5[\s  ]000\z/, panel(:fr).at_css(".hub-goal__figures").text)
    assert_equal "Quota de la semaine", panel(:fr).at_css(".hub-goal__title").text
  end

  test "the broadcast carries the public part only, never a player's reward claim slot" do
    week = week_of(Time.current) - 7
    player = accounts_players(:player)
    weekly_goal!(week_start: week, total: 200, target: 200)
    weekly_contribution!(player, week_start: week, openings: 1)
    Game::GrantGoalReward.new.call(player:, week_start: week).value!

    LiveGoalJob.perform_now

    %i[en fr].each do |locale|
      assert_empty panel(locale).css("#goal-reward, form, button:not(.hub-goal__odds-button)")
      assert panel(locale).at_css("#community-goal-progress .hub-goal__previous")
    end
  end
end
