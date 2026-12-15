require "vips"

class DailyPixelStepsJob < ApplicationJob
  class NotStored < StandardError; end
  class NotRedrawn < StandardError; end

  queue_as :pixel_steps

  limits_concurrency to: 1, key: ->(card_season_id) { card_season_id }, duration: 15.minutes

  def perform(card_season_id)
    return if Catalog::PixelStepTokens.stored(card_season_id)

    view = Catalog::CardViews.call([ card_season_id ], locale: I18n.default_locale)[card_season_id]
    return if view.nil?

    store(card_season_id, view)
  rescue CardShareImage::Art::Unreachable, Vips::Error => error
    report(error, card_season_id)
  rescue CardShareImage::Art::Unusable => error
    report(error, card_season_id)
    redraw_on_another_game(card_season_id)
  end

  private

  def redraw_on_another_game(card_season_id)
    flagged = Catalog::FlagUnusablePixelCover.new.call(card_season_id:)
    report(NotRedrawn.new("the cover could not be flagged: #{flagged.failure}"), card_season_id) if flagged.failure?
    replaced = Game::DailyPixel::Replace.new.call(card_season_id:)
    report(NotRedrawn.new(replaced.failure.to_s), card_season_id) if replaced.failure? && replaced.failure != :no_puzzle
  end

  def report(error, card_season_id)
    Rails.error.report(error, handled: true, context: { card_season_id: })
  end

  def store(card_season_id, view)
    steps = DailyPixelCover.new(CardShareImage::Art.new(view.image_url).cover).steps
    result = Catalog::StorePixelSteps.new.call(card_season_id:, pngs: steps.map(&:png), sides: steps.map(&:side))
    report(NotStored.new(result.failure.to_s), card_season_id) if result.failure?
  end
end
