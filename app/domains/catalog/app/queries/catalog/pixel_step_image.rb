module Catalog
  module PixelStepImage
    Image = Data.define(:step, :png)

    def self.call(card_season_id:, token:)
      return unless token.is_a?(String) && token.present?

      pixel_step = PixelStep.current.find_by(card_season_id:, token:)
      return unless pixel_step&.image&.attached?

      Image.new(step: pixel_step.step, png: pixel_step.image.download)
    rescue ActiveStorage::FileNotFoundError
      nil
    end
  end
end
