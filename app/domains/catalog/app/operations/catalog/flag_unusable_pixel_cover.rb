module Catalog
  class FlagUnusablePixelCover < ApplicationOperation
    def call(card_season_id:)
      transaction do
        card_season = step lock_card_season(card_season_id)
        if UnusablePixelCover.exists?(card_season_id: card_season.id)
          :already_flagged
        else
          UnusablePixelCover.create!(card_season_id: card_season.id)
          step publish(PixelCoverFlaggedUnusable.new(data: { card_season_id: card_season.id }), stream_name: "Catalog::CardSeason$#{card_season.id}")
          :flagged
        end
      end
    end

    private

    def lock_card_season(card_season_id)
      card_season = CardSeason.lock.find_by(id: card_season_id)
      card_season ? Success(card_season) : Failure(:card_season_not_found)
    end
  end
end
