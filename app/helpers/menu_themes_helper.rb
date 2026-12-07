module MenuThemesHelper
  def active_menu_theme
    return @active_menu_theme if defined?(@active_menu_theme)

    @active_menu_theme = (Game::MenuThemes.active(current_player) if current_player && !back_office_page?)
  end

  def menu_theme_chosen(theme)
    return t("personalizations.show.menu_theme.default_chosen") unless theme

    t("personalizations.show.menu_theme.chosen", name: SetLabel.genre(theme))
  end
end
