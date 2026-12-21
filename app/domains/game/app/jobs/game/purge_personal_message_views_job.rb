module Game
  class PurgePersonalMessageViewsJob < ActiveJob::Base
    queue_as :default

    BATCH_SIZE = 1000

    def perform
      loop do
        purged = PurgePersonalMessageViews.new.call(limit: BATCH_SIZE).value!
        break if purged < BATCH_SIZE
      end
    end
  end
end
