module MarketHelper
  SOON_SECONDS = 3600
  DAY_SECONDS = 86_400
  FILTER_ROW = { rarity: %i[rarity], price: %i[price], more: %i[sets mine] }.freeze
  MORE_BESIDE_TOGGLES = %i[sets].freeze

  def market_filter_pastilles(toggles:, sets_offered:)
    offered = { rarity: true, price: true, more: toggles || sets_offered }
    FILTER_ROW.keys.select { offered.fetch(it) }
  end

  def market_filter_counts(filters)
    { rarity: filters.rarities.size, price: [ filters.min_price, filters.max_price ].compact.size, sets: filters.sets.size,
      mine: [ filters.wanted_only?, filters.hides_mine? ].count(true) }
  end

  def market_filter_row_count(counts, pastille) = FILTER_ROW.fetch(pastille).sum { counts.fetch(it) }

  def market_more_beside_toggles_count(counts) = MORE_BESIDE_TOGGLES.sum { counts.fetch(it) }

  def market_toggle_field(name, mirror:) = mirror ? { data: { mirrors: name } } : { name: }

  def listing_seconds_left(ends_at) = [ (ends_at - Time.current).floor, 0 ].max

  def listing_time_left(seconds)
    if seconds.zero?
      t("markets.time_left.ended")
    elsif seconds >= DAY_SECONDS
      t("markets.time_left.days", days: seconds / DAY_SECONDS, hours: seconds % DAY_SECONDS / SOON_SECONDS)
    elsif seconds >= SOON_SECONDS
      t("markets.time_left.hours", hours: seconds / SOON_SECONDS, minutes: format("%02d", seconds % SOON_SECONDS / 60))
    elsif seconds >= 60
      t("markets.time_left.minutes", minutes: seconds / 60)
    else
      t("markets.time_left.under")
    end
  end

  def time_left_soon?(seconds) = seconds < SOON_SECONDS

  def listing_duration_seconds(listing) = [ (listing.ends_at - listing.created_at).floor, 1 ].max

  def listing_elapsed_seconds(listing) = (Time.current - listing.created_at).floor.clamp(0, listing_duration_seconds(listing))

  def listing_tile_label(row, mark = nil, stand = nil)
    card = row.card
    label = t("markets.tile.label", card: card.title, rarity: CardStrings.new.rarity_name(card.rarity), season: card.season_number,
      price: picoins_label(row.current_price), offers: t("markets.tile.offers", count: row.offers),
      time: local_time_text(row.ends_at, :time))
    spoken_stand = t("markets.tile.stand.#{stand.status}_spoken", amount: picoins_label(stand.amount)) if stand
    [ label, spoken_stand, (listing_ownership_text(mark, spoken: true) if mark) ].compact.join(", ")
  end

  def listing_tile_stand_chip(stand)
    tag.span(class: "listing-tile__line listing-tile__stand listing-tile__stand--#{stand.status}") do
      safe_join([ tag.span(t("market.rows.status.#{stand.status}"), class: "listing-tile__stand-tag"),
        tag.span(t("markets.tile.stand.#{stand.status}_amount"), class: "listing-tile__stand-word"),
        render(PicoinAmountComponent.new(amount: stand.amount, compact: true, class: "listing-tile__stand-amount")) ])
    end
  end

  def listing_tile_ownership(mark)
    state = listing_ownership_state(mark)
    icon = { owned: pixel_icon("check", class: "listing-tile__mark-icon"), wanted: pixel_icon("eye", class: "listing-tile__mark-icon") }[state]
    tag.span(safe_join([ icon, listing_ownership_text(mark) ].compact), class: "listing-tile__mark listing-tile__mark--#{state}")
  end

  def listing_ownership_text(mark, spoken: false)
    state = listing_ownership_state(mark)
    t("markets.tile.ownership.#{state}#{"_spoken" if spoken && state != :missing}", count: mark.copies)
  end

  def listing_ownership_state(mark)
    if mark.wanted? then :wanted
    elsif mark.owned? then :owned
    else :missing
    end
  end

  def market_exchange_shown?
    return @market_exchange_shown if defined?(@market_exchange_shown)

    @market_exchange_shown = Game::Market::MarketState.call.first_opened? && Game::Market::ChartPublications.for(current_player).exchange?
  end

  def sort_options = Game::Market::OpenListings::ORDERS.keys

  def market_filtered_path(filters, **extra) = market_path(**filters.to_params, **extra.compact)

  def market_found_note(listings)
    t("markets.screen.found_listings", count: listings, number: number_with_delimiter(listings))
  end

  LONG_PRICE = 1_000_000

  def long_price?(amount) = amount >= LONG_PRICE

  def clock_data(seconds)
    { controller: "listing-clock", listing_clock_seconds_value: seconds,
      listing_clock_days_template_value: t("markets.time_left.days", days: "%{days}", hours: "%{hours}"),
      listing_clock_hours_template_value: t("markets.time_left.hours", hours: "%{hours}", minutes: "%{minutes}"),
      listing_clock_minutes_template_value: t("markets.time_left.minutes", minutes: "%{minutes}"),
      listing_clock_under_template_value: t("markets.time_left.under"),
      listing_clock_ended_template_value: t("markets.time_left.ended") }
  end
end
