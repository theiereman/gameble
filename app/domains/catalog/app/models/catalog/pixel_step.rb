module Catalog
  class PixelStep < ApplicationRecord
    self.table_name = "catalog_pixel_steps"

    has_secure_token :token, length: 24

    belongs_to :card_season, class_name: "Catalog::CardSeason"

    has_one_attached :image

    attr_readonly :card_season_id, :render_version, :step

    validates :step, inclusion: { in: 1..PixelSteps::COUNT }

    def self.stream_name(card_season_id)
      "Catalog::PixelSteps$#{card_season_id}"
    end

    def self.current = where(render_version: PixelSteps::RENDER_VERSION)

    def file_stored?
      image.attached? && self.class.file_stored?(key: image.blob.key, service_name: image.blob.service_name)
    end

    def self.file_stored?(key:, service_name:)
      ActiveStorage::Blob.services.fetch(service_name) { return false }.exist?(key)
    end
  end
end
