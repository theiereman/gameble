# Reactions on feed entries, their notices and the bell.
module FeedReactions
  def feed_entry_of(player, at: Time.current)
    Game::FeedEntry.record_repost(player_id: player.id, card_season_id: catalog_card_seasons(:portal_one).id, at:)
  end

  def react(player, entry, kind)
    Game::ReactToFeedEntry.new.call(player:, entry_token: entry.token, kind:)
  end

  def reaction_counts(entry, viewer: nil)
    Game::FeedReactionSummaries.call([ entry.id ], viewer:).fetch(entry.id)
  end

  def reaction_rows(entry) = Game::FeedReaction.where(feed_entry_id: entry.id).map { { player_id: it.player_id, kind: it.kind } }
  def latest_reaction_notice_at(entry) = Game::ReactionNotice.where(feed_entry_id: entry.id).maximum(:created_at)
  def bell_read_count = Game::BellRead.count
  def reaction_reactor_ids(entry) = Game::ReactionNotice.where(feed_entry_id: entry.id).order(:id).pluck(:reactor_id)
  def reactions_made = Game::FeedReaction.pluck(:player_id, :kind)
  def reaction_notice_count(reactor = nil) = Game::ReactionNotice.where({ reactor_id: reactor&.id }.compact).count
end
