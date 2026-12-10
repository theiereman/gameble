module Game
  module FeedEntryTokens
    def self.call(entry_ids)
      FeedEntry.where(id: entry_ids).pluck(:id, :token).to_h
    end
  end
end
