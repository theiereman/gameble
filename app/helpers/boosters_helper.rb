module BoostersHelper
  RESERVE_PIPS = 10
  SHARED_ORIGINS = { "daily_mission" => "mission", "weekly_mission" => "mission" }.freeze
  BOOSTER_CHILDREN = %w[booster-info booster-plate].freeze
  BOOSTER_ACTIONS = {
    "booster-actions" => { open: :open, skip: :skip, reveal: :revealAll, back: :guardBack },
    "booster-reserves" => { select: :selectReserve },
    "booster-canister" => { open: :open },
    "booster-stage" => { activate: :activateCard, repost: :repostCard, market: :moveToMarket, undo: :undoMarketMove, press: :pressCard, release: :releaseCard },
    "booster-tray" => { zoom: :openZoom },
    "booster-zoom" => { step: :stepZoom, leave: :leaveZoomed, close: :closeZoom },
    "booster-celebration" => { leave: :leaveForAlbum, step: :stepCelebration, dismiss: :dismissCelebration }
  }.freeze

  def booster_root_data(bank:, season:, reserve:)
    {
      controller: "booster", action: "#{screen_actions("booster", BOOSTER_ACTIONS)} gameble:bank-updated@window->booster#bankUpdated",
      booster_open_url_value: packs_path, booster_card_url_value: card_path(slug: "SLUG"),
      booster_repost_url_value: season ? card_repost_path(slug: "SLUG", number: "NUMBER") : "",
      booster_bank_url_value: booster_path(format: :json), booster_delimiter_value: t("number.format.delimiter"),
      booster_pack_size_value: Game::PackRules.call.size, booster_season_value: season&.number || 0,
      booster_season_name_value: booster_canister_name(season),
      booster_reserve_value: reserve,
      booster_strings_value: screen_strings("booster.strings"), origin: booster_origin_kind(bank, reserve)
    }.merge(screen_outlets("booster", BOOSTER_ACTIONS.keys + BOOSTER_CHILDREN))
  end

  # What a card's quick entrust or sale posts, at the amounts of the settings version in force.
  def booster_market_data
    settings = Game::Market::CurrentSettings.call
    return unless settings

    { booster_target: "market", entrust_url: market_entrustments_path, sell_url: market_sales_path, settings: settings.token,
      duration: settings.preselected_duration_hours,
      **Game::Market::SettingsRules::RARITIES.to_h { [ :"entrustment_#{it}", settings.entrustment(it) ] },
      **Game::Market::SoldRarities::RARITIES.to_h { [ :"minimum_price_#{it}", settings.minimum_price(it) ] } }
  end

  def booster_bank_data(bank:, next_pack_sizes:)
    values = booster_bank(bank:, next_pack_sizes:)
    { booster_target: "bank", available: values[:available], special: values[:special], openable: values[:openable],
      reserve_full: values[:reserveFull], next_special_kind: values[:nextSpecialKind], next_available_at: values[:nextAvailableAt],
      server_time: values[:serverTime], next_pack_size: values[:nextPackSize], next_special_size: values[:nextSpecialSize] }
  end

  def booster_bank(bank:, next_pack_sizes:)
    {
      available: bank[:available],
      special: bank[:special],
      openable: bank[:openable],
      reserveFull: bank[:reserve_full],
      nextSpecialKind: bank[:next_special_kind],
      nextAvailableAt: bank[:next_available_at] && opening_time(bank[:next_available_at]),
      serverTime: opening_time(Time.current),
      nextPackSize: next_pack_sizes["standard"],
      nextSpecialSize: next_pack_sizes["special"]
    }
  end

  def booster_reserve_size(bank, reserve)
    special_reserve?(reserve) ? bank[:special] : bank[:available]
  end

  def booster_origin_kind(bank, reserve)
    kind = bank[:next_special_kind].presence if special_reserve?(reserve)
    SHARED_ORIGINS.fetch(kind, kind)
  end

  def booster_origin(bank, reserve)
    kind = booster_origin_kind(bank, reserve)
    t("booster.origin.#{kind}") if kind
  end

  def booster_pips(lit)
    safe_join(Array.new(RESERVE_PIPS) { |index| tag.span(class: "booster__pip", data: { lit: ("" if index < lit) }) })
  end

  def booster_reserve_unit(available)
    t("booster.strings.reserve_unit", count: available)
  end

  def booster_kicker(season, size)
    capsule = season ? t("booster.kicker", number: season.number) : t("booster.kicker_plain")
    cards = t("booster.kicker_cards_html", count: size, size: tag.span(number_with_delimiter(size), data: { booster_info_target: "size" }))
    safe_join([ capsule, cards ], " · ")
  end

  def booster_canister_label(season, count)
    return t("booster.strings.canister_label_plain", count:) unless season

    t("booster.strings.canister_label", season: season.number, name: booster_canister_name(season), count:)
  end

  def booster_canister_name(season)
    season&.name(I18n.locale).presence || t("booster.canister_name_fallback")
  end

  def booster_canister_facts(count)
    t("booster.strings.canister_facts", count:, n: number_with_delimiter(count))
  end

  def booster_rarities
    Catalog::Rarity::TIERS.map do |tier, code|
      name = t("catalog.rarity.#{code}")
      label = code == :legendary ? t("booster.legendary_banner", rarity: name) : name
      { code:, name:, label:, icon: pixel_icon("rarity-#{tier}", class: "booster-card__label-icon") }
    end
  end

  def booster_opened_card_data(card, index, goals: [], first_copy: false)
    { booster_target: "card", index: }.merge(pack_card_fields(card, goals:, first_copy:).transform_keys { it.to_s.underscore })
  end

  def booster_set_tier_data(row)
    { booster_target: "setTier", kind: row[:kind], key: row[:key], name: row[:name], tier: row[:tier], required: row[:required],
      held: row[:held], total: row[:total], url: row[:url], thresholds: row[:thresholds].map { "#{it[:tier]}:#{it[:required]}" }.join(" ") }
  end

  def booster_celebration_icon(name, extra = nil)
    tag.span(pixel_icon(name, class: "booster-celebration__icon"), class: class_names("booster-celebration__icon-wrap", extra), aria: { hidden: true })
  end

  def booster_rank_mark(rank)
    tag.span(rank_mark(rank, fine: false, class: "booster-celebration__icon"), class: "booster-celebration__icon-wrap booster-celebration__rank",
      aria: { hidden: true })
  end

  def booster_celebration_result(phone:)
    tag.a(class: "booster-celebration__banner", data: { turbo_prefetch: "false", action: "booster-celebration#leave" }) do
      safe_join([ booster_celebration_head(glints: true), booster_celebration_row, booster_celebration_gauge,
                  booster_celebration_icon("arrow-right", phone ? "booster-celebration__arrow" : "booster-celebration__hint booster-celebration__hint--arrow") ])
    end
  end

  def booster_celebration_folded(phone:)
    hint = if phone
      booster_celebration_icon("arrow-right", "booster-celebration__arrow")
    else
      tag.span(safe_join([ t("booster.strings.celebration.folded_hint"), booster_celebration_icon("arrow-small-right") ]),
        class: "booster-celebration__hint", aria: { hidden: true })
    end
    tag.a(href: library_path, class: "booster-celebration__banner", data: { tier: "folded", turbo_prefetch: "false", action: "booster-celebration#leave" }) do
      safe_join([ booster_celebration_head(glints: false), tag.span(class: "booster-celebration__marks", aria: { hidden: true }),
                  tag.span(tag.b(class: "booster-celebration__set"), class: "booster-celebration__sub", aria: { hidden: true }), hint ])
    end
  end

  def booster_celebration_step
    tag.div(class: "booster-celebration__step") do
      safe_join([ tag.span(class: "booster-celebration__position"),
                  tag.button(booster_celebration_icon("arrow-small-right"), type: "button", class: "button button--secondary booster-celebration__next",
                    aria: { label: t("booster.strings.celebration.next") }, data: { action: "booster-celebration#step" }) ])
    end
  end

  private
    def special_reserve?(reserve)
      reserve.to_s == "special"
    end

    def booster_celebration_head(glints:)
      ribbon = tag.span(tag.span(tag.span, class: "booster-celebration__ribbon"), class: "booster-celebration__wipe")
      glint = tag.span(safe_join([ tag.i, tag.i, tag.i ]), class: "booster-celebration__glints") if glints
      tag.span(safe_join([ ribbon, tag.i(class: "booster-celebration__fold"), glint ].compact), class: "booster-celebration__head", aria: { hidden: true })
    end

    def booster_celebration_row
      name = tag.span(safe_join([ tag.span(class: "booster-celebration__set-name"), tag.span(class: "booster-celebration__stamp") ]), class: "booster-celebration__name")
      roll = tag.span(tag.span(safe_join([ tag.span(class: "booster-celebration__before"), tag.span(class: "booster-celebration__owned") ])),
        class: "booster-celebration__roll")
      count = tag.span(safe_join([ roll, tag.span(class: "booster-celebration__total") ]), class: "booster-celebration__count")
      tag.span(safe_join([ name, count ]), class: "booster-celebration__row", aria: { hidden: true })
    end

    def booster_celebration_gauge
      parts = [ tag.i(class: "booster-celebration__fill booster-celebration__fill--new"), tag.i(class: "booster-celebration__fill booster-celebration__fill--before"),
                tag.i(class: "booster-celebration__lime"), tag.i(class: "booster-celebration__glow"), tag.span(class: "booster-celebration__end") ]
      tag.span(safe_join(parts), class: "booster-celebration__gauge", aria: { hidden: true })
    end
end
