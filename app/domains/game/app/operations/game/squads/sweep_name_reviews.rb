module Game
  module Squads
    # Housekeeping: a name still pending after the timeout becomes unchecked, and a bounded batch of unchecked names is screened again.
    class SweepNameReviews < ApplicationOperation
      def call(now: Time.current)
        Squad.live.where(name_review: "pending", name_review_at: ...(now - NAME_REVIEW_TIMEOUT)).update_all(name_review: "unchecked", updated_at: now)
        retry_unchecked(now)
      end

      private

      def retry_unchecked(now)
        squads = Squad.live.where(name_review: "unchecked").order(:name_review_at, :id).limit(NAME_RETRIES_PER_RUN).to_a
        Squad.where(id: squads.map(&:id)).update_all(name_review_at: now, updated_at: now)
        squads.each { CheckSquadNameJob.perform_later(it.token, it.name_key) }
      end
    end
  end
end
