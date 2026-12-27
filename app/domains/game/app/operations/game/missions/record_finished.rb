module Game
  module Missions
    class RecordFinished < ApplicationOperation
      def call(now: Time.current)
        finished = []
        Accounts::PlayersInBatches.call do |players|
          players.each { finished.concat(Finished.rows(it, Periods.at(now), at: now)) }
        end
        MissionCompletion.record_all(finished)
      end

      def self.done? = MissionCompletion.exists?
    end
  end
end
