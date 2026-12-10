module Game
  # A step for another domain's handler: a sale the feed shows is recorded for its buyer; `settings` answers feed_threshold_multiple and minimum_price.
  module RecordSale
    def self.call(**sale) = FeedEntry.record_sale(**sale)
  end
end
