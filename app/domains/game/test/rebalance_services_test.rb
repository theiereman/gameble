require "test_helper"
require_relative "../../../../test/support/rake_tasks"

class Game::RebalanceServicesTest < ActiveSupport::TestCase
  include RakeTasks

  setup do
    @member = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def hold(player, grades, worn:, percentiles:)
    grades.each { |service, grade| Game::ServiceGrade.create!(player_id: player.id, service:, grade:) }
    percentiles.each { |service, percentile| Game::ServiceStanding.create!(player_id: player.id, service:, figure: percentile, percentile:) }
    Game::PlayerState.insert({ player_id: player.id }, unique_by: :player_id)
    Game::PlayerState.where(player_id: player.id).update_all(worn_service: worn)
  end

  def worn_of(player) = Game::PlayerState.where(player_id: player.id).pick(:worn_service)

  def run_task = capture_io { rake_task("game:rebalance_services_once").execute }.first

  test "every graded member wears the service of their best grade, ties going where they rank highest, once" do
    hold(@member, { "archives" => 3, "bourse" => 3 }, worn: "archives", percentiles: { "archives" => 70, "bourse" => 95 })
    hold(@other, { "archives" => 3, "exploration" => 2 }, worn: "archives", percentiles: { "archives" => 70, "exploration" => 99 })

    assert_match(/2 member\(s\) rewore their service: bourse 1, archives 1/, run_task)
    assert_equal "bourse", worn_of(@member)
    assert_equal "archives", worn_of(@other)

    Game::PlayerState.where(player_id: @member.id).update_all(worn_service: "archives")
    assert_match(/already rebalanced/, run_task)
    assert_equal "archives", worn_of(@member)
  end
end
