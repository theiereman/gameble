module Catalog
  class UnusablePixelCover < ApplicationRecord
    self.table_name = "catalog_unusable_pixel_covers"

    belongs_to :card_season, class_name: "Catalog::CardSeason"

    attr_readonly :card_season_id
  end
end
