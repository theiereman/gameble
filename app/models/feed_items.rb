module FeedItems
  def self.call(entries, locale: I18n.locale)
    cards = Catalog::CardViews.call(entries.flat_map { card_season_ids(it.entry) }, locale:)
    sets = Catalog::SetsById.call(entries.filter_map { it.entry.set_id })
    entries.filter_map do |item|
      next [ item, nil, nil, nil ] if item.entry.kind.in?(%w[verdict promotion reorganisation nomination])
      next if item.entry.kind == "sale" && item.price.nil?

      if item.entry.set_id
        set = sets[item.entry.set_id]
        [ item, nil, nil, set ] if set
      else
        card = cards[item.entry.card_season_id]
        partner_card = cards[item.entry.partner_card_season_id] if item.entry.partner_card_season_id
        next unless card
        next if item.entry.partner_card_season_id && !partner_card

        [ item, card, partner_card, nil ]
      end
    end
  end

  def self.card_season_ids(entry)
    [ entry.card_season_id, entry.partner_card_season_id ].compact
  end
  private_class_method :card_season_ids
end
