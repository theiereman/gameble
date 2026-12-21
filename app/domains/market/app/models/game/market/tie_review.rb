module Game
  module Market
    class TieReview < ApplicationRecord
      self.table_name = "game_market_tie_reviews"

      DECISIONS = %w[linked unlinked].freeze

      scope :unlinked, -> { where(decision: "unlinked") }
      scope :of_pair, ->((low, high)) { where(low_account_id: low, high_account_id: high) }

      validates :decision, inclusion: { in: DECISIONS }

      def self.pairs = pluck(:low_account_id, :high_account_id)
    end
  end
end
