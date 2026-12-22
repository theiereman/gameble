module CustomSetsHelper
  SHOWN_ON_PHONE = 2

  def custom_set_display_name(custom_set)
    custom_set.custom? ? custom_set.name : t("custom_sets.library.name")
  end

  def steam_library_kind_line(library)
    t("library.entry.steam_library.kind", count: library.total, games: number_with_delimiter(library.total))
  end

  def custom_set_kind_line(custom_set)
    t("library.entry.custom_sets.kind", count: custom_set.total, games: number_with_delimiter(custom_set.total))
  end

  def custom_set_menu_opener(text, dialog_id, plain: true, action: nil)
    opener = dialog_opener_attributes(dialog_id, label: text)
    opener[:data][:action] = [ opener[:data][:action], action ].compact.join(" ")
    tag.button(text, type: :button, class: class_names("friends__menu-item", "friends__menu-item--plain": plain), **opener)
  end

  def shared_custom_set_path(owner_token, token, author_cards:, **query)
    author_cards ? brother_author_custom_set_path(owner_token, token, **query) : brother_custom_set_path(owner_token, token, **query)
  end

  def custom_set_followers(count)
    t("custom_sets.followers", count:, number: number_with_delimiter(count))
  end

  def custom_set_author(owner)
    t("public_profiles.custom_set.by", name: public_profile_title(owner))
  end

  def custom_set_credit(owner, followers)
    link = link_to(public_profile_title(owner), brother_path(token: owner.token), class: "player-name player-name--linked")
    safe_join([ t("public_profiles.custom_set.by_html", name: link), custom_set_followers(followers) ], " · ")
  end

  def own_set_kind_line(own_set)
    own_set.custom? ? custom_set_kind_line(own_set) : steam_library_kind_line(own_set)
  end

  def own_set_tile_name(own_set, goal: nil)
    return steam_library_tile_name(own_set) if own_set.steam_library?

    [ own_set.name, t("library.entry.goals.custom_kind").downcase, (t("goals.tile_words", number: goal.position) if goal),
      set_album_value_text(own_set.to_set_standing) ].compact.join(", ")
  end

  def steam_library_tile_name(library)
    [ custom_set_display_name(library), set_album_value_text(library.to_set_standing) ].join(", ")
  end

  def steam_library_head_note(library)
    return unless library.synced_at

    date = steam_library_date(library.synced_at)
    if library.library_private?
      t("library.entry.steam_library.last_sync_html", date:)
    else
      t("library.entry.steam_library.synced_html", date:)
    end
  end

  private

  def steam_library_date(time)
    day = time.to_date
    l(day, format: day.day == 1 ? :long_day_first : :long_day)
  end
end
