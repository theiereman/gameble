module CardDetailsHelper
  TRADE_HOLDERS_SHOWN = 3
  CARD_WINDOW_FRAME = "card-window"

  EditionLine = Data.define(:text, :price)

  def card_preview_title(view)
    t("card_details.preview.title", title: view.title, rarity: CardStrings.new.rarity_name(view.rarity))
  end

  def card_share_image_alt(view)
    t("card_details.preview.image_alt", title: view.title, rarity: CardStrings.new.rarity_name(view.rarity))
  end

  def card_public_url(view)
    public_url_for(card_season_path(slug: view.id, number: view.season_number))
  end

  def card_share_image_url(token)
    public_url_for(share_image_path(token:, locale: nil))
  end

  def card_window_link = { turbo_frame: CARD_WINDOW_FRAME, turbo_prefetch: false }

  def card_share_data
    { controller: "share", share_copied_value: t("card_details.share.copied"), share_manual_value: t("card_details.share.manual") }
  end

  def card_detail_store_url(url)
    return url unless I18n.locale.to_s == "fr"

    uri = URI.parse(url)
    query = URI.decode_www_form(uri.query.to_s).reject { |key, _| key == "l" } << [ "l", "french" ]
    uri.query = URI.encode_www_form(query)
    uri.to_s
  rescue URI::InvalidURIError
    url
  end

  def card_detail_reviews(reviews)
    t("card_details.steam_reviews", count: reviews.count, reviews: number_with_delimiter(reviews.count),
      percent: number_to_percentage(reviews.positive_percent.floor, precision: 0))
  end

  def card_detail_pioneer_date(day)
    format = day.day == 1 ? :long_day_first : :long_day
    t("card_details.pioneer.dated", date: l(day, format:))
  end

  def card_detail_edition_lines(editions, strings)
    editions.group_by(&:first).map do |rarity, held|
      seasons = held.map { |_, season_number, _| t("card_details.season_short", number: season_number) }
      t("card_details.editions_line", rarity: strings.rarity_name(rarity), seasons: seasons.join(", "))
    end
  end

  def card_detail_edition_entries(editions, strings, prices)
    return card_detail_edition_lines(editions, strings).map { EditionLine.new(text: it, price: nil) } if prices.blank?

    editions.map do |rarity, season_number, _|
      text = t("card_details.edition_line", rarity: strings.rarity_name(rarity), season: t("card_details.season_short", number: season_number))
      EditionLine.new(text:, price: prices[season_number])
    end
  end

  def card_trade_edition_line(edition, strings)
    rarity = strings.rarity_name(Catalog::Rarity::TIERS.fetch(edition.rarity))
    t("card_details.editions_line", rarity:, seasons: t("card_details.season_short", number: edition.season_number))
  end

  def card_detail_open_label(view, strings, owned: true, goals: [], price: nil, flag_few_sales: true)
    label = t(owned ? "card_details.open" : "card_details.open_not_owned",
      title: view.title, year: view.year, rarity: strings.rarity_name(view.rarity), season: view.season_number)
    label = [ label, goal_card_words(goals) ].join(", ") if goals.any?
    price ? [ label, average_price_words(price, flag_few_sales:) ].join(", ") : label
  end

  def link_to_card_detail(view, strings:, context: {}, number: view.season_number, owned: true, goals: [], price: nil, flag_few_sales: true, &)
    label = card_detail_open_label(view, strings, owned:, goals:, price:, flag_few_sales:)
    link_to(card_detail_path(view.id, number, context), class: "card-link", aria: { label: },
      data: card_window_link, &)
  end

  def card_detail_copies(copies, reserved)
    held = t("card_details.copies", count: copies)
    return held if reserved.nil?

    reasons = [ (t("card_details.reserved.on_sale", count: reserved.on_sale) if reserved.on_sale.positive?),
      (t("card_details.reserved.at_stake", count: reserved.at_stake) if reserved.at_stake.positive?),
      (t("card_details.reserved.in_trade", count: reserved.in_trade) if reserved.in_trade.positive?) ].compact
    t("card_details.copies_reserved", copies: held, reserved: reasons.to_sentence(two_words_connector: t("card_details.reserved.and")))
  end

  def card_detail_path(slug, number, context = {})
    card_season_path(slug:, number:, **context)
  end

  def card_top_rarity?(rarity)
    rarity.to_s.in?(%w[epic legendary])
  end

  def card_rays(rarity)
    return unless card_top_rarity?(rarity)

    tag.span(nil, class: [ "card-rays", "card-rays--#{rarity}" ], aria: { hidden: true })
  end
end
