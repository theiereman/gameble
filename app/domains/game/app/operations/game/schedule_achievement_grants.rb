module Game
  # A step for another domain's handler: a job checks these players' achievements once the transaction commits.
  module ScheduleAchievementGrants
    def self.call(player_ids) = player_ids.each { GrantAchievementsJob.perform_later(it) }
  end
end
