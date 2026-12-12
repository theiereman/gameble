module Catalog
  module ReviewFigures
    def self.call(card_season_ids)
      return {} if card_season_ids.empty?

      CardSeason.where(id: card_season_ids.uniq).where.not(review_count: nil)
        .pluck(:id, :review_count, :rating)
        .to_h { |id, count, positive_percent| [ id, CardDetail::Reviews.new(count:, positive_percent:) ] }
    end
  end
end
