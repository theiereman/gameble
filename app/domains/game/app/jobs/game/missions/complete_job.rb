module Game
  module Missions
    class CompleteJob < ActiveJob::Base
      queue_as :default

      retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 5

      def perform(player_id, mission_keys, at)
        player = Accounts::PlayerById.call(player_id)
        return if player.nil? || player.banned? || player.deleted?

        Periods.at(at).each do |period|
          (period.missions.map(&:key) & mission_keys).each do |mission|
            Complete.new.call(player:, mission:, period_start: period.date, completed_at: at)
          end
        end
      end
    end
  end
end
