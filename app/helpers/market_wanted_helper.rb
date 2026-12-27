module MarketWantedHelper
  def wanted_kind_options(chosen)
    Market::BuyersController::KINDS.map do |kind|
      { value: (kind unless kind == "all").to_s, label: t("market.buyers.show.kinds.#{kind}"), checked: kind == chosen }
    end
  end

  def wanted_rarity_options(chosen)
    everything = { value: "", label: t("market.buyers.show.all_rarities"), checked: chosen.nil? }
    [ everything ] + Game::Market::SoldRarities::RARITIES.map { { value: it, label: t("catalog.rarity.#{it}"), checked: it == chosen } }
  end

  def wanted_copies_options(chosen)
    everything = { value: "", label: t("market.buyers.show.all_copies"), checked: chosen.nil? }
    [ everything ] + Market::BuyersController::LEAST_COPIES.map do |least|
      { value: least, label: t("market.buyers.show.least_copies", number: least), checked: least == chosen }
    end
  end

  def wanted_tile_mark(copies) = ListingMarks::Mark.new(copies:, goals: [], wanted: false)

  def wanted_tile_label(copy, card, mark)
    values = { card: card.title, rarity: CardStrings.new.rarity_name(card.rarity), season: card.season_number,
               seekers: t("markets.wanted.seekers", count: copy.seekers), owned: listing_ownership_text(mark, spoken: true) }
    return t("markets.wanted.tile_label_no_order", **values) unless copy.order

    t("markets.wanted.tile_label", amount: picoins(copy.order.price), **values)
  end
end
