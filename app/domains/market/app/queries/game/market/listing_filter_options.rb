module Game
  module Market
    module ListingFilterOptions
      Options = Data.define(:seasons)

      def self.call
        seasons = Catalog::SeasonFacts.call.published
        Options.new(seasons: seasons.order(:number).pluck(:number))
      end
    end
  end
end
