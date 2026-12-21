module Game
  module Squads
    # The squad names a staff member may decide on: those Claude flagged or could not check, and the reported ones among the given squads.
    module NamesAwaitingReview
      Row = Data.define(:token, :name, :name_key, :review, :at, :created_at)

      def self.call(reported_tokens: [])
        decidable = Squad.live.where.not(name_review: "pending")
        decidable.where(name_review: %w[flagged unchecked]).or(decidable.where(token: reported_tokens))
          .order(:name_review_at, :id)
          .map { Row.new(token: it.token, name: it.name, name_key: it.name_key, review: it.name_review, at: it.name_review_at, created_at: it.created_at) }
      end
    end
  end
end
