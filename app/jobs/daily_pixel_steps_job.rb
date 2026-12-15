require "vips"

class DailyPixelStepsJob < ApplicationJob
  class NotStored < StandardError; end

  queue_as :pixel_steps

  def perform(card_season_id)
    return if Catalog::PixelStepTokens.call(card_season_id)

    view = Catalog::CardViews.call([ card_season_id ], locale: I18n.default_locale)[card_season_id]
    return if view.nil?

    store(card_season_id, view)
  rescue CardShareImage::Art::Unusable, Vips::Error => error
    Rails.error.report(error, handled: true, context: { card_season_id: })
  end

  private

  def store(card_season_id, view)
    steps = DailyPixelCover.new(CardShareImage::Art.new(view.image_url).cover).steps
    result = Catalog::StorePixelSteps.new.call(card_season_id:, pngs: steps.map(&:png), sides: steps.map(&:side))
    Rails.error.report(NotStored.new(result.failure.to_s), handled: true, context: { card_season_id: }) if result.failure?
  end
end
