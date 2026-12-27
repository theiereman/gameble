module Game
  module Missions
    class CatchUpJob < ActiveJob::Base
      include RetriesDatabaseErrors

      queue_as :default

      def perform
        now = Time.current
        Accounts::PlayersInBatches.call do |players|
          players.each do |player|
            result = CatchUp.new.call(player:, now:)
            result.value! unless left_meanwhile?(result)
          rescue StandardError => error
            Rails.error.report(error, context: { player_id: player.id })
          end
        end
      end

      private

      def left_meanwhile?(result)
        result.failure? && result.failure == :player_required
      end
    end
  end
end
