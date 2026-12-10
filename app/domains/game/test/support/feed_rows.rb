# Feed entries, reactions and notices of them, arranged and read for the tests of the web layer.
module FeedRows
  def feed_entry_count(**where) = Game::FeedEntry.where(where).count
  def sole_feed_entry(**where) = Game::FeedEntry.where(where).sole
  def first_feed_entry(**where) = Game::FeedEntry.where(where).first
  def newest_feed_entries = Game::FeedEntry.newest_first.to_a
  def delete_feed_entries!(**where) = Game::FeedEntry.where(where).delete_all
  def date_set_entries!(at) = Game::FeedEntry.where(kind: "set").update_all(occurred_at: at)
  def create_feed_entry!(**attributes) = Game::FeedEntry.create!(**attributes)
  def insert_feed_entries!(rows) = Game::FeedEntry.insert_all!(rows)
  def insert_feed_entry_in_savepoint!(row) = Game::FeedEntry.transaction(requires_new: true) { insert_feed_entries!([ row ]) }
  def repost_entry!(player, card_season_id, at:) = Game::FeedEntry.record_repost(player_id: player.id, card_season_id:, at:)
  def verdict_entry!(player, week_start:, now:) = Game::FeedEntry.record_verdict(player_id: player.id, week_start:, now:)
  def feed_entry_kinds = Game::FeedEntry::KINDS

  def reaction_rows(entry) = Game::FeedReaction.where(feed_entry_id: entry.id).map { { player_id: it.player_id, kind: it.kind } }
  def latest_reaction_notice_at(entry) = Game::ReactionNotice.where(feed_entry_id: entry.id).maximum(:created_at)
  def bell_read_count = Game::BellRead.count
end
