# The feed's entries, written, read and removed straight.
module FeedEntries
  def reposted_card_season_ids = Game::FeedEntry.where(kind: "repost").pluck(:card_season_id)
  def feed_entry_token(pack_id:, position:) = Game::FeedEntry.find_by!(pack_id:, position:).token
  def feed_trade_ids = Game::FeedEntry.where(kind: "trade").pluck(:trade_id)
  def feed_entry_exists?(id) = Game::FeedEntry.exists?(id)
  def unsaved_feed_entry(**attributes) = Game::FeedEntry.new(**attributes)
  def newest_feed_entries = Game::FeedEntry.newest_first.to_a
  def date_set_entries!(at) = Game::FeedEntry.where(kind: "set").update_all(occurred_at: at)
  def create_feed_entry!(**attributes) = Game::FeedEntry.create!(**attributes)
  def insert_feed_entries!(rows) = Game::FeedEntry.insert_all!(rows)
  def insert_feed_entry_in_savepoint!(row) = Game::FeedEntry.transaction(requires_new: true) { insert_feed_entries!([ row ]) }
  def repost_entry!(player, card_season_id, at:) = Game::FeedEntry.record_repost(player_id: player.id, card_season_id:, at:)
  def verdict_entry!(player, week_start:, now:) = Game::FeedEntry.record_verdict(player_id: player.id, week_start:, now:)
  def feed_entry_kinds = Game::FeedEntry::KINDS
  def reorganisation_entry!(now:) = Game::FeedEntry.record_reorganisation(now:)
  def promotion_entry!(player, service, grade, now:) = Game::FeedEntry.record_promotion(player_id: player.id, service:, grade:, now:)
  def nomination_entry!(season_number, now:) = Game::FeedEntry.record_nomination(season_number:, now:)
  def sale_entry = Game::FeedEntry.where(kind: "sale").sole
  def sale_entry_values(*columns) = Game::FeedEntry.where(kind: "sale").order(:id).pluck(*columns)
  def trade_entry = Game::FeedEntry.find_by!(kind: "trade")
  def delete_feed_entry(entry) = Game::FeedEntry.where(id: entry.id).delete_all

  # In a savepoint, so a row the database refuses leaves the test's transaction usable.
  def insert_feed_entry!(row)
    Game::FeedEntry.transaction(requires_new: true) { Game::FeedEntry.insert_all!([ row ]) }
  end

  def forget_sale_entries = Game::FeedEntry.where.not(order_id: nil).delete_all

  def feed_entry_count = Game::FeedEntry.count
  def notable_feed_entry_count = Game::FeedEntry.where(notable: true).count
  def ordinary_feed_entry_count = Game::FeedEntry.where(notable: false).count
  def set_entry_count_of(player) = Game::FeedEntry.where(player_id: player.id, kind: "set").count
  def repost_entry_count = Game::FeedEntry.where(kind: "repost").count
  def sale_entry_count = Game::FeedEntry.where(kind: "sale").count
  def sale_entry_count_of(player) = Game::FeedEntry.where(player_id: player.id, kind: "sale").count
  def sale_entry_count_of_listing(listing_id) = Game::FeedEntry.where(kind: "sale", listing_id:).count

  def sole_repost_entry = Game::FeedEntry.where(kind: "repost").sole
  def first_pull_entry = Game::FeedEntry.where(kind: "pull").first
  def delete_reposts! = Game::FeedEntry.where(kind: "repost").delete_all

  # The opening's card entries, without the set entry of a set it reaches.
  def card_feed_entries = Game::FeedEntry.where.not(kind: "set").order(:id).pluck(:position, :notable, :rarity)

  def set_feed_entries = Game::FeedEntry.where(kind: "set").order(:id).to_a
end
