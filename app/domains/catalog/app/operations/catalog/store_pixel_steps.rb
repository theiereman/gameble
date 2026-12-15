module Catalog
  class StorePixelSteps < ApplicationOperation
    PNG_SIGNATURE = StoreShareImage::PNG_SIGNATURE
    CONTENT_TYPE = StoreShareImage::CONTENT_TYPE

    # `pngs` and `sides` hold the nine steps in order, the first the most pixelated.
    def call(card_season_id:, pngs:, sides:)
      step validate(pngs:, sides:)
      stored = PixelStepTokens.call(card_season_id)
      return stored if stored

      blobs = pngs.each_with_index.map { |png, index| upload(png, sides[index]) }
      transaction do
        step lock_published_card_season(card_season_id)
        step store(card_season_id, blobs)
      end
    ensure
      discard_unsaved(blobs)
    end

    private

    def validate(pngs:, sides:)
      valid = pngs.is_a?(Array) && pngs.size == PixelSteps::COUNT && pngs.all? { it.is_a?(String) && it.b.start_with?(PNG_SIGNATURE) } &&
        sides.is_a?(Array) && sides.size == PixelSteps::COUNT && sides.all? { it.is_a?(Integer) && it.positive? }
      valid ? Success() : Failure(:invalid_pixel_steps)
    end

    def upload(png, side)
      blob = ActiveStorage::Blob.build_after_unfurling(io: StringIO.new(png), filename: "#{PixelStep.generate_unique_secure_token(length: 24)}.png",
        content_type: CONTENT_TYPE, identify: false, metadata: { analyzed: true, identified: true, width: side, height: side })
      blob.upload_without_unfurling(StringIO.new(png))
      blob
    end

    def lock_published_card_season(card_season_id)
      locked = CardSeason.joins(:season).where(id: card_season_id, catalog_seasons: { status: "published" }).where.not(rarity: nil)
        .lock("FOR NO KEY UPDATE OF catalog_card_seasons").pick(:id)
      locked ? Success(locked) : Failure(:card_season_not_published)
    end

    def store(card_season_id, blobs)
      tokens = PixelStepTokens.call(card_season_id)
      return Success(tokens) if tokens

      PixelStep.current.where(card_season_id:).destroy_all
      steps = blobs.each_with_index.map do |blob, index|
        PixelStep.create!(card_season_id:, render_version: PixelSteps::RENDER_VERSION, step: index + 1, image: blob)
      end
      step publish(PixelStepsStored.new(data: { card_season_id:, render_version: PixelSteps::RENDER_VERSION }),
        stream_name: PixelStep.stream_name(card_season_id))
      Success(steps.to_h { [ it.step, it.token ] })
    end

    # A blob the transaction did not save (a rollback or a race lost) leaves its uploaded file behind.
    def discard_unsaved(blobs)
      blobs&.each { it.delete unless it.persisted? }
    end
  end
end
