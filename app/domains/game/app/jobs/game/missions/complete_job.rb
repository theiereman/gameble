module Game
  module Missions
    class CompleteJob < ActiveJob::Base
      include RetriesDatabaseErrors

      queue_as :default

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
