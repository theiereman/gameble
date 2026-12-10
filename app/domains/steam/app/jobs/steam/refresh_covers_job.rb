module Steam
  class RefreshCoversJob < ActiveJob::Base
    queue_as :import

    BATCH_SIZE = 100
    ATTEMPTS = 5
    DATA_REQUEST = { include_assets: true }.freeze
    CONTEXT = { language: "english", country_code: "US" }.freeze

    # A batch Steam never answers keeps its covers until next week; the run goes on.
    retry_on(WebApi::Unavailable, wait: :polynomially_longer, attempts: ATTEMPTS) { |job, error| skip_batch(job.arguments.first || 0, error) }
    discard_on(WebApi::BrokenKey) { |_job, error| Rails.error.report(error, handled: true) }

    def self.skip_batch(after_card_id, error)
      Rails.error.report(error, handled: true)
      covers = Catalog::PublishedCardCovers.call(after_id: after_card_id, limit: BATCH_SIZE)
      perform_later(covers.last.card_id) if covers.any?
    end

    def perform(after_card_id = 0)
      covers = Catalog::PublishedCardCovers.call(after_id: after_card_id, limit: BATCH_SIZE)
      return if covers.empty?

      refresh_batch(covers)
      self.class.perform_later(covers.last.card_id)
    rescue WebApi::Unavailable, WebApi::BrokenKey
      raise
    rescue WebApi::Error => error
      self.class.skip_batch(after_card_id, error)
    end

    private

    def refresh_batch(covers)
      appids = covers.to_h { |cover| [ cover.card_id, appid_of(cover.source_key) ] }
      items = WebApi.new.get_items(appids: appids.values.compact, context: CONTEXT, data_request: DATA_REQUEST)
      covers.each { |cover| refresh_cover(cover, items[appids[cover.card_id]]) }
    end

    def refresh_cover(cover, item)
      image_url = Cdn.cover_url(item)
      return unless image_url

      result = Catalog::RefreshCardImage.new.call(card_id: cover.card_id, image_url:)
      report(cover, StandardError.new("cover refused: #{result.failure}")) if result.failure?
    rescue StandardError => error
      report(cover, error)
    end

    def report(cover, error)
      Rails.error.report(error, handled: true, context: { card_id: cover.card_id })
    end

    def appid_of(source_key)
      return unless source_key.start_with?(CardMapping::SOURCE_PREFIX)

      RawValue.integer(source_key.delete_prefix(CardMapping::SOURCE_PREFIX), min: 1, max: RawValue::INT4_MAX)
    end
  end
end
