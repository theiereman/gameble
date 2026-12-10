module MoreAchievementScenario
  extend ActiveSupport::Concern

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
  def unlocked(player = @player) = Game::AchievementUnlock.where(player_id: player.id).pluck(:achievement)
  def weeks_ago(count) = THIS_WEEK - (7 * count)
  def grant_jobs = enqueued_jobs.select { it[:job] == Game::GrantAchievementsJob }.map { it[:args].first }

  def befriend(one, two)
    low, high = [ one.id, two.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  def showcase(card_season_ids)
    card_season_ids.each_with_index { |card_season_id, position| Game::ShowcaseEntry.create!(player_id: @player.id, card_season_id:, position:) }
  end
end
