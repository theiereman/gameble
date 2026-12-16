module Game
  module Squads
    class SweepJob < ActiveJob::Base
      queue_as :default

      def perform
        ExpireInvitations.new.call
        SweepNameReviews.new.call
        reconcile_members
      end

      private

      def reconcile_members
        ReconcileMembers.evictable.find_each do |player|
          ReconcileMembers.new.call(player:).value!
        rescue StandardError => error
          Rails.error.report(error, context: { player_id: player.id })
        end
      end
    end
  end
end
