module MenuThemesHelper
  def active_menu_theme
    return @active_menu_theme if defined?(@active_menu_theme)

    @active_menu_theme = (Game::MenuThemes.active(current_player) if current_player && !back_office_page?)
  end

  def menu_theme_chosen(theme)
    return t("personalizations.show.menu_theme.default_chosen") unless theme

    t("personalizations.show.menu_theme.chosen", name: SetLabel.genre(theme))
  end

  def menu_theme_name(key)
    return t("personalizations.show.menu_theme.default") if key.nil? || key == Game::MenuThemes::DEFAULT

    SetLabel.genre(key)
  end

  def menu_theme_progress(row, spoken: false)
    progress = row.progress
    return t("personalizations.show.card_back.to_earn.set_absent") unless progress

    figures = { set: SetLabel.genre(row.key), held: progress.held, total: progress.total }
    spoken ? t("personalizations.show.menu_theme.progress.spoken", count: progress.held, **figures) : t("personalizations.show.menu_theme.progress.shown", **figures)
  end
end
