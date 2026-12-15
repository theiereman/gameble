module Catalog
  module PixelStepTokens
    def self.call(card_season_id)
      tokens = PixelStep.current.where(card_season_id:).pluck(:step, :token).to_h
      tokens if tokens.keys.sort == PixelSteps::STEPS.to_a
    end

    def self.stored(card_season_id)
      rows = PixelStep.current.joins(image_attachment: :blob).where(card_season_id:)
        .pluck(:step, :token, "active_storage_blobs.key", "active_storage_blobs.service_name")
      stored = rows.select { |_step, _token, key, service_name| PixelStep.file_stored?(key:, service_name:) }
      stored.to_h { |step, token, _key, _service| [ step, token ] } if stored.map(&:first).sort == PixelSteps::STEPS.to_a
    end
  end
end
