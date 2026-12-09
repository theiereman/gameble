module Game
  module Market
    module ListingFilterOptions
      Options = Data.define(:genres, :seasons)

      def self.call
        seasons = Catalog::Relations.seasons.published
        genres = Catalog::Relations.card_seasons.where(season_id: seasons.select(:id)).where.not(main_theme: nil).distinct.order(:main_theme).pluck(:main_theme)
        Options.new(genres:, seasons: seasons.order(:number).pluck(:number))
      end
    end
  end
end
