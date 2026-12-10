require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "../../app/domains/game/test/support/friendships"

module MoreAchievementScenario
  extend ActiveSupport::Concern

  include AchievementRecords
  include Friendships

  included do
    setup do
      travel_to NOW
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
    end
  end

  NOW = Time.utc(2026, 11, 4, 12)

  THIS_WEEK = Date.new(2026, 11, 2)

  def metric(name, player = @player) = Game::AchievementProgress.call(player, [ name ]).fetch(name)
  def grant(key, player = @player) = Game::GrantAchievement.new.call(player:, achievement: key)
  def unlocked(player = @player) = unlocked_achievements(player)
  def weeks_ago(count) = THIS_WEEK - (7 * count)
  def befriend(one, two) = make_friends(one, two)
  def grant_jobs = enqueued_achievement_grants
  def showcase(card_season_ids) = fill_showcase(@player, card_season_ids)
end
