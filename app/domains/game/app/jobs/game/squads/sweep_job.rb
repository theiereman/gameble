module Game
  module Squads
    class SweepJob < ActiveJob::Base
      RETENTION = 90.days
      TERMINAL_INVITATIONS = %w[accepted ignored expired void].freeze

      queue_as :default

      def perform
        ExpireInvitations.new.call
        SweepNameReviews.new.call
        reconcile_members
        purge_old_rows
      end

      private

      def purge_old_rows
        cutoff = RETENTION.ago
        SquadNotice.where(created_at: ...cutoff).delete_all
        SquadInvitation.where(status: TERMINAL_INVITATIONS, updated_at: ...cutoff).delete_all
      end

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
