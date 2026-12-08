module MarketWantedChoicesHelper
  WANTED_CHILDREN = %w[wanted-dock].freeze
  WANTED_ACTIONS = "submit->wanted-table#submit turbo:submit-end->wanted-table#released keydown.enter->wanted-table#holdEnter".freeze

  def wanted_root_data(focus:)
    { controller: "wanted-table", action: WANTED_ACTIONS, wanted_table_locale_value: I18n.locale, wanted_table_cap_left_value: @cap_left, wanted_table_available_value: @available,
      wanted_table_basis_points_value: @settings.commission_basis_points, wanted_table_sale_room_value: @sale_room, wanted_table_focus_value: focus,
      wanted_table_strings_value: screen_strings("market.wanted_choices.strings").merge("overCap" => t("market.entrustments.strings.over_cap")) }
      .compact.merge(screen_outlets("wanted-table", WANTED_CHILDREN))
  end

  def wanted_line_data(line, title:)
    { wanted_table_target: "line", ref: line.ref, title:, copies: line.copies, value: line.value, minimum: line.minimum, stamp: line.stamp,
      average: line.price.average.to_s, orders: line.backing.join(",") }
  end

  def wanted_choice_options(line, choice:, note_id:)
    entrusted = line.value * line.copies
    action = { action: "change->wanted-table#choose" }
    [ { value: "auction", label: t("market.wanted_choices.new.choices.auction"), checked: choice == "auction", describedby: note_id, data: action },
      { value: "entrust", label: t("market.wanted_choices.new.choices.entrust"), amount: entrusted, checked: choice == "entrust",
        accessible: t("market.wanted_choices.new.entrust_label", amount: picoins(entrusted)), data: action } ]
  end
end
