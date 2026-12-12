module Game
  class FeedReaction < ApplicationRecord
    self.table_name = "game_feed_reactions"

    belongs_to :feed_entry, class_name: "Game::FeedEntry"
  end
end
