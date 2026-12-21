module Game
  module Market
    class TiedAccount < ApplicationRecord
      self.table_name = "game_market_tied_accounts"

      scope :in_force, -> { without_review(TieReview.unlinked) }
      scope :undecided, -> { without_review(TieReview.all) }

      def self.without_review(reviews)
        where.not(reviews.where("game_market_tie_reviews.low_account_id = game_market_tied_accounts.low_account_id")
          .where("game_market_tie_reviews.high_account_id = game_market_tied_accounts.high_account_id").arel.exists)
      end

      validates :signal, inclusion: { in: ->(_) { AltSignals::TYING } }
    end
  end
end
