module Game
  module Missions
    class CompleteJob < ActiveJob::Base
      queue_as :default

      retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 5

      def perform(player_id, mission_keys, at)
        player = Accounts::PlayerById.call(player_id)
        return if player.nil? || player.banned? || player.deleted?

        period_start = Day.at(at).date
        mission_keys.each { |mission| Complete.new.call(player:, mission:, period_start:, completed_at: at) }
      end
    end
  end
end
