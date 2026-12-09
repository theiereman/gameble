module Game
  module Market
    module ListingFilterOptions
      Options = Data.define(:genres, :seasons)

      def self.call
        seasons = Catalog::SeasonFacts.call.published
        genres = Catalog::CardSeasonFacts.call.where(season_id: seasons.reselect(:id)).where.not(main_theme: nil).distinct.order(:main_theme).pluck(:main_theme)
        Options.new(genres:, seasons: seasons.order(:number).pluck(:number))
      end
    end
  end
end
