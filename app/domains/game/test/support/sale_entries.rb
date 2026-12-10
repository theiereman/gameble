# Feed entries read, written and removed straight.
module SaleEntries
  def feed_entry_count(**where) = Game::FeedEntry.where(where).count

  def sale_entry = Game::FeedEntry.where(kind: "sale").sole

  def sale_entry_count(**where) = feed_entry_count(kind: "sale", **where)

  def sale_entry_values(*columns) = Game::FeedEntry.where(kind: "sale").order(:id).pluck(*columns)

  def trade_entry = Game::FeedEntry.find_by!(kind: "trade")

  def delete_feed_entry(entry) = Game::FeedEntry.where(id: entry.id).delete_all

  # In a savepoint, so a row the database refuses leaves the test's transaction usable.
  def insert_feed_entry!(row)
    Game::FeedEntry.transaction(requires_new: true) { Game::FeedEntry.insert_all!([ row ]) }
  end
end
