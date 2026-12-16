module Game
  module Squads
    # Applies Claude's verdict (:ok, :suspicious, or nil when the check failed) to the name it was asked about;
    # a verdict for a name since renamed, or on a name staff already decided, changes nothing.
    class RecordNameReview < ApplicationOperation
      include SquadSteps

      REVIEWS = { ok: "clear", suspicious: "flagged", nil => "unchecked" }.freeze
      OPEN_REVIEWS = %w[pending unchecked].freeze

      def call(squad_token:, name_key:, result:)
        transaction do
          squad = step lock_squad(squad_token)
          next squad unless squad.name_key == name_key && OPEN_REVIEWS.include?(squad.name_review)

          squad.update!(name_review: REVIEWS.fetch(result), name_review_at: Time.current)
          step publish(SquadNameReviewed.new(data: { squad_token: squad.token, name_key:, name_review: squad.name_review, player_ids: [ squad.leader_id ] }),
            stream_name: Operation.stream_name(squad.leader_id))
          squad
        end
      end
    end
  end
end
