module Game
  module Missions
    class RecordFinished < ApplicationOperation
      def call(now: Time.current)
        finished = []
        Accounts::PlayersInBatches.call do |players|
          players.each { finished.concat(finished_by(it, now)) }
        end
        MissionCompletion.record_all(finished)
      end

      def self.done? = MissionCompletion.exists?

      private

      def finished_by(player, now)
        Periods.at(now).flat_map do |period|
          reached = period.missions.select { Progress.reached?(player, it, period) }
          reached.map { { player_id: player.id, mission: it.key, period_start: period.date, completed_at: now } }
        end
      end
    end
  end
end
