# The feed's entries and reactions as the tests outside Game read them.
module FeedReads
  def feed_entry_count(**where) = Game::FeedEntry.where(where).count
  def reposted_card_season_ids = Game::FeedEntry.where(kind: "repost").pluck(:card_season_id)
  def feed_entry_token(pack_id:, position:) = Game::FeedEntry.find_by!(pack_id:, position:).token
  def feed_trade_ids = Game::FeedEntry.where(kind: "trade").pluck(:trade_id)
  def feed_entry_exists?(id) = Game::FeedEntry.exists?(id)
  def unsaved_feed_entry(**attributes) = Game::FeedEntry.new(**attributes)
  def reactions_made = Game::FeedReaction.pluck(:player_id, :kind)
end
