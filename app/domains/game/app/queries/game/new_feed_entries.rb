module Game
  module NewFeedEntries
    def self.call(pack_ids: [], reposts: [], trade_ids: [], sets: [], listing_ids: [], order_ids: [])
      scopes = []
      scopes << FeedEntry.where(pack_id: pack_ids) if pack_ids.any?
      scopes << FeedEntry.where(trade_id: trade_ids) if trade_ids.any?
      reposts.each do |repost|
        scopes << FeedEntry.where(kind: "repost", player_id: repost[:player_id], card_season_id: repost[:card_season_id],
          occurred_at: repost[:at])
      end
      sets.each do |reached|
        reached_at = SetTier.where(player_id: reached[:player_id], set_id: reached[:set_id], tier: reached[:tier]).select(:reached_at)
        scopes << FeedEntry.where(kind: "set", player_id: reached[:player_id], occurred_at: reached_at)
      end
      scopes << FeedEntry.where(kind: "sale", listing_id: listing_ids) if listing_ids.any?
      scopes << FeedEntry.where(kind: "sale", order_id: order_ids) if order_ids.any?
      return [] if scopes.empty?

      FeedEntries.supported(FeedEntries.priced(visible_items(scopes.reduce(:or).where(notable: true).newest_first.to_a)))
    end

    def self.visible_items(entries)
      players = Accounts::PlayerDirectory.call.where(id: entries.flat_map { [ it.player_id, it.partner_id ] }.compact.uniq).index_by(&:id)
      entries.filter_map do |entry|
        player = players[entry.player_id]
        partner = players[entry.partner_id]
        next unless entry.kind == "sale" ? ProfileAccess.sale_listed?(player) : ProfileAccess.visible?(nil, player)
        next if entry.partner_id && !ProfileAccess.visible?(nil, partner)

        FeedEntries::Entry.new(entry:, player:, partner:, filler: false)
      end
    end
    private_class_method :visible_items
  end
end
