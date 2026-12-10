# What the feed holds.
module FeedRecords
  # The opening's card entries, without the set entry of a set it reaches.
  def entries = Game::FeedEntry.where.not(kind: "set").order(:id).pluck(:position, :notable, :rarity)

  def set_entries = Game::FeedEntry.where(kind: "set").order(:id)
end
