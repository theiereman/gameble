module MarketSalesHelper
  SALE_ACTIONS = {
    "copy-filters" => {},
    "listing-grid" => { chosen: :chosen, clear: :clear },
    "listing-fields" => { typed: :typed, entered: :entered, duration: :duration },
    "listing-summary" => {}
  }.freeze
  SALE_FORM_ACTIONS = "submit->listing-form#submit gameble:sheet-shown@window->listing-form#sheetShown".freeze

  SALE_REFUSAL_SLOTS = {
    start_below_minimum: :starting_price,
    stamp_not_covered: :stamp,
    invalid_duration: :duration,
    copy_not_free: :grid,
    no_rarity: :grid,
    rarity_not_sold: :grid,
    sale_slots_full: :slots,
    market_closed: :closed,
    player_required: :signed_out
  }.freeze

  WHOLE_DAYS_FROM_HOURS = 48

  def sale_root_data(open:, available:, figures:, sheet_open:)
    { controller: "listing-form", action: "#{screen_actions("listing-form", SALE_ACTIONS)} #{SALE_FORM_ACTIONS}",
      listing_form_locale_value: I18n.locale, listing_form_preview_url_value: market_sale_preview_path, listing_form_figures_value: figures.to_h,
      listing_form_open_value: open, listing_form_sheet_open_value: sheet_open, listing_form_bottom_sheet_outlet: "#sale-sheet",
      listing_form_available_value: available,
      listing_form_strings_value: screen_strings("market.sales.strings") }
      .merge(screen_outlets("listing-form", SALE_ACTIONS.keys))
  end

  def sale_edition_data(copy, settings, orders: [])
    rarity = copy.card.rarity.to_sym
    minimum = settings.minimum_price(rarity)
    { ref: copy.ref, title: copy.card.title, rarity:, rarity_name: sale_rarity_name(rarity), season: copy.card.season_number,
      free: copy.free, minimum:, stamp: settings.stamp(rarity), start: Game::Market::SalePreview.prefilled_start(orders, minimum).to_s }
  end

  def sale_stamp_short_text(missing)
    t("market.sales.strings.stamp_short", amount: picoins([ missing, 1 ].max))
  end

  def sale_cell_label(copy, settings, price = nil, decks: nil, wanted: nil)
    minimum = picoins_label(settings.minimum_price(copy.card.rarity.to_sym))
    [ copy.card.title, t("catalog.rarity.#{copy.card.rarity}"), t("market.sales.new.season", number: copy.card.season_number),
      t("market.sales.new.free", count: copy.free), (deck_holding_words(decks) if decks), t("market.sales.new.cell_minimum", amount: minimum),
      average_price_words(sold_price(price)), (t("market.sales.new.wanted_words", count: wanted.seekers) if wanted) ].compact.join(", ")
  end

  def sale_durations(settings, checked:)
    [ settings.duration_short_hours, settings.duration_medium_hours, settings.duration_long_hours ].map do |hours|
      { hours:, label: sale_duration_label(hours), checked: checked.to_s == hours.to_s }
    end
  end

  def sale_refusal_slot(code, invalid_price_at: nil, slots_drawn: true)
    return invalid_price_at || :starting_price if code == :invalid_price

    slot = SALE_REFUSAL_SLOTS.fetch(code, :form)
    slot == :slots && !slots_drawn ? :form : slot
  end

  def sale_rarity_name(rarity) = CardStrings.new.rarity_name(rarity).downcase

  private
    def sale_duration_label(hours)
      return t("market.sales.new.duration_days", count: hours / 24) if hours >= WHOLE_DAYS_FROM_HOURS && (hours % 24).zero?

      t("market.sales.new.duration_hours", count: hours)
    end
end
